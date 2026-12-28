#!/usr/bin/env bash
# -*- coding: utf-8 -*-

# Exit on error
set -ex

# Exit on pipe fails (if possible)
( set -o pipefail 2> /dev/null ) || true

case $(uname -m) in
    "x86_64")
        echo "OK: setting ARCH to '$(uname -m)'"
        BUILD_FROM=$(grep amd64 build.yaml | sed 's/amd64:/ /' | sed 's/^[[:space:]]*//g')
    ;;
    "aarch64")
        echo "OK: setting ARCH to '$(uname -m)'"
        BUILD_FROM=$(grep aarch64 build.yaml | sed 's/aarch64:/ /' | sed 's/^[[:space:]]*//g')
    ;;
    *) echo "ERROR: ARCH '$(uname -m)' not supported" && exit 1
    ;;
esac

if command -v podman &> /dev/null ; then MANAGER=podman ; else MANAGER=docker ; fi
IMAGE=4978c5b7d4e4:latest
sed --expression "s/ARG BUILD_FROM/ARG BUILD_FROM=$(echo "${BUILD_FROM}" | sed 's/\//\\\//g')/" ./Dockerfile | tee ./.4978c5b7d4e4.Containerfile

${MANAGER} rmi "${IMAGE}" || true
${MANAGER} build -t "${IMAGE}" -f ./.4978c5b7d4e4.Containerfile .
${MANAGER} image inspect "${IMAGE}"

TEST_ROOT=$(mktemp -d)
CONTAINERS=""

cleanup() {
    for container in ${CONTAINERS}; do
        ${MANAGER} rm -f "${container}" >/dev/null 2>&1 || true
    done
    rm -rf "${TEST_ROOT}"
    rm -f ./.4978c5b7d4e4.Containerfile
}
trap cleanup EXIT

start_etcd() {
    local name="$1"
    local data_dir="$2"
    ${MANAGER} run -d \
        -p 2379:2379 \
        -p 2380:2380 \
        --name "${name}" \
        -v "${data_dir}:/data:Z" \
        "${IMAGE}" >/dev/null
    CONTAINERS="${CONTAINERS} ${name}"
}

wait_for_health() {
    local name="$1"
    for _ in $(seq 1 60); do
        if ${MANAGER} exec "${name}" /usr/local/bin/etcdctl --endpoints=http://127.0.0.1:2379 endpoint health >/dev/null 2>&1; then
            return 0
        fi
        sleep 0.5
    done
    echo "ERROR: etcd did not become healthy" >&2
    ${MANAGER} logs "${name}" || true
    return 1
}

wait_for_snapshot() {
    local name="$1"
    local snapshot_dir="$2"
    local files
    for _ in $(seq 1 40); do
        files=$(${MANAGER} exec "${name}" sh -c "ls ${snapshot_dir}/etcd-*.db 2>/dev/null || true")
        if [ -n "${files}" ]; then
            return 0
        fi
        sleep 0.5
    done
    echo "ERROR: no snapshot created in ${snapshot_dir}" >&2
    ${MANAGER} logs "${name}" || true
    return 1
}

stop_etcd() {
    local name="$1"
    ${MANAGER} stop "${name}"
    ${MANAGER} rm "${name}"
    CONTAINERS=$(echo " ${CONTAINERS} " | sed "s/ ${name} / /g")
}

# Test 1: enabled snapshots, validation, permissions, retention, failure safety, restore
DATA_DIR="${TEST_ROOT}/enabled-data"
RESTORE_DIR="${TEST_ROOT}/restore-data"
mkdir -p "${DATA_DIR}" "${RESTORE_DIR}"
cat > "${DATA_DIR}/options.json" <<'EOF'
{"snapshot_enabled": true, "snapshot_interval_hours": 6, "snapshot_retention": 2, "snapshot_dir": "/data/snapshots"}
EOF

start_etcd etcd-cappy "${DATA_DIR}"
wait_for_health etcd-cappy

${MANAGER} exec etcd-cappy /usr/local/bin/etcd --version
${MANAGER} exec etcd-cappy /usr/local/bin/etcdctl version
${MANAGER} exec etcd-cappy /usr/local/bin/etcdutl version
${MANAGER} exec etcd-cappy /usr/local/bin/etcdctl endpoint health
${MANAGER} exec etcd-cappy /usr/local/bin/etcdctl put foo bar
${MANAGER} exec etcd-cappy /usr/local/bin/etcdctl get foo

wait_for_snapshot etcd-cappy /data/snapshots
FIRST_SNAPSHOT=$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/etcd-*.db | head -n 1')
${MANAGER} exec etcd-cappy /usr/local/bin/etcdutl snapshot status "${FIRST_SNAPSHOT}"
[ "$(${MANAGER} exec etcd-cappy stat -c '%a' "${FIRST_SNAPSHOT}")" = "600" ]
[ "$(${MANAGER} exec etcd-cappy stat -c '%a' /data/snapshots)" = "700" ]

# Retention: prune oldest beyond snapshot_retention, keep the newest, never leave temp files.
${MANAGER} exec etcd-cappy sh -c 'touch /data/snapshots/etcd-20200101T000000Z.db /data/snapshots/etcd-20200102T000000Z.db'
sleep 1
${MANAGER} exec -e SNAPSHOT_DIR=/data/snapshots -e SNAPSHOT_RETENTION=2 etcd-cappy /snapshot.sh
[ "$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/etcd-*.db | wc -l')" -eq 2 ]
${MANAGER} exec etcd-cappy sh -c '[ ! -e /data/snapshots/etcd-20200101T000000Z.db ]'
${MANAGER} exec etcd-cappy sh -c '[ ! -e /data/snapshots/etcd-20200102T000000Z.db ]'
[ -z "$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/*.tmp 2>/dev/null || true')" ]

BEFORE_FAIL=$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/etcd-*.db | sort')

# Failed saves and failed validations must not prune existing snapshots.
if ${MANAGER} exec -e ETCDCTL=/bin/false -e SNAPSHOT_DIR=/data/snapshots -e SNAPSHOT_RETENTION=1 etcd-cappy /snapshot.sh; then
    echo "ERROR: snapshot save with /bin/false succeeded" >&2
    exit 1
fi
[ "${BEFORE_FAIL}" = "$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/etcd-*.db | sort')" ]
[ -z "$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/*.tmp 2>/dev/null || true')" ]

if ${MANAGER} exec -e ETCDUTL=/bin/false -e SNAPSHOT_DIR=/data/snapshots -e SNAPSHOT_RETENTION=1 etcd-cappy /snapshot.sh; then
    echo "ERROR: snapshot validation with /bin/false succeeded" >&2
    exit 1
fi
[ "${BEFORE_FAIL}" = "$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/etcd-*.db | sort')" ]
[ -z "$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/*.tmp 2>/dev/null || true')" ]

# Make sure the newest snapshot includes the test key before restoring it.
sleep 1
${MANAGER} exec -e SNAPSHOT_DIR=/data/snapshots -e SNAPSHOT_RETENTION=2 etcd-cappy /snapshot.sh
RESTORE_SNAPSHOT_NAME=$(basename "$(${MANAGER} exec etcd-cappy sh -c 'ls -1 /data/snapshots/etcd-*.db | sort | tail -n 1')")

stop_etcd etcd-cappy

# Restore validation: restore snapshot into a scratch dir, replace member data preserving options.json.
${MANAGER} run --rm \
    -v "${DATA_DIR}:/data:Z" \
    -v "${RESTORE_DIR}:/restore:Z" \
    --entrypoint /bin/sh \
    "${IMAGE}" -c "/usr/local/bin/etcdutl snapshot restore /data/snapshots/${RESTORE_SNAPSHOT_NAME} --data-dir /restore && [ -d /restore/member ] && rm -rf /data/member && mv /restore/member /data/member && [ -f /data/options.json ]"

start_etcd etcd-cappy-restored "${DATA_DIR}"
wait_for_health etcd-cappy-restored
[ "$(${MANAGER} exec etcd-cappy-restored /usr/local/bin/etcdctl get foo --print-value-only)" = "bar" ]
stop_etcd etcd-cappy-restored

# Test 2: snapshot_enabled=false must not create snapshot files.
DISABLED_DIR="${TEST_ROOT}/disabled-data"
mkdir -p "${DISABLED_DIR}"
cat > "${DISABLED_DIR}/options.json" <<'EOF'
{"snapshot_enabled": false, "snapshot_dir": "/data/snapshots"}
EOF
start_etcd etcd-disabled "${DISABLED_DIR}"
wait_for_health etcd-disabled
sleep 3
${MANAGER} exec etcd-disabled sh -c '[ ! -e /data/snapshots ]'
[ -z "$(${MANAGER} exec etcd-disabled sh -c 'find /data -name "etcd-*.db" 2>/dev/null')" ]
stop_etcd etcd-disabled

# Test 3: missing options.json falls back to defaults (snapshots enabled, /data/snapshots).
MISSING_DIR="${TEST_ROOT}/missing-options-data"
mkdir -p "${MISSING_DIR}"
start_etcd etcd-defaults "${MISSING_DIR}"
wait_for_health etcd-defaults
wait_for_snapshot etcd-defaults /data/snapshots
[ "$(${MANAGER} exec etcd-defaults stat -c '%a' /data/snapshots)" = "700" ]
stop_etcd etcd-defaults

# Test 4: invalid options fall back to safe defaults.
INVALID_DIR="${TEST_ROOT}/invalid-options-data"
mkdir -p "${INVALID_DIR}"
cat > "${INVALID_DIR}/options.json" <<'EOF'
{"snapshot_enabled": "yes", "snapshot_interval_hours": 0, "snapshot_retention": -5, "snapshot_dir": "relative/path"}
EOF
start_etcd etcd-invalid "${INVALID_DIR}"
wait_for_health etcd-invalid
wait_for_snapshot etcd-invalid /data/snapshots
[ "$(${MANAGER} exec etcd-invalid stat -c '%a' /data/snapshots)" = "700" ]
stop_etcd etcd-invalid
