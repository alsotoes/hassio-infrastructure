# Changelog

## 1.5.5

- Fix: Set proper `Content-Type` response headers through nginx so browsers render CUPS HTML instead of downloading it

## 1.5.4

- Fix: Normalize and deduplicate `admin_allow_subnets` CIDR entries (e.g. `192.168.68.1/22` becomes `192.168.68.0/22`) and skip invalid entries so `cupsd` starts
- Fix: Use `bashio::app.ingress_port` when available to remove deprecation warning

## 1.5.3

- Fix: Use relative nginx redirects (`absolute_redirect off`) so ingress stays inside Home Assistant instead of redirecting browsers directly to the ingress port (403)
- Fix: `admin_allow_subnets` parsing (remove jq parse error and honor configured subnets)
- Fix: Remove duplicate s6-overlay service definitions that started avahi/dbus twice and spammed `Daemon already running`

## 1.5.2

- Fix: Update Samsung SULDR keyring download to version 4 (old `_2_all.deb` URL returns 404)

## 1.5.1

- Fix: Use valid `webui` port substitution so the add-on loads in Home Assistant store
- Fix: Remove explicit `ingress_entry` to use the default ingress root

## 1.5.0

- Add: Embedded CUPS Web Admin UI in the Home Assistant sidebar via ingress
- Fix: Allow local nginx ingress proxy from 127.0.0.1 in CUPS access rules
- Fix: Remove invalid CUPS `Require All Granted` directive when admin auth is disabled

## 1.4.4

- Making /etc/cups persistent and a volume.
- Changed slug to `cupsik`.

## 1.4.3

- Fixing bashio image errors.

## 1.4.2

- Adding CUPS Web Admin UI explicitly.

## 1.4.1

- Fixing avahi issues/8.

## 1.4.0

- Fixing avahi issues/8.

## 1.3.0

- Removing ulimit to fix issues/7, I don't have documentation about really needed.

## 1.2.0

- No changes on packages or configuration
- Adding amd64 on config files
- Jumping to version 1.x since v1.0 was a clone from pzajac-grzegorz's public repo

## 0.0.4

- Fix issue#1 for packages running image in  amd64 architecture: https://github.com/alsotoes/hassio-infrastructure/issues/1

## 0.0.3

- Moving Samsung support to suld drivers

## 0.0.2

- Add splix driver to image
- Fix Idle - "File "/usr/lib/cups/filter/rastertospl" not available: No such file or directory"
- Adding fix from: https://github.com/zajac-grzegorz/homeassistant-addon-cups-airprint/issues/3
- Drop unused packages previously installed on the image

## 0.0.1

- First fork from pzajac-grzegorz's public repo
