# Mikrotik

A collection of scripts for Mikrotik devices.

## cert-update.sh

A script to update the device certificate for the www-ssl service.

```sh
Usage: cert-update.sh <config> <key> <certificate>
The certificate filename should be <fqdn>.crt
```

Create a config file for each device:

```sh
HOST=device1
USER=admin
PASS=<password>
```
