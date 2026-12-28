#!/bin/bash
# -*- coding: utf-8 -*-

set -u

umask 077

SNAPSHOT_DIR="${SNAPSHOT_DIR:-/data/snapshots}"
SNAPSHOT_RETENTION="${SNAPSHOT_RETENTION:-14}"
ETCD_ENDPOINT="${ETCD_ENDPOINT:-http://127.0.0.1:2379}"
ETCDCTL="${ETCDCTL:-/usr/local/bin/etcdctl}"
ETCDUTL="${ETCDUTL:-/usr/local/bin/etcdutl}"

log() {
    echo "snapshot: $*" >&2
}

if ! [[ "${SNAPSHOT_RETENTION}" =~ ^[1-9][0-9]*$ ]]; then
    log "invalid retention '${SNAPSHOT_RETENTION}'; using 14"
    SNAPSHOT_RETENTION=14
fi

if ! mkdir -p "${SNAPSHOT_DIR}"; then
    log "cannot create snapshot directory ${SNAPSHOT_DIR}"
    exit 1
fi
chmod 700 "${SNAPSHOT_DIR}"

timestamp=$(date -u +%Y%m%dT%H%M%SZ)
tmp_file="${SNAPSHOT_DIR}/etcd-${timestamp}.db.tmp"
final_file="${SNAPSHOT_DIR}/etcd-${timestamp}.db"

cleanup() {
    rm -f "${tmp_file}"
}
trap cleanup EXIT

if ! ETCDCTL_API=3 "${ETCDCTL}" --endpoints="${ETCD_ENDPOINT}" snapshot save "${tmp_file}" >/dev/null; then
    log "snapshot save failed; existing snapshots retained"
    exit 1
fi

if ! "${ETCDUTL}" snapshot status "${tmp_file}" >/dev/null 2>&1; then
    log "snapshot validation failed; existing snapshots retained"
    exit 1
fi

chmod 600 "${tmp_file}"
mv -f "${tmp_file}" "${final_file}"
trap - EXIT
log "saved ${final_file}"

# Prune oldest etcd-*.db files only after a successful save.
mapfile -t snapshots < <(find "${SNAPSHOT_DIR}" -maxdepth 1 -type f -name 'etcd-*.db' | LC_ALL=C sort)
total=${#snapshots[@]}
if [ "${total}" -gt "${SNAPSHOT_RETENTION}" ]; then
    for ((i = 0; i < total - SNAPSHOT_RETENTION; i++)); do
        old_file="${snapshots[$i]}"
        if [ "${old_file}" = "${final_file}" ]; then
            continue
        fi
        if rm -f -- "${old_file}"; then
            log "pruned ${old_file}"
        fi
    done
fi
