#!/usr/bin/env bash

# SPDX-License-Identifier: GPL-3.0-or-later
# (c) 2025 Juergen Mang <mail@juergenmang.de>

# Strict error handling
set -eEu -o pipefail

if [ $# -ne 2 ]
then
    exec 1>&2
    echo "Usage: $(basename "$0") <config> <filename>"
    exit 2
fi

CONFIG=$1
FILENAME=$2

if [ ! -s "$CONFIG" ]
then
    echo "Config file not found or empty"
    exit 1
fi

. "$CONFIG"

if [ -z "$HOST" ] || [ -z "$USER" ] || [ -z "$PASS" ]
then
    echo "You must define HOST, USER and PASS variables in the configuration file."
    exit 1
fi

CURL_OPTS=("-k" "-u" "$USER:$PASS" "-s" "--fail-with-body" "--show-error" -H "Content-Type: application/json")
URI="https://$HOST:443/rest"

echo "Exporting config"
if ! RESPONSE=$(curl "${CURL_OPTS[@]}" "${URI}/export" -d '{"file":"config-export.rsc"}' 2>&1)
then
    echo "Failed to export config"
    echo "$RESPONSE"
    exit 1
fi

echo -n "Downloading config"
if [ -f "$FILENAME" ]
then
    mv -f "$FILENAME" "$FILENAME.bak"
fi

OFFSET=0
CHUNK_SIZE=32768
while true
do
    echo -n "."
    BYTES_RECEIVED=$(
        jq -n --arg offset "$OFFSET" \
            --arg chunk_size "$CHUNK_SIZE" \
            '{
                "file": "config-export.rsc",
                "chunk-size": $chunk_size,
                "offset": $offset
            }' \
            | curl "${CURL_OPTS[@]}" "${URI}/file/read" -d @- \
            | jq -r '.[0].data' | tee -a "$FILENAME" | wc -c
    )

    OFFSET=$(wc -c < "$FILENAME")
    if [ "$BYTES_RECEIVED" -le "$CHUNK_SIZE" ]
    then
        break
    fi
done
echo "done"
