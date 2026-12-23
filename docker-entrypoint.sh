#!/bin/sh

set -e

export AUDIOS_CONFIG_DIR="${AUDIOS_CONFIG_DIR:-${HUSHCAST_CONFIG_DIR:-/config}}"
export AUDIOS_DATA_DIR="${AUDIOS_DATA_DIR:-${HUSHCAST_DATA_DIR:-/data}}"

PUID="${PUID:-1000}"
PGID="${PGID:-1000}"

groupmod -o -g "$PGID" audios
usermod -o -u "$PUID" audios

# Ownership is only set on /config and /data themselves, not recursively,
# to keep startup fast when /data holds a large audio library. Files the
# app creates from then on are owned correctly since it runs as PUID:PGID.
# If you change PUID/PGID after already having data, fix existing files
# yourself: chown -R <uid>:<gid> on your host config/data directories.
mkdir -p /config /data
chown audios:audios /config /data

exec gosu audios:audios "$@"
