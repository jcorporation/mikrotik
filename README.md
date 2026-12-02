# Mikrotik

A collection of scripts for Mikrotik devices.

## Configuration

Create a config file for each device:

```sh
HOST=device1
USER=admin
PASS=<password>
```

## cert-update.sh

A script to update the device certificate for the www-ssl service.

```sh
Usage: cert-update.sh <config> <key> <certificate>
The certificate filename should be <fqdn>.crt
```

## config-export.sh

A script to export the device configuration.

```sh
Usage: config-export.sh <config> <filename>
```
