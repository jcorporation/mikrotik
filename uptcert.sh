#!/usr/bin/env bash

# SPDX-License-Identifier: GPL-3.0-or-later
# (c) 2025 Juergen Mang <mail@juergenmang.de>

# Strict error handling
set -eEu -o pipefail

if [ $# -ne 3 ]
then
    exec 1>&2
    echo "Usage: $(basename "$0") <config> <key> <certificate>"
    echo "The certificate filename should be <fqdn>.crt"
    exit 2
fi

CONFIG=$1
KEY=$2
CERT=$3
KEY_FILENAME=$(basename "$KEY")
CERT_FILENAME=$(basename "$CERT")
CERT_NAME=${CERT_FILENAME%.*}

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

if [ ! -s "$KEY" ] || [ ! -s "$CERT" ]
then
    echo "Key or certificate file not found"
    exit 1
fi

CURL_OPTS=("-k" "-u" "$USER:$PASS" "-s" "--fail-with-body" "--show-error" -H "Content-Type: application/json")
URI="https://$HOST:443/rest"

echo "Importing $CERT_NAME"

file.delete() {
    echo "Removing $1"
    curl "${CURL_OPTS[@]}" -X DELETE "${URI}/file/$1" >/dev/null 2>&1 || true
}

file.upload() {
    local FILENAME=$1
    local FILE=$2
    echo "Uploading $FILENAME"
    if ! RESULT=$(jq -n --arg name "$FILENAME" \
        --rawfile content "$FILE" \
        '{
            "name": $name,
            "contents": $content
        }' | curl "${CURL_OPTS[@]}" -X PUT "${URI}/file" --data @-)
    then
        [ -z "$RESULT" ] || jq "." <<< "$RESULT"
        exit 1
    fi
}

cert.import() {
    local FILENAME=$1
    echo "Importing $FILENAME"
    if ! RESULT=$(jq -n --arg name "$FILENAME" \
        '{
            "file-name": $name,
            "passphrase": ""
        }' | curl "${CURL_OPTS[@]}" -X POST "${URI}/certificate/import" --data @-)
    then
        [ -z "$RESULT" ] || jq "." <<< "$RESULT"
        exit 1
    fi
}

cert.list() {
    curl "${CURL_OPTS[@]}" "${URI}/certificate"
}

service.update() {
    local SERVICE=$1
    local CERT_NAME=$2
    echo "Updating service $SERVICE"
    if ! SERVICE_ID=$(curl "${CURL_OPTS[@]}" "${URI}/ip/service" \
        | jq -r ".[] | select(.name == \"$SERVICE\" and .dynamic == \"false\") | .\".id\"")
    then
        echo "Failure fetching service id for $SERVICE"
        exit 1
    fi
    if ! RESULT=$(jq -n --arg cert "$CERT_NAME" \
        '{
            "certificate": $cert
        }' | curl "${CURL_OPTS[@]}" -X PATCH "${URI}/ip/service/$SERVICE_ID" --data @-)
    then
        [ -z "$RESULT" ] || jq "." <<< "$RESULT"
        exit 1
    fi
}

file.delete "$CERT_FILENAME"
file.delete "$KEY_FILENAME"

file.upload "$CERT_FILENAME" "$CERT"
file.upload "$KEY_FILENAME" "$KEY"

cert.import "$CERT_FILENAME"
cert.import "$KEY_FILENAME"

IFS=$'\t' read -r START NAME < <(cert.list \
    | jq -r ".[] | select(.\"common-name\" == \"$CERT_NAME\" and .\"private-key\" == \"true\") | [.\"invalid-before\",.name] | @tsv" \
    | sort \
    | tail -1)
if [ -z "$NAME" ]
then
    echo "Certificate or private key not found"
    exit 1
fi
echo "Certificate imported as $NAME"

service.update "www-ssl" "$NAME"
echo "Done"
