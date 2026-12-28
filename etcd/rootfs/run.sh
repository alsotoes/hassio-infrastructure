#!/bin/bash
# -*- coding: utf-8 -*-

OPTIONS_FILE="/data/options.json"
ETCD_ENDPOINT="http://127.0.0.1:2379"

log() {
    echo "etcd: $*" >&2
}

option_value() {
    local key="$1"
    [ -r "${OPTIONS_FILE}" ] || return 0
    command -v jq >/dev/null 2>&1 || return 0
    jq -r --arg key "${key}" 'if type == "object" and has($key) and .[$key] != null then .[$key] else empty end' "${OPTIONS_FILE}" 2>/dev/null || true
}

option_bool() {
    local key="$1" default="$2" value
    value=$(option_value "${key}")
    case "${value}" in
        true|false) printf '%s' "${value}" ;;
        *) printf '%s' "${default}" ;;
    esac
}

option_int() {
    local key="$1" default="$2" min="$3" max="$4" value
    value=$(option_value "${key}")
    if [[ "${value}" =~ ^[0-9]+$ ]] && [ "${value}" -ge "${min}" ] && [ "${value}" -le "${max}" ]; then
        printf '%s' "${value}"
    else
        printf '%s' "${default}"
    fi
}

option_dir() {
    local key="$1" default="$2" value
    value=$(option_value "${key}")
    if [[ "${value}" == /* ]] && [[ "${value}" != *$'\n'* ]]; then
        printf '%s' "${value}"
    else
        printf '%s' "${default}"
    fi
}

snapshot_enabled=$(option_bool snapshot_enabled true)
snapshot_interval_hours=$(option_int snapshot_interval_hours 6 1 168)
snapshot_retention=$(option_int snapshot_retention 14 1 365)
snapshot_dir=$(option_dir snapshot_dir /data/snapshots)

etcd_pid=""
snapshot_pid=""

# shellcheck disable=SC2329
shutdown() {
    trap - TERM INT
    if [ -n "${snapshot_pid}" ]; then
        kill "${snapshot_pid}" 2>/dev/null || true
    fi
    if [ -n "${etcd_pid}" ]; then
        kill "${etcd_pid}" 2>/dev/null || true
    fi
}
trap shutdown TERM INT

snapshot_loop() {
    local interval_seconds=$((snapshot_interval_hours * 3600))
    while true; do
        until curl -fsS "${ETCD_ENDPOINT}/health" >/dev/null 2>&1; do
            if ! kill -0 "${etcd_pid}" 2>/dev/null; then
                return 0
            fi
            sleep 2
        done
        SNAPSHOT_DIR="${snapshot_dir}" \
            SNAPSHOT_RETENTION="${snapshot_retention}" \
            /snapshot.sh || log "snapshot failed; existing snapshots retained"
        sleep "${interval_seconds}" &
        wait $! 2>/dev/null || return 0
    done
}

export ETCD_NAME="etcd"
export ETCD_INITIAL_CLUSTER="etcd=http://0.0.0.0:2380"
export ETCD_LOG_LEVEL="info"

if [ -d /data/member ]; then
    export ETCD_INITIAL_CLUSTER_STATE="existing"
else
    export ETCD_INITIAL_CLUSTER_STATE="new"
fi

/usr/local/bin/etcd \
    --data-dir /data \
    --listen-client-urls http://0.0.0.0:2379 \
    --advertise-client-urls http://0.0.0.0:2379 \
    --listen-peer-urls http://0.0.0.0:2380 \
    --initial-advertise-peer-urls http://0.0.0.0:2380 \
    --log-outputs stderr &
etcd_pid=$!

if [ "${snapshot_enabled}" = "true" ]; then
    snapshot_loop &
    snapshot_pid=$!
fi

wait "${etcd_pid}"
status=$?

if [ -n "${snapshot_pid}" ]; then
    kill "${snapshot_pid}" 2>/dev/null || true
    wait "${snapshot_pid}" 2>/dev/null || true
fi

exit "${status}"
