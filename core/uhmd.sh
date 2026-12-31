#!/bin/bash
# maravento.com
#
################################################################################
#
# uhmd -- UniFi Host Manager (UHM) Daemon
# FILE: core/uhmd.sh
#
# USAGE:
# COMMAND                      ACTION
# sudo systemctl start uhmd    Start the daemon
# sudo systemctl stop uhmd     Stop the daemon
# sudo systemctl restart uhmd  Restart the daemon
# sudo systemctl status uhmd   Show service status
#
# LOG: /var/log/uhm.log
#
################################################################################

set -uo pipefail

# root check
if [ "$(id -u)" != "0" ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') ERROR: This script must be run as root -abort" >&2
    exit 1
fi

# ------------------------------------------------------------------------------
# REQUIREMENTS
# ------------------------------------------------------------------------------

# awk is a command, not a package: check it before its first use
command -v awk >/dev/null 2>&1 || { echo "$(date '+%Y-%m-%d %H:%M:%S') ERROR: awk not found -abort" >&2; exit 1; }

# LOGGING
# Shared log with uhmreload.sh and uhmleases.sh
log_file="/var/log/uhm.log"
cycle_mark_file="/run/uhmd_cycle_mark"
cycle_active=0
log() {
    if (( cycle_active )) && [[ ! -e "$cycle_mark_file" ]]; then
        log_raw "INFO: uhmd cycle start"
        : > "$cycle_mark_file" 2>/dev/null || true
    fi
    log_raw "$@"
}

log_raw() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$log_file" 2>/dev/null || true
}

# log file perms (as installed by uhmsetup.sh)
log_stat=$(stat -c '%U %G %a' "$log_file" 2>/dev/null || true)
case "$log_stat" in
    ""|"root www-data 640") ;;
    *)
        if chown root:www-data "$log_file" 2>/dev/null &&
           chmod 640 "$log_file" 2>/dev/null; then
            log "INFO: uhm.log perms fixed -fixed"
        else
            log "WARNING: cannot fix uhm.log perms -alert"
        fi
        ;;
esac
unset log_stat

# prevent overlapping runs
script_lock="/var/lock/$(basename "$0" .sh).lock"
(umask 077; : >> "$script_lock") || {
    echo "$(date '+%Y-%m-%d %H:%M:%S') ERROR: cannot open $(basename "$script_lock") -abort" >&2
    exit 1
}
exec 200>"$script_lock"
if ! flock -n 200; then
    log "ERROR: script $(basename "$0") is already running -abort"
    exit 1
fi

# dependencies
for dep_pkg in curl jq coreutils util-linux grep sed systemd iproute2; do
    if [[ "$(dpkg-query -W -f='${Status}' "$dep_pkg" 2>/dev/null)" != *"ok installed"* ]]; then
        log "ERROR: dependency '$dep_pkg' is not installed -abort"
        exit 1
    fi
done

# ------------------------------------------------------------------------------
# VARIABLES
# ------------------------------------------------------------------------------

# validation - one variable per thing validated; use directly with =~
UH_IPV4='^(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])$'
UH_NETMASK='^(0\.0\.0\.0|128\.0\.0\.0|192\.0\.0\.0|224\.0\.0\.0|240\.0\.0\.0|248\.0\.0\.0|252\.0\.0\.0|254\.0\.0\.0|255\.0\.0\.0|255\.128\.0\.0|255\.192\.0\.0|255\.224\.0\.0|255\.240\.0\.0|255\.248\.0\.0|255\.252\.0\.0|255\.254\.0\.0|255\.255\.0\.0|255\.255\.128\.0|255\.255\.192\.0|255\.255\.224\.0|255\.255\.240\.0|255\.255\.248\.0|255\.255\.252\.0|255\.255\.254\.0|255\.255\.255\.0|255\.255\.255\.128|255\.255\.255\.192|255\.255\.255\.224|255\.255\.255\.240|255\.255\.255\.248|255\.255\.255\.252|255\.255\.255\.254|255\.255\.255\.255)$'
UH_UINT='^(0|[1-9][0-9]*)$'
UH_BOOL='^(true|false)$'
UH_SINT='^(0|-?[1-9][0-9]*)$'
UH_MAX=9223372036854775807
UH_MIN=-9223372036854775808
UH_MAC_RE='([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}'
UH_MAC="^${UH_MAC_RE}$"

# RUNTIME STATE
# Counters and caches reset on every cycle
session_token=""
csrf_token=""
voucher_cache=""
voucher_count=0
sessions_authorized=0
revoked_total=0
newly_authorized_macs=()
kick_pending_macs=()
declare -A revoked_sessions=()
# Backend readiness tracking: the login endpoint can answer well before the
# UniFi Network application's data endpoints (stat/voucher, stat/guest,
# stat/sta) finish coming up -- common for a couple of minutes after a
# controller/host reboot. These flags capture the rc the cycle already
# computes for each, so run_cycle can log a single "backend ready" line on the
# not-ready -> ready transition (and re-arm it if the backend drops again).
vouchers_ok=0
guest_ok=0
sta_ok=0
backend_ready=0
acl_snapshot_hotspot=""
acl_snapshot_block=""
acl_snapshot_queue=""
acl_snapshot_grace=""
reload_ok=0
# mac-*.txt change watcher (see check_mac_lists_changed): independent of the
# ACL snapshot/reload mechanism above -- its own baseline and its own pending
# flag, never reusing uhm-queue.txt or the acl_snapshot_* machinery.
mac_lists_hash_prev=""
mac_lists_norm_prev=""
mac_reload_pending=0
# Set when uhmreload.sh returns 75 (busy, no work done): next cycle retries.
reload_busy_pending=0
# Safety-net reload: forces UHM_RELOAD even without an ACL diff,
# on this cadence, so idle networks still get grace->block promotion and the
# firewall self-heals without depending on an external cron entry (see
# check_and_reload_if_changed). Setup writes POLL_INTERVAL and
# RELOAD_SAFETY_INTERVAL_SECONDS to uhm.env. Before main(), the daemon
# requires both keys and checks that the reload interval is at least
# 3x (UHM_LEASES_TIMEOUT_SECONDS + UHM_IPTABLES_TIMEOUT_SECONDS),
# never below 600 seconds. Both timeouts are configurable. The cadence
# is measured from the moment a reload starts, not when it ends, so at the
# floor the daemon still rests at least twice as long as the slowest reload
# the timeouts allow. Every reload stops and starts pydhcpd.
last_reload_epoch=0

token_state_file="/run/uhmd_session"
boot_mark="/run/uhmd_boot_reload"
# MD5 of uhm-auth.txt as the last complete reload applied it
auth_mark="/run/uhm_auth_applied"

# ------------------------------------------------------------------------------
# FUNCTIONS
# ------------------------------------------------------------------------------

# validation - integer is representable as a signed 64-bit value
uh_fits() {
    local value="${1-}" limit
    [[ "$value" =~ $UH_SINT ]] || return 1
    if [[ "${value:0:1}" == - ]]; then
        limit="${UH_MIN#-}"
        value="${value#-}"
    else
        limit="$UH_MAX"
    fi
    (( ${#value} < ${#limit} )) && return 0
    (( ${#value} > ${#limit} )) && return 1
    [[ "$value" > "$limit" ]] && return 1
    return 0
}

# calculation - checked signed 64-bit arithmetic, no external process
uh_calc() {
    local op="${1-}" a="${2-}" b="${3-}" product
    [ "$#" -eq 3 ] || return 1
    uh_fits "$a" || return 1
    uh_fits "$b" || return 1
    case "$op" in
        add)
            (( b > 0 && a > UH_MAX - b )) && return 1
            (( b < 0 && a < UH_MIN - b )) && return 1
            printf '%s\n' "$(( a + b ))"
            ;;
        sub)
            (( b < 0 && a > UH_MAX + b )) && return 1
            (( b > 0 && a < UH_MIN + b )) && return 1
            printf '%s\n' "$(( a - b ))"
            ;;
        mul)
            if (( a == 0 || b == 0 )); then
                printf '%s\n' 0
                return 0
            fi
            if (( b == -1 )); then
                (( a == UH_MIN )) && return 1
                printf '%s\n' "$(( -a ))"
                return 0
            fi
            if (( a == -1 )); then
                (( b == UH_MIN )) && return 1
                printf '%s\n' "$(( -b ))"
                return 0
            fi
            product=$(( a * b ))
            (( product / b != a )) && return 1
            printf '%s\n' "$product"
            ;;
        div)
            (( b == 0 )) && return 1
            (( a == UH_MIN && b == -1 )) && return 1
            printf '%s\n' "$(( a / b ))"
            ;;
        mod)
            (( b == 0 )) && return 1
            printf '%s\n' "$(( a % b ))"
            ;;
        *)
            return 1
            ;;
    esac
    return 0
}

# IPv4 <-> integer. Callers validate with UH_IPV4 before calling, which
# rejects leading zeros. Ranges are walked and compared as integers, so no
# step below assumes a particular netmask or a three-octet prefix.
ip_to_int() {
    local octet_1 octet_2 octet_3 octet_4
    IFS='.' read -r octet_1 octet_2 octet_3 octet_4 <<< "$1"
    echo $(( (octet_1 << 24) + (octet_2 << 16) + (octet_3 << 8) + octet_4 ))
}

int_to_ip() {
    local ip_int="$1"
    echo "$(( (ip_int >> 24) & 255 )).$(( (ip_int >> 16) & 255 )).$(( (ip_int >> 8) & 255 )).$(( ip_int & 255 ))"
}

# True if $1 belongs to the LAN pydhcp serves (SERV_SUBNET/SERV_MASK).
ip_in_lan() {
    local ip_int
    ip_int=$(ip_to_int "$1")
    (( (ip_int & mask_int) == (subnet_int & mask_int) ))
}

# cycle_lock is separate from script_lock (the singleton instance guard, held
# for the daemon's entire lifetime). cycle_lock is the mechanism lock: it is
# only held while ACL files are actively being mutated (~1-3s), released
# during the sleep between cycles, and released again before delegating to
# uhmreload.sh so uhmleases.sh can acquire it with its own descriptor. Every
# script that writes acquires THIS lock, not script_lock, so they only wait
# during the narrow window where a real race on the ACL files could occur --
# not for the daemon's entire uptime.
cycle_lock="/var/lock/uhmd-cycle.lock"
exec 201>"$cycle_lock"

temp_files=()
# MAC|IP pairs already reported as outside the LAN; kept across cycles
declare -A outside_seen=()
cleanup_temp() {
    local exit_code=$?
    local temp_file
    for temp_file in "${temp_files[@]+"${temp_files[@]}"}"; do
        rm -f "$temp_file" 2>/dev/null || true
    done
    if (( cycle_active )) && [[ -e "$cycle_mark_file" ]]; then
        log_raw "INFO: uhmd cycle interrupted"
    fi
    if (( exit_code != 1 )) && declare -F log_raw &>/dev/null; then
        log_raw "INFO: uhmd done"
    fi
}
trap cleanup_temp EXIT

# ACL PREPARATION
# Canonical block -- copied byte for byte into every script that creates a
# directory or a list under /etc/acl. Prepare /etc/acl first, then only the
# subdirectory and the lists this script needs. Never recursive.
# Usage: acl_prepare <dir> <dir_mode> <file_mode> [file ...]
acl_prepare() {
    local acl_dir="$1" dir_mode="$2" file_mode="$3" acl_file
    shift 3

    # mkdir without -p fails when the directory already exists, so a success
    # means this run created it and no concurrent run did.
    if mkdir -m "$dir_mode" -- "$acl_dir" 2>/dev/null; then
        if ! chown root:root -- "$acl_dir"; then
            log "ERROR: cannot set owner of $acl_dir -abort"
            exit 1
        fi
        log "WARNING: created ACL directory $acl_dir -alert"
    elif [ -d "$acl_dir" ] && [ ! -L "$acl_dir" ]; then
        acl_fix_perms "$acl_dir" "$dir_mode"
    else
        log "ERROR: $acl_dir is not a regular directory -abort"
        exit 1
    fi

    for acl_file in "$@"; do
        # Checked before the redirection: noclobber only protects regular
        # files, and opening a FIFO for writing blocks until a reader shows up.
        if [ -L "$acl_file" ] || { [ -e "$acl_file" ] && [ ! -f "$acl_file" ]; }; then
            log "ERROR: $(basename "$acl_file") is not a regular file -abort"
            exit 1
        fi
        # noclobber makes the redirection fail when the file already exists,
        # and umask 077 keeps the new file closed until chmod sets its mode.
        if (set -C; umask 077; : > "$acl_file") 2>/dev/null; then
            if ! { chmod "$file_mode" -- "$acl_file" \
                && chown root:root -- "$acl_file"; }; then
                log "ERROR: cannot set perms of $(basename "$acl_file") -abort"
                exit 1
            fi
            log "WARNING: created empty $(basename "$acl_file") -alert"
        elif [ -f "$acl_file" ] && [ ! -L "$acl_file" ]; then
            acl_fix_perms "$acl_file" "$file_mode"
        else
            log "ERROR: $(basename "$acl_file") is not a regular file -abort"
            exit 1
        fi
    done
}

# Repairs mode and owner of an existing ACL object
acl_fix_perms() {
    local acl_path="$1" want_mode="$2" cur_mode cur_owner
    cur_mode=$(stat -c '%a' -- "$acl_path" 2>/dev/null) || {
        log "ERROR: cannot stat $acl_path -abort"; exit 1; }
    cur_owner=$(stat -c '%U:%G' -- "$acl_path" 2>/dev/null) || {
        log "ERROR: cannot stat $acl_path -abort"; exit 1; }
    [[ "$cur_mode" == "$want_mode" && "$cur_owner" == "root:root" ]] && return 0
    if ! { chmod "$want_mode" -- "$acl_path" \
        && chown root:root -- "$acl_path"; }; then
        log "ERROR: cannot fix $(basename "$acl_path") perms -abort"
        exit 1
    fi
    log "INFO: $(basename "$acl_path") perms fixed -fixed"
}

# ------------------------------------------------------------------------------
# ENV
# ------------------------------------------------------------------------------

# PERMS
# Owner and mode of every .env this script reads
pydhcp_env="/etc/pydhcp/pydhcp.env"
uhm_env="/etc/uhm/uhm.env"
env_specs=("$pydhcp_env root:pydhcpd 640" "$uhm_env root:root 600")
for env_spec in "${env_specs[@]}"; do
    read -r env_path env_owner_want env_perms_want <<< "$env_spec"
    if [ ! -f "$env_path" ]; then
        log "ERROR: $(basename "$env_path") not found -abort"
        exit 1
    fi
    env_owner=$(stat -c '%U:%G' "$env_path" 2>/dev/null)
    env_perms=$(stat -c '%a' "$env_path" 2>/dev/null)
    if [[ "$env_owner" != "$env_owner_want" ]] \
       || [[ "$env_perms" != "$env_perms_want" ]]; then
        if chown "$env_owner_want" "$env_path" 2>/dev/null \
           && chmod "$env_perms_want" "$env_path" 2>/dev/null; then
            log "INFO: $(basename "$env_path") perms fixed -fixed"
        else
            log "ERROR: cannot fix $(basename "$env_path") perms -abort"
            exit 1
        fi
    fi
done
unset env_specs env_spec env_path env_owner_want env_perms_want
unset env_owner env_perms

# LOAD_CONF
# Loads only known KEY=VALUE pairs from uhm_env instead of sourcing it,
# so a tampered or maliciously replaced config file cannot execute code.
# Canonical parser, identical in every script of the project: a malformed
# line aborts.
if ! source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../tools/uhmenv.sh" 2>/dev/null; then
    log "ERROR: cannot load uhmenv.sh -abort"
    exit 1
fi
env_keys='WAN_IFACE INTERFACESv4 UNIFI_HOTSPOT_ENABLED UHM_ESSID UNIFI_CONTROLLER_URL UNIFI_USERNAME UNIFI_PASSWORD UNIFI_TYPE UNIFI_SITE UNIFI_CERT_PIN SERV_SUBNET SERV_MASK UHM_PATH UHM_INI_RANGE UHM_END_RANGE UHM_RELOAD UHM_GRACE UHM_MACAUTH ACL_BLOCK_FILE ACL_PATH UHM_QUEUE PYDHCPD_LEASES POLL_INTERVAL STARTUP_GRACE_SECONDS RELOAD_SAFETY_INTERVAL_SECONDS AUTHORIZED_LEASE_TIME UHM_LEASES_TIMEOUT_SECONDS UHM_IPTABLES_TIMEOUT_SECONDS UHM_API_TIMEOUT_SECONDS'

# LOAD
# pydhcp.env first: it owns the network, ACL and lease values, and is the
# single source of truth for them. uhm.env is read after, so uhm's own keys
# win if a name ever collides.
load_uhm_env "$pydhcp_env" "$env_keys" key || true
load_uhm_env "$uhm_env" "$env_keys" key || true

# KEY CHECK
# Collect every failure first, then decide -- a single abort reports them all
key_errors=()
for env_key in INTERFACESv4 ACL_PATH ACL_BLOCK_FILE PYDHCPD_LEASES; do
    if ! grep -q "^${env_key}=" "$pydhcp_env"; then
        key_errors+=("$env_key missing line")
    elif [[ -z "${!env_key:-}" ]]; then
        key_errors+=("$env_key not set")
    fi
done
for env_key in SERV_SUBNET; do
    if ! grep -q "^${env_key}=" "$pydhcp_env"; then
        key_errors+=("$env_key missing line")
    elif [[ -z "${!env_key:-}" ]]; then
        key_errors+=("$env_key not set")
    elif ! [[ "${!env_key}" =~ $UH_IPV4 ]]; then
        key_errors+=("$env_key invalid IPv4")
    fi
done
if ! grep -q "^SERV_MASK=" "$pydhcp_env"; then
    key_errors+=("SERV_MASK missing line")
elif [[ -z "${SERV_MASK:-}" ]]; then
    key_errors+=("SERV_MASK not set")
elif ! [[ "$SERV_MASK" =~ $UH_NETMASK ]]; then
    key_errors+=("SERV_MASK invalid netmask")
fi
if ! grep -q "^AUTHORIZED_LEASE_TIME=" "$pydhcp_env"; then
    key_errors+=("AUTHORIZED_LEASE_TIME missing line")
elif [[ -z "${AUTHORIZED_LEASE_TIME:-}" ]]; then
    key_errors+=("AUTHORIZED_LEASE_TIME not set")
elif ! [[ "$AUTHORIZED_LEASE_TIME" =~ $UH_UINT ]] \
     || [[ "$AUTHORIZED_LEASE_TIME" == 0 ]]; then
    key_errors+=("AUTHORIZED_LEASE_TIME invalid seconds")
elif ! uh_fits "$AUTHORIZED_LEASE_TIME"; then
    key_errors+=("AUTHORIZED_LEASE_TIME exceeds the Bash integer range")
fi
if (( ${#key_errors[@]} > 0 )); then
    for key_error in "${key_errors[@]}"; do
        log "WARNING: $key_error -alert"
    done
    log "ERROR: ${#key_errors[@]} key(s) invalid in $(basename "$pydhcp_env") -abort"
    exit 1
fi
for env_key in WAN_IFACE UNIFI_CONTROLLER_URL UNIFI_USERNAME UNIFI_PASSWORD \
               UHM_PATH UHM_RELOAD UHM_MACAUTH UHM_GRACE UHM_QUEUE; do
    if ! grep -q "^${env_key}=" "$uhm_env"; then
        key_errors+=("$env_key missing line")
    elif [[ -z "${!env_key:-}" ]]; then
        key_errors+=("$env_key not set")
    fi
done
if ! grep -q "^UNIFI_HOTSPOT_ENABLED=" "$uhm_env"; then
    key_errors+=("UNIFI_HOTSPOT_ENABLED missing line")
elif [[ -z "${UNIFI_HOTSPOT_ENABLED:-}" ]]; then
    key_errors+=("UNIFI_HOTSPOT_ENABLED not set")
elif ! [[ "$UNIFI_HOTSPOT_ENABLED" =~ $UH_BOOL ]]; then
    key_errors+=("UNIFI_HOTSPOT_ENABLED invalid boolean")
fi
if [[ "${UNIFI_HOTSPOT_ENABLED:-}" == true ]]; then
    if ! grep -q "^UHM_ESSID=" "$uhm_env"; then
        key_errors+=("UHM_ESSID missing line")
    elif [[ -z "${UHM_ESSID:-}" ]]; then
        key_errors+=("UHM_ESSID not set")
    fi
    for env_key in UHM_INI_RANGE UHM_END_RANGE; do
        if ! grep -q "^${env_key}=" "$uhm_env"; then
            key_errors+=("$env_key missing line")
        elif [[ -z "${!env_key:-}" ]]; then
            key_errors+=("$env_key not set")
        elif ! [[ "${!env_key}" =~ $UH_IPV4 ]]; then
            key_errors+=("$env_key invalid IPv4")
        fi
    done
fi
for env_key in POLL_INTERVAL UHM_LEASES_TIMEOUT_SECONDS \
               UHM_IPTABLES_TIMEOUT_SECONDS RELOAD_SAFETY_INTERVAL_SECONDS UHM_API_TIMEOUT_SECONDS; do
    if ! grep -q "^${env_key}=" "$uhm_env"; then
        key_errors+=("$env_key missing line")
    elif [[ -z "${!env_key:-}" ]]; then
        key_errors+=("$env_key not set")
    elif ! [[ "${!env_key}" =~ $UH_UINT ]] || [[ "${!env_key}" == 0 ]]; then
        key_errors+=("$env_key invalid seconds")
    elif ! uh_fits "${!env_key}"; then
        key_errors+=("$env_key exceeds the Bash integer range")
    fi
done
if ! grep -q "^STARTUP_GRACE_SECONDS=" "$uhm_env"; then
    key_errors+=("STARTUP_GRACE_SECONDS missing line")
elif [[ -z "${STARTUP_GRACE_SECONDS:-}" ]]; then
    key_errors+=("STARTUP_GRACE_SECONDS not set")
elif ! [[ "$STARTUP_GRACE_SECONDS" =~ $UH_UINT ]]; then
    key_errors+=("STARTUP_GRACE_SECONDS invalid seconds")
elif ! uh_fits "$STARTUP_GRACE_SECONDS"; then
    key_errors+=("STARTUP_GRACE_SECONDS exceeds the Bash integer range")
fi
if ! grep -q "^UNIFI_TYPE=" "$uhm_env"; then
    key_errors+=("UNIFI_TYPE missing line")
elif [[ -z "${UNIFI_TYPE:-}" ]]; then
    key_errors+=("UNIFI_TYPE not set")
elif [[ "$UNIFI_TYPE" != "unifi-os" ]] && [[ "$UNIFI_TYPE" != "classic" ]]; then
    key_errors+=("UNIFI_TYPE invalid type")
fi
# UNIFI_SITE is interpolated directly into API URLs (api_path()) -- reject
# anything outside the character set UniFi itself uses for site names.
if ! grep -q "^UNIFI_SITE=" "$uhm_env"; then
    key_errors+=("UNIFI_SITE missing line")
elif [[ -z "${UNIFI_SITE:-}" ]]; then
    key_errors+=("UNIFI_SITE not set")
elif [[ ! "$UNIFI_SITE" =~ ^[a-zA-Z0-9._-]+$ ]]; then
    key_errors+=("UNIFI_SITE invalid characters")
fi
if (( ${#key_errors[@]} > 0 )); then
    for key_error in "${key_errors[@]}"; do
        log "WARNING: $key_error -alert"
    done
    log "ERROR: ${#key_errors[@]} key(s) invalid in $(basename "$uhm_env") -abort"
    exit 1
fi
unset key_errors key_error env_key

# Integer forms of the LAN subnet, derived from keys KEY CHECK already
# validated, and read by ip_in_lan()
subnet_int=$(ip_to_int "$SERV_SUBNET")
mask_int=$(ip_to_int "$SERV_MASK")
# Integer forms of the hotspot range, read by the guards below and by
# assign_ip_and_hostname()
if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
    hotspot_ini_int=$(ip_to_int "$UHM_INI_RANGE")
    hotspot_end_int=$(ip_to_int "$UHM_END_RANGE")

    # KEY GUARD
    # The hotspot range must be ordered and hold usable hosts of the subnet
    if (( hotspot_ini_int > hotspot_end_int )); then
        log "ERROR: hotspot range reversed in $(basename "$uhm_env") -abort"
        exit 1
    fi
    hotspot_network_int=$(( subnet_int & mask_int ))
    hotspot_broadcast_int=$(( hotspot_network_int | (0xFFFFFFFF ^ mask_int) ))
    if (( hotspot_ini_int <= hotspot_network_int || hotspot_end_int >= hotspot_broadcast_int )); then
        log "ERROR: hotspot range not usable in pydhcp.env subnet -abort"
        exit 1
    fi
fi
# The safety-net cadence is measured from the moment a reload starts, so at
# this floor the daemon still rests at least twice as long as the slowest
# reload the two timeouts allow. Every reload stops and starts pydhcpd.
reload_floor=$(uh_calc add "$UHM_LEASES_TIMEOUT_SECONDS" \
    "$UHM_IPTABLES_TIMEOUT_SECONDS") || {
    log "ERROR: timeout values in uhm.env are too large -abort"
    exit 1
}
reload_floor=$(uh_calc mul 3 "$reload_floor") || {
    log "ERROR: timeout values in uhm.env are too large -abort"
    exit 1
}
(( reload_floor < 600 )) && reload_floor=600
if (( RELOAD_SAFETY_INTERVAL_SECONDS < reload_floor )); then
    log "ERROR: [1/2] RELOAD_SAFETY_INTERVAL_SECONDS=$RELOAD_SAFETY_INTERVAL_SECONDS"
    log "ERROR: [2/2] reload interval minimum $reload_floor in $(basename "$uhm_env") -abort"
    exit 1
fi
unset reload_floor

ensure_executable() {
    local check_file="$1" script_name="$2" expected_mode="$3"
    [[ -f "$check_file" ]] || return 1
    local file_owner file_perms
    file_owner=$(stat -c '%U' "$check_file" 2>/dev/null)
    file_perms=$(stat -c '%a' "$check_file" 2>/dev/null)
    if [[ "$file_owner" != "root" || "$file_perms" != "$expected_mode" ]]; then
        if chown root:root "$check_file" 2>/dev/null && chmod "$expected_mode" "$check_file" 2>/dev/null; then
            log "INFO: $script_name perms fixed -fixed"
        else
            log "WARNING: cannot fix $script_name perms -alert"
        fi
    fi
    return 0
}

# INSTALLATION CHECK
# Refuses to run if the deployed files are missing or wrong
verify_installation() {
    if [[ ! -f "${UHM_RELOAD:-}" ]]; then
        log "ERROR: UHM_RELOAD file missing or invalid -abort"
        exit 1
    fi
    # pydhcpd often boots alongside this host and may not be up yet -- give it
    # the same startup grace as the UniFi login below instead of failing
    # instantly.
    local pydhcpd_start pydhcpd_elapsed
    pydhcpd_start=$(date +%s)
    until systemctl is-active --quiet pydhcpd 2>/dev/null; do
        pydhcpd_elapsed=$(( $(date +%s) - pydhcpd_start ))
        if (( pydhcpd_elapsed >= STARTUP_GRACE_SECONDS )); then
            log "ERROR: pydhcpd down after ${STARTUP_GRACE_SECONDS}s -abort"
            exit 1
        fi
        sleep 10
    done
    log "INFO: Installation verified"
}

# UNIFI API
# Login, session persistence and the GET/POST helpers
# session_token and csrf_token are written to token_state_file after every
# login and after every API response that rotates them. Because api_get and
# api_post run inside $(...) subshells, variable updates inside those subshells
# are lost when the subshell exits. Writing to a file sidesteps that: the next
# subshell reads the file at entry and picks up the latest token, so a single
# reauth propagates correctly across all subsequent calls in the same cycle.

api_path() {
    if [[ "$UNIFI_TYPE" == "unifi-os" ]]; then
        echo "${UNIFI_CONTROLLER_URL}/proxy/network/api/s/${UNIFI_SITE}/${1}"
    else
        echo "${UNIFI_CONTROLLER_URL}/api/s/${UNIFI_SITE}/${1}"
    fi
}

# Session cookie name differs by controller type: classic uses "unifises",
# unifi-os uses "TOKEN" (a JWT).
session_cookie_name() {
    if [[ "$UNIFI_TYPE" == "classic" ]]; then
        echo "unifises"
    else
        echo "TOKEN"
    fi
}

save_session() {
    ( umask 077; printf '%s\n%s\n' "$session_token" "$csrf_token" > "$token_state_file" ) 2>/dev/null || true
    chmod 600 "$token_state_file" 2>/dev/null || true
}

load_session() {
    [[ ! -f "$token_state_file" ]] && return
    local session_tok csrf_tok
    { IFS= read -r session_tok; IFS= read -r csrf_tok; } < "$token_state_file" 2>/dev/null || return
    [[ -n "$session_tok" ]] && session_token="$session_tok"
    [[ -n "$csrf_tok" ]] && csrf_token="$csrf_tok"
}

update_session_from_headers() {
    local header_file="$1"
    [[ ! -f "$header_file" ]] && return
    local new_token new_csrf token_changed=0 cookie_name
    cookie_name=$(session_cookie_name)
    new_token=$(grep -iE "^set-cookie:[[:space:]]*${cookie_name}=" "$header_file" \
        | head -1 \
        | sed -E "s/^[^:]+:[[:space:]]*${cookie_name}=([^;]+).*/\1/" \
        | tr -d '\r\n' || true)
    new_csrf=$(grep -iE '^(x-updated-csrf-token|x-csrf-token):' "$header_file" | tail -1 \
        | sed -E 's/^[^:]+:[[:space:]]*//' | tr -d '\r\n' || true)
    if [[ -n "$new_token" && "$new_token" != "$session_token" ]]; then session_token="$new_token"; token_changed=1; fi
    if [[ -n "$new_csrf" && "$new_csrf" != "$csrf_token" ]]; then csrf_token="$new_csrf"; token_changed=1; fi
    (( token_changed )) && save_session
}

unifi_login() {
    local quiet_mode="${1:-}"
    local login_url header_file http_code login_payload

    if [[ "$UNIFI_TYPE" == "unifi-os" ]]; then
        login_url="${UNIFI_CONTROLLER_URL}/api/auth/login"
    else
        login_url="${UNIFI_CONTROLLER_URL}/api/login"
    fi

    header_file=$(mktemp) || { log "ERROR: [1/2] cannot create temp file in /tmp"; log "ERROR: [2/2] check space, read-only or immutable -abort"; exit 1; }
    # Pass username/password to jq via environment, not --arg, so the
    # plaintext password never appears in jq's own argv (readable by any
    # local user via /proc/<pid>/cmdline). Environment is only readable by
    # the same user or root (/proc/<pid>/environ).
    login_payload=$(UH_JQ_USER="$UNIFI_USERNAME" UH_JQ_PASS="$UNIFI_PASSWORD" jq -n \
        '{username: env.UH_JQ_USER, password: env.UH_JQ_PASS}')

    # Body goes to curl via stdin (--data-binary @-), not -d, for the same
    # reason: -d "$login_payload" would put the password in curl's argv too.
    local tls_opts=(-k)
    [[ -n "${UNIFI_CERT_PIN:-}" ]] && tls_opts=(-k --pinnedpubkey "$UNIFI_CERT_PIN")
    http_code=$(curl -s "${tls_opts[@]}" \
        -D "$header_file" \
        -o /dev/null \
        -w "%{http_code}" \
        -X POST "$login_url" \
        -H "Content-Type: application/json" \
        --data-binary @- \
        --connect-timeout 10 --max-time 40 <<< "$login_payload" 2>/dev/null || true)
    http_code="${http_code:-000}"

    if [[ "$http_code" != "200" ]]; then
        if [[ "$quiet_mode" == "quiet" ]]; then
            log "INFO: UniFi login failed (HTTP $http_code), retry in grace"
        else
            log "INFO: UniFi login failed (HTTP $http_code) -skip"
        fi
        rm -f "$header_file"
        return 1
    fi

    local new_csrf new_token cookie_name
    cookie_name=$(session_cookie_name)
    new_token=$(grep -iE "^set-cookie:[[:space:]]*${cookie_name}=" "$header_file" \
        | head -1 \
        | sed -E "s/^[^:]+:[[:space:]]*${cookie_name}=([^;]+).*/\1/" \
        | tr -d '\r\n' || true)

    if [[ -z "$new_token" ]]; then
        log "INFO: login OK but ${cookie_name} cookie not found -skip"
        rm -f "$header_file"
        return 1
    fi

    session_token="$new_token"

    # UniFi OS embeds the CSRF token inside the JWT payload (csrfToken field).
    # Extract it from the second segment of the JWT (base64-encoded JSON).
    local jwt_payload pad_len padded_jwt
    jwt_payload=$(echo "$new_token" | cut -d'.' -f2 | tr '_-' '/+')
    pad_len=$(( (4 - ${#jwt_payload} % 4) % 4 ))
    padded_jwt="$jwt_payload"
    if (( pad_len > 0 )); then
        padded_jwt="${jwt_payload}$(printf '%*s' "$pad_len" '' | tr ' ' '=')"
    fi
    new_csrf=$(echo "$padded_jwt" | base64 -d 2>/dev/null \
        | jq -r '.csrfToken // empty' 2>/dev/null || true)

    # Fallback: check response headers (classic UniFi controller).
    # Header file must still exist at this point -- do not delete it before here.
    if [[ -z "$new_csrf" ]]; then
        new_csrf=$(grep -iE '^(x-updated-csrf-token|x-csrf-token):' "$header_file" \
            | tail -1 | sed -E 's/^[^:]+:[[:space:]]*//' | tr -d '\r\n' || true)
    fi

    rm -f "$header_file"

    csrf_token="$new_csrf"
    save_session
    log "INFO: UniFi login OK"
}

api_get() {
    local api_url="$1"
    load_session

    local header_file
    header_file=$(mktemp) || { log "ERROR: [1/2] cannot create temp file in /tmp"; log "ERROR: [2/2] check space, read-only or immutable -abort"; exit 1; }

    # Headers go through stdin so the session never appears in curl's argv
    local auth_headers curl_args=(-s -k -w "\n__CODE__:%{http_code}" -D "$header_file"
        -H @-)
    [[ -n "${UNIFI_CERT_PIN:-}" ]] && curl_args+=(--pinnedpubkey "$UNIFI_CERT_PIN")
    auth_headers="Cookie: $(session_cookie_name)=${session_token}"
    [[ -n "$csrf_token" ]] && auth_headers+=$'\n'"x-csrf-token: $csrf_token"

    local raw_response http_code response_body
    raw_response=$(curl --max-time "$UHM_API_TIMEOUT_SECONDS" "${curl_args[@]}" "$api_url" <<< "$auth_headers" 2>/dev/null || true)
    http_code="${raw_response##*__CODE__:}"
    response_body="${raw_response%$'\n'__CODE__:*}"
    update_session_from_headers "$header_file"

    if [[ "$http_code" == "401" ]]; then
        log "INFO: session expired, re-authenticating"
        if ! unifi_login; then
            log "INFO: re-authentication failed -skip"
            rm -f "$header_file"
            echo "{}"
            return 1
        fi
        load_session
        curl_args=(-s -k -w "\n__CODE__:%{http_code}" -D "$header_file"
            -H @-)
        [[ -n "${UNIFI_CERT_PIN:-}" ]] && curl_args+=(--pinnedpubkey "$UNIFI_CERT_PIN")
        auth_headers="Cookie: $(session_cookie_name)=${session_token}"
        [[ -n "$csrf_token" ]] && auth_headers+=$'\n'"x-csrf-token: $csrf_token"
        raw_response=$(curl --max-time "$UHM_API_TIMEOUT_SECONDS" "${curl_args[@]}" "$api_url" <<< "$auth_headers" 2>/dev/null || true)
        http_code="${raw_response##*__CODE__:}"
        response_body="${raw_response%$'\n'__CODE__:*}"
        update_session_from_headers "$header_file"
    fi

    rm -f "$header_file"

    if [[ -z "$http_code" ]]; then
        log "INFO: API GET ${api_url##*/${UNIFI_SITE}/} timeout -skip"
        echo "{}"
        return 0
    fi
    if [[ "$http_code" != "200" ]]; then
        log "INFO: API GET ${api_url##*/${UNIFI_SITE}/} -> HTTP $http_code -skip"
        echo "{}"
        return 0
    fi

    echo "$response_body"
}

api_post() {
    local api_url="$1" login_payload="$2"
    load_session

    local header_file
    header_file=$(mktemp) || { log "ERROR: [1/2] cannot create temp file in /tmp"; log "ERROR: [2/2] check space, read-only or immutable -abort"; exit 1; }

    # Headers go through stdin so the session never appears in curl's argv
    local auth_headers curl_args=(-s -k -w "\n__CODE__:%{http_code}" -D "$header_file"
        -X POST
        -H "Content-Type: application/json"
        -H @-)
    [[ -n "${UNIFI_CERT_PIN:-}" ]] && curl_args+=(--pinnedpubkey "$UNIFI_CERT_PIN")
    auth_headers="Cookie: $(session_cookie_name)=${session_token}"
    [[ -n "$csrf_token" ]] && auth_headers+=$'\n'"x-csrf-token: $csrf_token"

    local raw_response http_code
    raw_response=$(curl --max-time "$UHM_API_TIMEOUT_SECONDS" "${curl_args[@]}" -d "$login_payload" "$api_url" <<< "$auth_headers" 2>/dev/null || true)
    http_code="${raw_response##*__CODE__:}"
    update_session_from_headers "$header_file"

    if [[ "$http_code" == "401" ]]; then
        log "INFO: session expired on POST, re-authenticating"
        if ! unifi_login; then
            log "INFO: re-authentication failed on POST -skip"
            rm -f "$header_file"
            echo "$http_code"
            return 1
        fi
        load_session
        curl_args=(-s -k -w "\n__CODE__:%{http_code}" -D "$header_file"
            -X POST
            -H "Content-Type: application/json"
            -H @-)
        [[ -n "${UNIFI_CERT_PIN:-}" ]] && curl_args+=(--pinnedpubkey "$UNIFI_CERT_PIN")
        auth_headers="Cookie: $(session_cookie_name)=${session_token}"
        [[ -n "$csrf_token" ]] && auth_headers+=$'\n'"x-csrf-token: $csrf_token"
        raw_response=$(curl --max-time "$UHM_API_TIMEOUT_SECONDS" "${curl_args[@]}" -d "$login_payload" "$api_url" <<< "$auth_headers" 2>/dev/null || true)
        http_code="${raw_response##*__CODE__:}"
        update_session_from_headers "$header_file"
    fi

    rm -f "$header_file"
    echo "$http_code"
}

# STEP 1: VOUCHER CACHE
# Fetches every voucher once per cycle
load_all_vouchers() {
    local api_url exit_code voucher_total
    api_url=$(api_path "stat/voucher")
    voucher_cache=$(api_get "$api_url")
    exit_code=$(echo "$voucher_cache" | jq -r '.meta.rc // empty' 2>/dev/null || true)
    if [[ "$exit_code" != "ok" ]]; then
        vouchers_ok=0
        log "INFO: Could not load vouchers (rc=${exit_code:-empty}) -skip"
        voucher_cache=""
        voucher_count=0
        return
    fi
    vouchers_ok=1
    voucher_total=$(echo "$voucher_cache" | jq '.data | length' 2>/dev/null || echo 0)
    voucher_count="$voucher_total"
}

# IP AND HOSTNAME ASSIGNMENT
# Picks a free address from the hotspot range
# NOTE: called inside $() subshells -- no log(), no side effects.
# Returns "IP;hostname" via stdout only. Guest number is derived from the
# candidate IP's position in the hotspot range, not parsed from hostnames.
assign_ip_and_hostname() {
    # Used IPs are collected once into a lookup table instead of one grep per
    # candidate IP -- O(range size) instead of O(range size * UHM_MACAUTH size).
    local -A used_ips=()
    local client_ip
    while IFS= read -r client_ip; do
        [[ -n "$client_ip" ]] && used_ips["$client_ip"]=1
    done < <(awk -F';' '{print $3}' "$UHM_MACAUTH" 2>/dev/null)

    # Defense-in-depth only (already validated by KEY CHECK); must never
    # log() since this runs inside a $(...) subshell.
    if ! [[ "$UHM_INI_RANGE" =~ $UH_IPV4 ]] || ! [[ "$UHM_END_RANGE" =~ $UH_IPV4 ]]; then
        return 1
    fi

    local candidate_int candidate_ip
    for (( candidate_int=hotspot_ini_int; candidate_int<=hotspot_end_int; candidate_int++ )); do
        candidate_ip=$(int_to_ip "$candidate_int")
        [[ -n "${used_ips[$candidate_ip]+x}" ]] && continue
        echo "${candidate_ip};guest$(( candidate_int - hotspot_ini_int + 1 ))"
        return 0
    done
    return 1
}

# LEASE REMOVAL QUEUE
# Records which leases uhmleases.sh must drop
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
queue_lease_removal() {
    local mac_addr="$1"
    local lc_mac
    lc_mac="${mac_addr,,}"
    if grep -qxF "$lc_mac" "$UHM_QUEUE" 2>/dev/null; then
        return 0
    fi
    if echo "$lc_mac" >> "$UHM_QUEUE" 2>/dev/null; then
        log "INFO: Queued lease removal for $lc_mac"
        return 0
    fi
    log "INFO: queue write failed for $lc_mac -skip"
    return 1
}

# MAC LIST WATCHER
# Not a cycle step: flags a reload when a mac-*.txt changes
# NOT one of the numbered cycle steps and NOT part of the ACL snapshot/reload
# machinery above (acl_snapshot_*, uhm-queue.txt) -- deliberately separate, per
# the invariant that uhmd.sh never processes mac-*.txt content (only
# uhmleases.sh does). This only fingerprints the files (combined md5sum of
# path+content, so an add/remove/edit of any mac-*.txt all count) to detect
# that *something* changed, with zero parsing of MACs/status.
#
# A change detected this cycle does NOT reload immediately -- it only sets
# mac_reload_pending for check_and_reload_if_changed later in this cycle,
# so it never causes a second, separate uhmreload.sh invocation in the same run
# as one already triggered by the uhm-auth/blockdhcp/queue/uhm-grace diff.
# Prints the raw hash of mac-*.txt and the hash of their content, which
# ignores order, empty lines and lines repeated exactly
mac_lists_hashes() {
    local mac_files=()
    shopt -s nullglob
    mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    if (( ${#mac_files[@]} == 0 )); then
        echo "none none"
        return
    fi
    printf '%s %s\n' \
        "$(md5sum "${mac_files[@]}" 2>/dev/null | sort | md5sum | awk '{print $1}')" \
        "$(awk '$0 != "" {print FILENAME ";" $0}' "${mac_files[@]}" 2>/dev/null \
            | LC_ALL=C sort -u | md5sum | awk '{print $1}')"
}

check_mac_lists_changed() {
    local cur_hash cur_norm
    read -r cur_hash cur_norm < <(mac_lists_hashes)

    if [[ -n "$mac_lists_hash_prev" && "$cur_hash" != "$mac_lists_hash_prev" ]]; then
        mac_reload_pending=1
        log "INFO: mac-*.txt changed, reload queued"
    fi
    mac_lists_hash_prev="$cur_hash"
    mac_lists_norm_prev="$cur_norm"
}

# MANAGED MAC CHECK
# Answers whether a MAC is listed in any mac-*.txt
# True if $1 is listed in ANY mac-*.txt, active (a;) or deactivated (#a;).
# Read the files on each call. A managed device may still have a voucher
# session in stat/guest. Keep it out of uhm-auth.txt regardless of its
# portal status (see MANAGED MAC AUTHORIZATION).
is_managed_mac() {
    local list_mac="${1,,}" mac_file
    [[ -z "$list_mac" ]] && return 1
    [[ "$list_mac" =~ $UH_MAC ]] || return 1
    shopt -s nullglob
    local mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    for mac_file in "${mac_files[@]}"; do
        grep -qiE "^#?a;${list_mac};" "$mac_file" 2>/dev/null && return 0
    done
    return 1
}

# All ACTIVE (not commented) MACs across mac-*.txt, lowercased, one per line.
# Used only by authorize_managed_macs() below -- a deactivated ("#a;...")
# entry has already lost its fixed address and joined the blockdhcp class
# (see uhmleases.sh), so it must never be granted a UniFi authorization either.
list_managed_macs() {
    shopt -s nullglob
    local mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    (( ${#mac_files[@]} == 0 )) && return
    awk -F';' '/^a;/{print tolower($2)}' "${mac_files[@]}" 2>/dev/null \
        | grep -E "$UH_MAC" | sort -u
}

# MANAGED MAC AUTHORIZATION
# Authorizes managed devices via the API, never with a voucher
# On any WLAN configured as Guest/Hotspot (check README UNIFI PRE-CONFIGURATION),
# UniFi enforces its own captive-portal state per client via the "authorized"
# flag in stat/sta -- entirely independent of pydhcpd's fixed-address DHCP
# bypass or uhmiptables.sh's firewall rules. A mac-*.txt device is still held
# at the portal by the AP until UniFi itself marks it authorized, no matter
# how correct its DHCP/firewall state is.
#
# Only acts on a managed MAC currently reported by stat/sta with
# authorized=false (mirrors is_managed_mac's own on-disk-truth philosophy: no
# separate cache of "already authorized" is kept, so this is naturally
# idempotent and self-heals if UniFi's own authorization ever lapses).
# The duration is not a value of uhm's own: UniFi's authorize-guest takes
# minutes, so it is derived from AUTHORIZED_LEASE_TIME (pydhcp.env, pydhcp's
# own value in seconds, default 2592000 = 30 days) divided by 60. A
# mac-*.txt device already gets that lease time from pydhcpd, so its portal
# authorization follows the same policy instead of duplicating it under a
# second name and unit. It is renewed well before expiry simply by virtue of
# running every cycle and re-checking authorized==false -- a device is
# authorized again long before its previous grant would run out, so in
# practice it is never seen unauthorized.
authorize_managed_macs() {
    local sta_data="$1" exit_code mac_addr is_authorized auth_minutes api_url http_code
    exit_code=$(echo "$sta_data" | jq -r '.meta.rc // empty' 2>/dev/null || true)
    [[ "$exit_code" != "ok" ]] && return

    auth_minutes=$(( AUTHORIZED_LEASE_TIME / 60 ))
    (( auth_minutes < 1 )) && auth_minutes=1

    local managed_macs
    managed_macs=$(list_managed_macs)
    [[ -z "$managed_macs" ]] && return

    while IFS= read -r mac_addr; do
        [[ -z "$mac_addr" ]] && continue
        is_authorized=$(echo "$sta_data" | jq -r --arg m "$mac_addr" '
            .data[] | select((.mac // "" | ascii_downcase) == $m) | .authorized
        ' 2>/dev/null | head -1)
        # Not currently connected (no stat/sta entry) -- nothing to authorize
        # yet; picked up automatically once it associates and appears there.
        [[ -z "$is_authorized" || "$is_authorized" == "null" ]] && continue
        [[ "$is_authorized" == "true" ]] && continue

        api_url=$(api_path "cmd/stamgr")
        http_code=$(api_post "$api_url" "{\"cmd\":\"authorize-guest\",\"mac\":\"${mac_addr}\",\"minutes\":${auth_minutes}}")
        if [[ "$http_code" == "200" ]]; then
            log "INFO: Authorized managed MAC $mac_addr in UniFi"
        else
            log "INFO: $mac_addr authorize failed (HTTP $http_code) -skip"
        fi
    done <<< "$managed_macs"
}

# STEP 0: MALFORMED LINES
# Drops or reports lines that do not match the ACL format
# First thing in every cycle, before any step opens an ACL list. The temporary
# lists this daemon owns are cleaned here. The two authorization lists are not:
# mac-*.txt is never touched at all, and uhm-auth.txt is only reported --
# deleting a line there would revoke access with nothing on record but its
# disappearance, so it is left for uhmleases.sh to abort on.
check_malformed() {
    local check_file="$1" line_pattern="$2" check_ip="${3:-1}" on_malformed="${4:-drop}"
    [[ -f "$check_file" ]] || return 0
    local tmp_file env_line client_ip dropped_count=0 write_failed=0
    tmp_file=$(mktemp "${check_file}.XXXXXX") || { log "ERROR: [1/2] cannot create temp file"; log "ERROR: [2/2] check space, read-only or immutable -abort"; exit 1; }
    temp_files+=("$tmp_file")
    while IFS= read -r env_line || [[ -n "$env_line" ]]; do
        [[ -z "$env_line" ]] && continue
        if ! [[ "$env_line" =~ $line_pattern ]]; then
            if [[ "$on_malformed" == "report" ]]; then
                log "WARNING: malformed line in $(basename "$check_file") -alert"
            else
                log "INFO: malformed line dropped from $(basename "$check_file")"
            fi
            (( dropped_count++ )) || true
            continue
        fi
        if (( check_ip )); then
            client_ip=$(printf '%s' "$env_line" | cut -d';' -f3)
            if ! [[ "$client_ip" =~ $UH_IPV4 ]]; then
                if [[ "$on_malformed" == "report" ]]; then
                    log "WARNING: invalid IP in $(basename "$check_file") -alert"
                else
                    log "INFO: invalid IP dropped from $(basename "$check_file")"
                fi
                (( dropped_count++ )) || true
                continue
            fi
        fi
        printf '%s\n' "$env_line" >> "$tmp_file" || write_failed=1
    done < "$check_file"
    if (( write_failed )); then
        log "WARNING: cannot normalize $(basename "$check_file") -alert"
        rm -f "$tmp_file"
        return 1
    fi
    if [[ "$on_malformed" == "report" ]]; then
        rm -f "$tmp_file"
        return 0
    fi
    if (( dropped_count > 0 )); then
        if ! mv -fT -- "$tmp_file" "$check_file"; then
            rm -f -- "$tmp_file"
            log "WARNING: cannot normalize $(basename "$check_file") -alert"
            return 1
        fi
        chmod 600 "$check_file"
    else
        rm -f "$tmp_file"
    fi
}

check_malformed_lines() {
    local mac_re="$UH_MAC_RE"
    local ip_re='[0-9.]+'
    local host_re='[A-Za-z0-9._-]{1,63}'
    check_malformed "$UHM_MACAUTH" "^#?a;${mac_re};${ip_re};${host_re};[0-9]+;$" 1 report
    check_malformed "$UHM_GRACE"   "^a;${mac_re};${ip_re};${host_re};[0-9]+;$"
    check_malformed "$ACL_BLOCK_FILE"  "^a;${mac_re};${ip_re};${host_re};$"
    check_malformed "$UHM_QUEUE"   "^${mac_re}$" 0
}

# STEP 3: MAC LIST DEDUPLICATION
# Removes a MAC repeated across the ACL files
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
dedup_mac_lists() {
    local all_macs
    all_macs=$(
        awk -F';' '/^a;/{print tolower($2)}' "$UHM_MACAUTH" 2>/dev/null \
          | grep -E "$UH_MAC" \
          | sort -u || true
    )

    local sanitized_block=0
    local discarded_block=0
    local write_failed=0

    if [[ -f "$ACL_BLOCK_FILE" ]]; then
        local tmp_block
        tmp_block=$(mktemp "${ACL_BLOCK_FILE}.XXXXXX") || { log "ERROR: [1/2] cannot create temp file"; log "ERROR: [2/2] check space, read-only or immutable -abort"; exit 1; }
        temp_files+=("${tmp_block}")
        while IFS= read -r env_line || [[ -n "$env_line" ]]; do
            [[ -z "$env_line" ]] && continue
            if [[ "$env_line" != "a;"* ]]; then
                echo "$env_line" >> "$tmp_block" || write_failed=1
                continue
            fi
            local block_mac block_ip block_name field_count
            IFS=';' read -r _ block_mac block_ip block_name _ <<< "$env_line"
            block_mac="${block_mac,,}"
            if grep -qxF -- "$block_mac" <<< "$all_macs"; then
                log "INFO: duplicate $block_mac removed from blockdhcp.txt"
                continue
            fi
            field_count=$(echo "$env_line" | tr -cd ';' | wc -c)
            if (( field_count != 4 )); then
                if [[ "$block_mac" =~ $UH_MAC ]] && \
                   [[ "$block_ip" =~ $UH_IPV4 ]] && \
                   [[ "$block_name" =~ ^[A-Za-z0-9._-]{1,63}$ ]]; then
                    echo "a;${block_mac};${block_ip};${block_name};" >> "$tmp_block" || write_failed=1
                    (( sanitized_block++ )) || true
                else
                    log "INFO: malformed blockdhcp line -skip"
                    (( discarded_block++ )) || true
                fi
            else
                echo "$env_line" >> "$tmp_block" || write_failed=1
            fi
        done < "$ACL_BLOCK_FILE"
        if (( write_failed )); then
            log "WARNING: cannot rebuild blockdhcp.txt -alert"
            rm -f "$tmp_block"
            return 1
        fi
        local after_lines
        after_lines=$(wc -l < "$tmp_block" 2>/dev/null || echo -1)
        if (( after_lines < 0 )); then
            log "INFO: cannot count blockdhcp.txt, not updated -skip"
            rm -f "$tmp_block"
        else
            if ! mv -fT -- "$tmp_block" "$ACL_BLOCK_FILE"; then
                log "WARNING: cannot replace blockdhcp.txt -alert"
                rm -f -- "$tmp_block"
                return 1
            fi
            chmod 600 "$ACL_BLOCK_FILE"
        fi
    fi

    if (( sanitized_block > 0 )); then
        log "INFO: blockdhcp.txt fixed $sanitized_block lines -fixed"
    fi
    if (( discarded_block > 0 )); then
        log "INFO: blockdhcp.txt dropped $discarded_block bad lines"
    fi
}

# STEP 4: SORT ACL FILES
# Rewrites each list ordered by IP
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
sort_acl_files() {
    local tmp_file

    if [[ -s "$UHM_MACAUTH" ]]; then
        tmp_file=$(mktemp "${UHM_MACAUTH}.XXXXXX") || { log "ERROR: [1/2] cannot create temp file"; log "ERROR: [2/2] check space, read-only or immutable -abort"; exit 1; }
        temp_files+=("${tmp_file}")
        if ! sort -t';' -k3,3V "$UHM_MACAUTH" | uniq > "$tmp_file"; then
            log "WARNING: cannot sort uhm-auth.txt -alert"
            rm -f "$tmp_file"
            return 1
        fi
        if [[ ! -s "$tmp_file" ]]; then
            log "INFO: $(basename "$UHM_MACAUTH") sorted empty; no update -skip"
            return
        fi
        if ! mv -fT -- "$tmp_file" "$UHM_MACAUTH"; then
            log "WARNING: cannot replace uhm-auth.txt -alert"
            rm -f -- "$tmp_file"
            return 1
        fi
        chmod 600 "$UHM_MACAUTH"
    fi
}

# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
add_mac_to_acl() {
    local mac_addr="$1" client_ip="$2" client_name="$3" end_time="$4"

    if [[ ! "$mac_addr" =~ $UH_MAC ]]; then
        log "INFO: bad MAC '$mac_addr' -skip"
        return 1
    fi

    if [[ "$client_ip" == *';'* || "$client_name" == *';'* || "$end_time" == *';'* ]]; then
        log "INFO: ';' in ACL field, mac=$mac_addr -skip"
        return 1
    fi

    local new_line="a;${mac_addr};${client_ip};${client_name};${end_time};"

    if grep -qi "^a;${mac_addr};" "$UHM_MACAUTH" 2>/dev/null; then
        local existing_end
        existing_end=$(grep -i "^a;${mac_addr};" "$UHM_MACAUTH" | head -1 | awk -F';' '{print $5}')
        if [[ "$end_time" != "$existing_end" ]]; then
            local escaped_line
            escaped_line=$(printf '%s' "$new_line" | sed -e 's/[\&|/]/\\&/g')
            if ! sed -i "s|^a;${mac_addr};.*|${escaped_line}|I" "$UHM_MACAUTH"; then
                log "INFO: end_time update failed for $mac_addr -skip"
                return 1
            fi
            log "INFO: $mac_addr now expires $(date -d "@$end_time" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "$end_time")"
        fi
    else
        if ! queue_lease_removal "$mac_addr"; then
            return 1
        fi
        if ! echo "$new_line" >> "$UHM_MACAUTH"; then
            log "WARNING: cannot write uhm-auth.txt -alert"
            return 1
        fi
        local exp_human
        exp_human=$(date -d "@$end_time" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "$end_time")
        log "INFO: Authorized $mac_addr until $exp_human"
    fi

    return 0
}

# STEP 5: CLEAN EXPIRED MACS
# Removes entries whose authorization time is over
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
clean_expired_macs() (
    local now_epoch mac_addr recovery="$UHM_MACAUTH.expiry"
    local tmp_file="$UHM_MACAUTH.expiry/auth.next" queue_tmp="$UHM_QUEUE.expiry-stage"
    local expired_macs=()
    now_epoch=$(date +%s)
    if ! { mkdir -m 700 -- "$recovery" &&
           (umask 077; set -o noclobber; : > "$tmp_file"); }; then
        log "WARNING: cannot stage uhm-auth.txt -alert"
        return 1
    fi

    local before_count=0
    before_count=$(grep -c '^#\{0,1\}a;' "$UHM_MACAUTH" 2>/dev/null); before_count=$(( ${before_count:-0} + 0 ))
    local moved_count=0

    while IFS= read -r env_line || [[ -n "$env_line" ]]; do
        [[ -z "$env_line" ]] && continue
        # Unlike mac-*.txt (no expiry concept at all), a uhm-auth.txt entry is
        # keyed to a voucher's END_TIME_EPOCH regardless of active ("a;") or
        # deactivated ("#a;") state -- what matters is the MAC's voucher
        # lifecycle, not whether the admin happened to comment the line.
        # Active and commented entries are both checked here; only a line
        # that doesn't even look like an ACL entry passes through untouched.
        # An unreadable END_TIME_EPOCH is released like an expired one: with
        # no known expiry the entry cannot be sustained, and keeping it would
        # hold a hotspot IP forever whenever the client never reassociates
        # (the revoke step only ever sees MACs stat/sta currently reports).
        # It repairs itself: a client whose voucher is still valid is promoted
        # again next cycle by process_sessions, with an end_time from UniFi.
        if [[ "$env_line" != "a;"* && "$env_line" != "#a;"* ]]; then
            printf '%s\n' "$env_line" >> "$tmp_file" || return 1
            continue
        fi
        local end_time
        end_time=$(echo "$env_line" | awk -F';' '{print $5}')
        mac_addr=$(echo "$env_line" | awk -F';' '{print $2}')
        if [[ -z "$end_time" ]] || ! [[ "$end_time" =~ $UH_UINT ]] || ! uh_fits "$end_time"; then
            log "WARNING: $mac_addr invalid ACL expiry -alert"
            expired_macs+=("${mac_addr,,}")
            (( moved_count++ )) || true
        elif (( now_epoch <= end_time )); then
            printf '%s\n' "$env_line" >> "$tmp_file" || return 1
        else
            log "INFO: Expired $mac_addr at $(date -d "@$end_time" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "$end_time")"
            expired_macs+=("${mac_addr,,}")
            (( moved_count++ )) || true
        fi
    done < "$UHM_MACAUTH"

    local after_count
    after_count=$(grep -c '^#\{0,1\}a;' "$tmp_file" 2>/dev/null); after_count=$(( ${after_count:-0} + 0 ))
    if (( before_count - after_count != moved_count )); then
        log "INFO: uhm-auth.txt not updated: expired count differs -skip"
        recover_uhm_expiry "$UHM_MACAUTH" "$UHM_QUEUE"
        return
    fi
    if ! chmod 600 "$tmp_file"; then
        log "WARNING: cannot set uhm-auth.txt permissions -alert"
        return 1
    fi

    if (( moved_count > 0 )); then
        if ! { cp -p -- "$UHM_MACAUTH" "$recovery/auth.before" &&
               (umask 077; set -o noclobber; : > "$queue_tmp") &&
               cp -p -- "$UHM_QUEUE" "$queue_tmp"; }; then
            log "WARNING: cannot prepare lease removals -alert"
            return 1
        fi
        for mac_addr in "${expired_macs[@]}"; do
            if ! grep -qxF -- "$mac_addr" "$queue_tmp" &&
               ! printf '%s\n' "$mac_addr" >> "$queue_tmp"; then
                log "WARNING: cannot queue lease removal $mac_addr -alert"
                return 1
            fi
        done
        if ! mv -fT -- "$queue_tmp" "$UHM_QUEUE.expiry-next"; then
            log "WARNING: cannot prepare lease removal publication -alert"
            return 1
        fi
    fi

    if ! mv -fT -- "$tmp_file" "$UHM_MACAUTH"; then
        log "WARNING: cannot replace uhm-auth.txt -alert"
        rm -f -- "$tmp_file"
        return 1
    fi
    if (( moved_count > 0 )); then
        if ! mv -fT -- "$UHM_QUEUE.expiry-next" "$UHM_QUEUE"; then
            log "WARNING: cannot publish lease removals -alert"
            return 1
        fi
    fi
    recover_uhm_expiry "$UHM_MACAUTH" "$UHM_QUEUE"
)

# STEP 6: DETECT NEW CLIENTS
# Reads pydhcpd.leases and queues what it has not seen
# Scans pydhcpd.leases for MACs that aren't yet known to any of uhmd's own
# ACL sources (uhm-auth, blockdhcp, uhm-grace) and writes them straight
# into uhm-grace.txt with a first-seen timestamp. Excludes mac-*.txt via
# is_managed_mac() (a live, on-disk check, same guard used in
# process_sessions/kick_newly_authorized): read_leases() in uhmleases.sh
# keeps a managed device's lease in pydhcpd.leases indefinitely (it's
# mac_authoritative), so that lease would otherwise match this step's own
# subnet check on every single cycle -- re-adding the MAC to
# uhm-grace.txt right after each reload's check_duplicate() removes it,
# forcing a new reload (and a pydhcpd/firewall restart) every
# POLL_INTERVAL, forever, for as long as the device stays connected.
#
# No fixed hotspot-range IP is assigned here and no lease removal is
# queued -- uhm-grace clients keep their existing pydhcpd pool lease until they
# enter a voucher or their grace timer expires (handled by uhmleases.sh).
# Writing uhm-grace.txt is enough to be picked up by the snapshot taken in
# step 2, so check_and_reload_if_changed (step 9) detects the change and
# triggers UHM_RELOAD, which runs uhmleases.sh to do the actual
# classification/expiry/blocking of grace entries.
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
process_new_leases() {
    local pydhcpd_leases="$PYDHCPD_LEASES"
    [[ ! -f "$pydhcpd_leases" ]] && return

    local added_count=0 outside_key
    local -A outside_now=()
    local current_lease="" lease_content=""

    while IFS= read -r env_line; do
        if echo "$env_line" | grep -qE '^lease [0-9.]+ \{$'; then
            current_lease="$env_line"
            lease_content="$env_line"$'\n'
            continue
        fi
        [[ -n "$current_lease" ]] && lease_content+="$env_line"$'\n'

        if [[ "$env_line" == "}" && -n "$current_lease" ]]; then
            local mac_addr client_ip client_name
            mac_addr=$(echo "$lease_content" | grep -oiE "$UH_MAC_RE" | head -1 | tr '[:upper:]' '[:lower:]')
            client_ip=$(echo "$lease_content" | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -1)
            client_name=$(echo "$lease_content" | grep -oE 'client-hostname "[^"]+"' | cut -d'"' -f2 | tr ' ' '_')
            client_name=$(echo "$client_name" | tr -cd 'A-Za-z0-9._-' | cut -c1-63)
            [[ -z "$client_name" ]] && client_name="no_name_$(head -c100 /dev/urandom | sha1sum | head -c10)"

            if [[ -n "$client_ip" ]] && ! [[ "$client_ip" =~ $UH_IPV4 ]]; then
                log "INFO: invalid lease IP $client_ip -skip"
                client_ip=""
            fi

            if [[ -n "$mac_addr" && -n "$client_ip" ]] \
               && ip_in_lan "$client_ip" \
               && ! is_managed_mac "$mac_addr" \
               && ! grep -qi "^a;${mac_addr};" "$ACL_BLOCK_FILE" 2>/dev/null; then
                if [[ "$UNIFI_HOTSPOT_ENABLED" == false ]]; then
                    acl_reload_pending=1
                    return 0
                fi
                if grep -qi "^a;${mac_addr};" "$UHM_MACAUTH" 2>/dev/null \
                   || grep -qi "^a;${mac_addr};" "$UHM_GRACE" 2>/dev/null; then
                    current_lease=""
                    lease_content=""
                    continue
                fi
                echo "a;${mac_addr};${client_ip};${client_name};$(date +%s);" >> "$UHM_GRACE"
                log "INFO: new client $mac_addr $client_ip -> grace"
                (( added_count++ )) || true
            elif [[ -n "$mac_addr" && -n "$client_ip" ]] && ! ip_in_lan "$client_ip"; then
                outside_key="$mac_addr|$client_ip"
                if [[ -z "${outside_seen[$outside_key]:-}" && -z "${outside_now[$outside_key]:-}" ]]; then
                    log "INFO: $mac_addr $client_ip outside LAN -skip"
                fi
                outside_now[$outside_key]=1
            fi
            current_lease=""
            lease_content=""
        fi
    done < "$pydhcpd_leases"

    outside_seen=()
    for outside_key in "${!outside_now[@]}"; do
        outside_seen[$outside_key]=1
    done

    if (( added_count > 0 )); then
        chmod 600 "$UHM_GRACE" 2>/dev/null || true
        log "INFO: added $added_count new client(s) to uhm-grace"
    fi
}

# STEP 7: PROCESS SESSIONS
# Turns each authorized portal session into an ACL entry
# Queries stat/guest. Promotes voucher-authenticated clients to uhm-auth.txt.
# API grants from MANAGED MAC AUTHORIZATION are not voucher sessions.
# Even with a voucher, devices listed in mac-*.txt stay out of uhm-auth.txt
# (see MANAGED MAC CHECK).
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
process_sessions() {
    local api_endpoint sessions_data exit_code added_count=0
    local now_epoch
    now_epoch=$(date +%s)

    api_endpoint=$(api_path "stat/guest")
    sessions_data=$(api_get "$api_endpoint")
    exit_code=$(echo "$sessions_data" | jq -r '.meta.rc // empty' 2>/dev/null || true)
    [[ "$exit_code" != "ok" ]] && { guest_ok=0; log "INFO: sessions step, stat/guest unavailable -skip"; return; }
    guest_ok=1

    # Single-pass voucher lookup: build an end_time -> voucher_code map once
    # instead of one `jq` call per session below. First vcode seen per
    # end_time wins, in case two vouchers share an end_time.
    local -A voucher_by_end=()
    if [[ -n "$voucher_cache" ]]; then
        while IFS=$'\t' read -r end_epoch voucher_code; do
            [[ -n "$end_epoch" && -z "${voucher_by_end[$end_epoch]+x}" ]] && voucher_by_end["$end_epoch"]="$voucher_code"
        done < <(echo "$voucher_cache" | jq -r '
            .data[] | [(.end_time|tostring), (.code // "")] | join("\t")
        ' 2>/dev/null || true)
    fi

    while IFS='|' read -r mac_addr end_time api_authorized_by api_voucher_code; do
        [[ -z "$mac_addr" || "$mac_addr" == "null" ]] && continue
        if ! [[ "$mac_addr" =~ $UH_MAC ]]; then
            log "INFO: UniFi sent an invalid MAC in stat/guest -skip"
            continue
        fi
        [[ -z "$end_time" || "$end_time" == "null" ]] && continue
        if ! [[ "$end_time" =~ $UH_UINT ]] || ! uh_fits "$end_time"; then
            log "INFO: $mac_addr invalid end time in stat/guest -skip"
            continue
        fi
        (( end_time <= now_epoch )) && continue

        # uhm-auth.txt is the voucher list: only a client that actually
        # redeemed one belongs here. stat/guest reports every guest
        # authorization regardless of origin, and UniFi records that origin
        # per session in authorized_by -- "voucher" for a redeemed voucher,
        # "api" for a cmd/stamgr authorize-guest (this daemon's
        # authorize_managed_macs, the UniFi UI, or any external integration).
        # Only the former belongs in this list; the latter carries whatever
        # duration that other grant chose and no voucher backs it.
        # authorized_by is stored on the session itself, so it stays valid
        # even after UniFi auto-purges the voucher on quota exhaustion.
        [[ "$api_authorized_by" != "voucher" ]] && continue

        # Skip managed devices even for voucher sessions (see MANAGED MAC CHECK).
        is_managed_mac "$mac_addr" && continue

        grep -qiE "^#[[:space:]]*a;${mac_addr};" "$UHM_MACAUTH" 2>/dev/null && continue

        if grep -qi "^a;${mac_addr};" "$UHM_MACAUTH" 2>/dev/null; then
            local existing_line existing_ip existing_hostname existing_end
            existing_line=$(grep -i "^a;${mac_addr};" "$UHM_MACAUTH" | head -1)
            existing_ip=$(echo "$existing_line" | awk -F';' '{print $3}')
            existing_hostname=$(echo "$existing_line" | awk -F';' '{print $4}')
            existing_end=$(echo "$existing_line" | awk -F';' '{print $5}')
            [[ "$end_time" == "$existing_end" ]] && continue

            # Renewal of an already-authorized MAC (e.g. an admin manually
            # extended the voucher's end time from the UniFi UI, or any
            # other integration that updates an existing guest session).
            # The IP and hostname it was assigned when the voucher was
            # first redeemed must not change for as long as it stays
            # authorized -- only the expiration time is updated.
            # assign_ip_and_hostname() is never called here since no new
            # IP is needed.
            log "INFO: renewal $mac_addr keeps ip=$existing_ip"
            if add_mac_to_acl "$mac_addr" "$existing_ip" "$existing_hostname" "$end_time"; then
                (( added_count++ )) || true
            fi
            continue
        fi

        if [[ "${revoked_sessions[${mac_addr,,}]:-}" == "$end_time" ]]; then
            continue
        fi

        local assigned_ip="" assigned_hostname=""
        local ip_and_host
        if ! ip_and_host=$(assign_ip_and_hostname); then
            log "INFO: range exhausted for $mac_addr -skip"
            continue
        fi
        assigned_ip=$(echo "$ip_and_host" | cut -d';' -f1)
        assigned_hostname=$(echo "$ip_and_host" | cut -d';' -f2)

        local voucher_code
        if [[ -n "$api_voucher_code" && "$api_voucher_code" != "null" ]]; then
            voucher_code="$api_voucher_code"
        else
            voucher_code="${voucher_by_end[$end_time]:-}"
        fi
        voucher_code=$(printf '%s' "$voucher_code" | tr -cd 'A-Za-z0-9._-')
        # Plain "guestN" (no "-code" suffix) is written whenever voucher_code
        # ends up empty here -- not just from the length guard below.
        # voucher_code is empty when neither source above had it: the API
        # didn't return api_voucher_code AND voucher_by_end[$end_time] had
        # no match, which happens whenever voucher_cache was empty for this
        # cycle (load_all_vouchers() failed, e.g. stat/voucher not yet ready
        # right after a restart -- see the startup grace loop in main()).
        # The length guard below (uhmleases.sh's normalize_acl_file() rejects
        # any uhm-auth.txt hostname over 63 chars and aborts normalization for
        # the whole file) is the second, much rarer way to land here: no known
        # UniFi version actually returns a code long enough to trigger it
        # (observed codes are short, numeric).
        if [[ -n "$voucher_code" ]]; then
            if (( ${#assigned_hostname} + 1 + ${#voucher_code} <= 63 )); then
                assigned_hostname="${assigned_hostname}-${voucher_code}"
            else
                log "INFO: hostname+voucher exceeds 63 chars, voucher omitted"
            fi
        fi

        if ! add_mac_to_acl "$mac_addr" "$assigned_ip" "$assigned_hostname" "$end_time"; then
            continue
        fi
        (( added_count++ )) || true
        # New fixed-address assignment (not a renewal) -- this MAC needs to be
        # kicked off the AP once the reload below applies the new IP, so it
        # reconnects with a clean DHCP DISCOVER instead of racing its old lease.
        newly_authorized_macs+=("$mac_addr")

    done < <(echo "$sessions_data" | jq -r '
        .data[]
        | select(.mac != null and .mac != "")
        | select(.end != null)
        | [(.mac | ascii_downcase), (.end | tostring), (.authorized_by // ""), (.voucher_code // "")]
        | join("|")
    ' 2>/dev/null || true)

    sessions_authorized=$added_count
}

# STEP 8: REVOKE UNAUTHORIZED
# Removes what the controller no longer reports as authorized
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
revoke_unauthorized() {
    local sta_data="$1"
    local exit_code
    exit_code=$(echo "$sta_data" | jq -r '.meta.rc // empty' 2>/dev/null || true)
    [[ "$exit_code" != "ok" ]] && { log "INFO: revoke step, stat/sta unavailable -skip"; return; }

    # Single-pass lookup: build a mac -> authorized map once instead of one
    # `jq` call per line of UHM_MACAUTH below. First match wins per MAC.
    local -A sta_authorized=()
    while IFS=$'\t' read -r sta_mac sta_auth; do
        [[ -n "$sta_mac" && -z "${sta_authorized[$sta_mac]+x}" ]] && sta_authorized["$sta_mac"]="$sta_auth"
    done < <(echo "$sta_data" | jq -r '
        .data[] | [(.mac|ascii_downcase), (.authorized|tostring)] | join("\t")
    ' 2>/dev/null || true)

    local revoked_mac
    for revoked_mac in "${!revoked_sessions[@]}"; do
        [[ "${sta_authorized[$revoked_mac]:-}" != "false" ]] && unset "revoked_sessions[$revoked_mac]"
    done

    local revoked_count=0
    local macs_to_revoke=()

    while IFS=';' read -r acl_status mac_addr client_ip client_name end_time _ || [[ -n "$acl_status" ]]; do
        [[ "$acl_status" != "a" ]] && continue
        [[ -z "$mac_addr" ]] && continue

        # Skip MACs authorized earlier in this same cycle (process_sessions,
        # via stat/guest) -- UniFi can take a moment to propagate a fresh
        # voucher authorization into stat/sta, so checking it here right
        # away can still see a stale authorized=false and revoke what was
        # just granted, only to re-authorize and kick it again next cycle.
        local mac_lc="${mac_addr,,}" newly_mac skip_revoke=0
        for newly_mac in "${newly_authorized_macs[@]+"${newly_authorized_macs[@]}"}"; do
            [[ "${newly_mac,,}" == "$mac_lc" ]] && { skip_revoke=1; break; }
        done
        (( skip_revoke )) && continue

        local is_authorized="${sta_authorized[$mac_lc]:-}"
        if [[ "$is_authorized" == "false" ]]; then
            macs_to_revoke+=("$mac_addr")
            revoked_sessions["$mac_lc"]="$end_time"
        fi
    done < "$UHM_MACAUTH"

    local mac_addr
    for mac_addr in "${macs_to_revoke[@]+"${macs_to_revoke[@]}"}"; do
        [[ -z "$mac_addr" ]] && continue
        if [[ ! "$mac_addr" =~ $UH_MAC ]]; then
            log "WARNING: bad MAC '$mac_addr' -alert"
            continue
        fi
        log "INFO: Revoking $mac_addr, unauthorized in UniFi"
        if ! queue_lease_removal "$mac_addr"; then
            log "INFO: keeping $mac_addr, will retry -skip"
            continue
        fi
        if sed -i "/^a;${mac_addr};/Id" "$UHM_MACAUTH" 2>/dev/null; then
            (( revoked_count++ )) || true
        else
            log "INFO: remove failed for $mac_addr -skip"
        fi
    done

    revoked_total=$revoked_count
}

# STEP 2: ACL SNAPSHOT
# Baseline used later to decide whether a reload is needed
# The uhm-auth.txt baseline is kept between cycles, so an edit made between
# two cycles is detected. It is renewed on reload, or when a complete reload
# started outside this daemon already applied the current list.
snapshot_acls() {
    local cur_auth
    cur_auth=$(md5sum "$UHM_MACAUTH" 2>/dev/null | awk '{print $1}')
    if [[ "$UNIFI_HOTSPOT_ENABLED" == false || -z "$acl_snapshot_hotspot" \
          || "$cur_auth" == "$(cat "$auth_mark" 2>/dev/null)" ]]; then
        acl_snapshot_hotspot="$cur_auth"
    fi
    if [[ -z "$acl_snapshot_block" ]]; then
        acl_snapshot_block=$(md5sum "$ACL_BLOCK_FILE" 2>/dev/null | awk '{print $1}')
    fi
    acl_snapshot_queue=$(md5sum "$UHM_QUEUE" 2>/dev/null | awk '{print $1}')
    acl_snapshot_grace=$(md5sum "$UHM_GRACE" 2>/dev/null | awk '{print $1}')
}

# STEP 9: RELOAD IF CHANGED
# Runs uhmreload.sh when the snapshot no longer matches
# Returns 0 if ACLs changed (reload attempted), 1 if unchanged (silent -- no
# log noise on the common no-change path). Callers use the return code to
# decide whether the per-cycle summary line is worth logging.
check_and_reload_if_changed() {
    local cur_hotspot cur_block cur_queue cur_grace exit_code now_epoch since_last acl_changed=0
    cur_hotspot=$(md5sum "$UHM_MACAUTH" 2>/dev/null | awk '{print $1}')
    cur_block=$(md5sum "$ACL_BLOCK_FILE" 2>/dev/null | awk '{print $1}')
    cur_queue=$(md5sum "$UHM_QUEUE" 2>/dev/null | awk '{print $1}')
    cur_grace=$(md5sum "$UHM_GRACE" 2>/dev/null | awk '{print $1}')

    [[ "$cur_hotspot" != "$acl_snapshot_hotspot" || "$cur_block" != "$acl_snapshot_block" || \
       "$cur_queue" != "$acl_snapshot_queue" || "$cur_grace" != "$acl_snapshot_grace" ]] \
        && acl_changed=1

    # mac-*.txt change detected last cycle by check_mac_lists_changed (an
    # independent watcher, see above) folds into this same single reload
    # decision -- never a separate uhmreload.sh invocation of its own.
    if (( ${acl_reload_pending:-0} )); then
        acl_changed=1
    fi
    local reload_busy_retry=0
    if (( reload_busy_pending == 1 )); then
        acl_changed=1
        reload_busy_retry=1
    fi
    local mac_reload_triggered=0
    if (( mac_reload_pending == 1 )); then
        acl_changed=1
        mac_reload_triggered=1
    fi

    now_epoch=$(date +%s)
    since_last=$(( now_epoch - last_reload_epoch ))

    if (( acl_changed == 0 && since_last < RELOAD_SAFETY_INTERVAL_SECONDS )); then
        return 1
    fi

    if (( acl_changed == 1 )); then
        [[ "$cur_hotspot" != "$acl_snapshot_hotspot" ]] && log "INFO: uhm-auth.txt changed"
        [[ "$cur_block" != "$acl_snapshot_block" ]] && log "INFO: blockdhcp.txt changed"
        [[ "$cur_queue" != "$acl_snapshot_queue" ]] && log "INFO: lease removal queue changed"
        [[ "$cur_grace" != "$acl_snapshot_grace" ]] && log "INFO: uhm-grace.txt changed"
        (( mac_reload_triggered )) && log "INFO: mac-*.txt changed, reloading now"
        (( reload_busy_retry )) && log "INFO: retrying busy reload"
    else
        log "INFO: no reload in ${RELOAD_SAFETY_INTERVAL_SECONDS}s, forcing safety-net reload"
    fi

    acl_snapshot_hotspot="$cur_hotspot"
    acl_snapshot_block="$cur_block"
    mac_reload_pending=0
    reload_busy_pending=0
    acl_reload_pending=0

    reload_ok=0
    if ensure_executable "${UHM_RELOAD:-}" "UHM_RELOAD" 750; then
        log "INFO: invoking $UHM_RELOAD"
        # Release the mechanism lock before delegating: uhmleases.sh acquires
        # it itself, with its own descriptor, and cannot do so while this
        # daemon still holds it. Reacquired below for the rest of the cycle.
        flock -u 201 2>/dev/null || log "INFO: failed to release cycle lock -skip"
        if "$UHM_RELOAD" >/dev/null 2>>"$log_file"; then
            reload_ok=1
            acl_snapshot_block=$(md5sum "$ACL_BLOCK_FILE" 2>/dev/null | awk '{print $1}')
            last_reload_epoch=$now_epoch
            # Same content after the reload: the change is uhmleases.sh normalizing
            local cur_hash cur_norm
            read -r cur_hash cur_norm < <(mac_lists_hashes)
            [[ "$cur_norm" == "$mac_lists_norm_prev" ]] && mac_lists_hash_prev="$cur_hash"
        else
            exit_code=$?
            if (( exit_code == 75 )); then
                reload_busy_pending=1
                log "INFO: uhmreload busy, retrying next cycle -skip"
                flock -n 201 || log "INFO: cycle lock not reacquired after reload -skip"
                return 0
            fi
            # Update the epoch on failure too, not just success: a persistent
            # failure (broken uhmleases.sh/uhmiptables.sh, timeout) would otherwise
            # keep since_last stuck below RELOAD_SAFETY_INTERVAL_SECONDS forever
            # relative to the last real success (or never even set for a
            # brand-new install), causing a retry -- and its WARNING alert and
            # trace file -- every single cycle instead of backing off to the
            # safety-net cadence. ACL-change-triggered reloads are unaffected:
            # they fire on the next real diff, not on this timer.
            last_reload_epoch=$now_epoch
            log "WARNING: uhmreload failed (code $exit_code), back off -alert"
        fi
        flock -n 201 || log "INFO: cycle lock not reacquired after reload -skip"
    else
        log "ERROR: UHM_RELOAD file missing or invalid -abort"
        exit 1
    fi
    return 0
}

# STEP 10: KICK NEW CLIENTS
# Forces a reconnect so the client picks up its new address
# A MAC that just got a new fixed hotspot IP (as opposed to a voucher renewal,
# which keeps the existing IP) may still be holding its old pool-range lease
# on the client side until its own DHCP renewal timer fires. Forcing a
# disassociation here -- only after the reload above has applied the new
# fixed-address mapping -- makes the client reconnect immediately with a clean
# DHCP DISCOVER, so it gets the correct IP from the start instead of racing
# its stale lease against the OS's own connectivity check.
# Log lines below do not carry this function's name -- they use short,
# generic phrasing instead.
kick_newly_authorized() {
    local sta_data="$1"
    local mac_addr kick_url http_code on_sta exit_code
    exit_code=$(echo "$sta_data" | jq -r '.meta.rc // empty' 2>/dev/null || true)
    for mac_addr in "${kick_pending_macs[@]}"; do
        grep -qi "^a;${mac_addr};" "$UHM_MACAUTH" || continue
        if is_managed_mac "$mac_addr"; then
            log "WARNING: No kick: $mac_addr in mac-*.txt -alert"
            continue
        fi
        if [[ "$exit_code" == "ok" ]]; then
            on_sta=$(echo "$sta_data" | jq -r --arg mac "$mac_addr" '
                .data[] | select((.mac | ascii_downcase) == $mac) | "yes"
            ' 2>/dev/null | head -1 || true)
            if [[ "$on_sta" != "yes" ]]; then
                log "INFO: $mac_addr not connected, no kick -skip"
                continue
            fi
        else
            log "INFO: kicking $mac_addr, stat/sta unavailable"
        fi

        kick_url=$(api_path "cmd/stamgr")
        http_code=$(api_post "$kick_url" "{\"cmd\":\"kick-sta\",\"mac\":\"${mac_addr}\"}")
        if [[ "$http_code" == "200" ]]; then
            log "INFO: kicked $mac_addr, forcing reassociation"
        else
            log "INFO: failed to kick $mac_addr (HTTP $http_code) -skip"
        fi
    done
}

# HOTSPOT CYCLE
# Runs the ten steps above in order, under the cycle lock
run_cycle() {
    rm -f "$cycle_mark_file" 2>/dev/null || true

    if ! flock -n 201; then
        log "INFO: cycle lock held unexpectedly -skip"
        return
    fi

    if [[ "$UNIFI_HOTSPOT_ENABLED" == false ]]; then
        snapshot_acls
        check_mac_lists_changed
        process_new_leases
        check_and_reload_if_changed || true
        flock -u 201
        return
    fi

    if ! recover_uhm_expiry "$UHM_MACAUTH" "$UHM_QUEUE"; then
        log "WARNING: $(uhm_expiry_recovery_message "$UHM_MACAUTH") -alert"
        flock -u 201
        return 1
    fi

    sessions_authorized=0
    revoked_total=0
    newly_authorized_macs=()

    check_malformed_lines

    load_all_vouchers
    snapshot_acls

    # Independent of the ACL steps below -- see check_mac_lists_changed.
    check_mac_lists_changed

    dedup_mac_lists
    sort_acl_files
    if ! clean_expired_macs && ! recover_uhm_expiry "$UHM_MACAUTH" "$UHM_QUEUE"; then
        log "WARNING: $(uhm_expiry_recovery_message "$UHM_MACAUTH") -alert"
        acl_reload_pending=1
        flock -u 201
        return 1
    fi
    process_new_leases

    process_sessions

    # Fetched after process_sessions, not before: a voucher redeemed this
    # cycle is authorized via stat/guest inside process_sessions. A stat/sta
    # snapshot taken earlier would still show that MAC as unauthorized,
    # causing revoke_unauthorized (right below) to undo the authorization
    # in the same cycle it was granted.
    local sta_endpoint sta_data sta_rc
    sta_endpoint=$(api_path "stat/sta")
    sta_data=$(api_get "$sta_endpoint")
    sta_rc=$(echo "$sta_data" | jq -r '.meta.rc // empty' 2>/dev/null || true)
    [[ "$sta_rc" == "ok" ]] && sta_ok=1 || sta_ok=0

    # Backend readiness marker: the login endpoint can respond while the data
    # endpoints are still initializing (typical right after a reboot). Log a
    # single line the first time all three data endpoints answer OK together,
    # and re-arm it if any drops later, so the log always shows exactly when
    # the UniFi backend became fully usable -- not just when login succeeded.
    if (( vouchers_ok && guest_ok && sta_ok )); then
        if (( backend_ready == 0 )); then
            backend_ready=1
            log "INFO: UniFi backend ready (voucher/guest/sta OK)"
        fi
    else
        backend_ready=0
    fi

    revoke_unauthorized "$sta_data"

    # Independent of the ACL steps above -- see authorize_managed_macs() for
    # why this is needed at all (UniFi's own per-client "authorized" state on
    # a Guest-type WLAN, not just DHCP/firewall bypass).
    authorize_managed_macs "$sta_data"

    # Summary line is only useful when something actually changed this cycle --
    # logging it unconditionally at POLL_INTERVAL cadence (default 20s) drowns
    # the log in identical lines during idle periods.
    local kick_mac
    for kick_mac in "${newly_authorized_macs[@]+"${newly_authorized_macs[@]}"}"; do
        [[ " ${kick_pending_macs[*]} " == *" $kick_mac "* ]] || kick_pending_macs+=("$kick_mac")
    done
    if check_and_reload_if_changed; then
        local authorized_total grace_total
        authorized_total=$(grep -c "^a;" "$UHM_MACAUTH" 2>/dev/null || true)
        authorized_total=$(( ${authorized_total:-0} + 0 ))
        grace_total=$(grep -c "^a;" "$UHM_GRACE" 2>/dev/null || true)
        grace_total=$(( ${grace_total:-0} + 0 ))
        log "INFO: vouchers=$voucher_count|auth=$authorized_total|grace=$grace_total|newauth=$sessions_authorized|revoked=$revoked_total"

        if [[ "$reload_ok" == "1" && ${#kick_pending_macs[@]} -gt 0 ]]; then
            kick_newly_authorized "$sta_data"
            kick_pending_macs=()
        fi
    fi

    local check_file
    for check_file in "${temp_files[@]+"${temp_files[@]}"}"; do
        rm -f "$check_file" 2>/dev/null || true
    done
    temp_files=()

    flock -u 201 2>/dev/null || log "INFO: failed to release cycle lock -skip"
}

# check interfaces
list_ifaces() {
    ip -br link show 2>/dev/null | awk '$1 != "lo" {sub(/@.*/, "", $1); printf "%s %s\n", $1, ($2 == "UP") ? "UP" : "DOWN"}'
}

check_interfaces() {
    local list="${1:-}" max_attempts="${2:-24}" attempt=1
    local iface state ready states

    [ -n "$list" ] || list="$(list_ifaces | awk '{print $1}' | paste -sd,)"

    while (( attempt <= max_attempts )); do
        ready=0
        states=()
        for iface in ${list//,/ }; do
            if [ "$(ip -br link show "$iface" 2>/dev/null | awk '{print $2}')" = "UP" ]; then
                state="UP"
                ready=1
            else
                state="DOWN"
            fi
            states+=("$iface=$state")
        done
        if [ "$attempt" -eq 1 ] || [ "$ready" -eq 1 ]; then
            for state in "${states[@]}"; do
                log "INFO: interface: $state"
            done
        fi
        if [ "$ready" -eq 1 ]; then
            return 0
        fi
        log "INFO: waiting for interfaces ($attempt/$max_attempts)"
        attempt=$((attempt + 1))
        sleep 5
    done

    return 1
}

list_ipv4_ifaces() {
    local iface state
    while read -r iface state; do
        [ "$state" = UP ] || continue
        if ip -4 -o addr show dev "$iface" scope global 2>/dev/null \
            | awk '$4 != "" {found=1} END {exit !found}'; then
            printf '%s\n' "$iface"
        fi
    done < <(list_ifaces)
}

# ------------------------------------------------------------------------------
# MAIN
# ------------------------------------------------------------------------------

# Loads DHCP and the firewall once when the daemon starts
boot_reload() {
    # iptables/ipset state does not survive a reboot, but the ACL files
    # themselves may be unchanged from before it -- check_and_reload_if_changed()
    # (used inside run_cycle) would then never trigger a reload, leaving the
    # firewall empty until the next ACL change or the safety-net interval.
    # Force one reload here, on every daemon start, regardless of ACL state.
    if ensure_executable "${UHM_RELOAD:-}" "UHM_RELOAD" 750; then
        log "INFO: startup, invoking uhmreload"
        local startup_reload_rc=0
        "$UHM_RELOAD" >/dev/null 2>>"$log_file" || startup_reload_rc=$?
        if (( startup_reload_rc == 0 )); then
            last_reload_epoch=$(date +%s)
            sha256sum < "$UHM_MACAUTH" > "$boot_mark"
        elif (( startup_reload_rc == 75 )); then
            reload_busy_pending=1
            log "INFO: uhmreload busy, retrying next cycle -skip"
        else
            log "WARNING: Boot reload failed (exit $startup_reload_rc), check uhm.log -alert"
            last_reload_epoch=$(date +%s)
        fi
    else
        log "ERROR: UHM_RELOAD file missing or invalid -abort"
        exit 1
    fi
}

# Logs in once and then repeats the cycle every POLL_INTERVAL
main() {
    acl_prepare "$ACL_PATH" 700 600
    acl_prepare "$(dirname "$ACL_BLOCK_FILE")" 700 600 "$ACL_BLOCK_FILE"
    acl_prepare "$(dirname "$UHM_MACAUTH")" 700 600 \
        "$UHM_MACAUTH" "$UHM_GRACE" "$UHM_QUEUE"
    verify_installation

    log "INFO: uhmd start..."

    if ! check_interfaces; then
        log "WARNING: no operational interface -alert"
    else
        local ipv4_attempt=1
        # The firewall load below needs both interfaces UP with IPv4
        until [ "$(list_ipv4_ifaces | grep -cxF -e "$WAN_IFACE" -e "$INTERFACESv4")" -eq 2 ]; do
            if (( ipv4_attempt > 24 )); then
                log "WARNING: WAN or LAN not UP with IPv4 -alert"
                break
            fi
            if (( ipv4_attempt == 1 )); then
                log "INFO: waiting for WAN and LAN with IPv4..."
            fi
            ipv4_attempt=$((ipv4_attempt + 1))
            sleep 5
        done
    fi

    # UniFi-OS can take a while to come back up after a reboot -- this host and
    # the controller often boot together. Retry quietly (INFO, no alert) for
    # up to STARTUP_GRACE_SECONDS before treating it as a real failure; a
    # controller that's simply still booting should never page anyone.
    if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
        local login_start login_elapsed
        login_start=$(date +%s)
        until unifi_login "quiet"; do
            login_elapsed=$(( $(date +%s) - login_start ))
            if (( login_elapsed >= STARTUP_GRACE_SECONDS )); then
                # Without UniFi, expiries and the firewall still apply
                if flock -n 201; then
                    recover_uhm_expiry "$UHM_MACAUTH" "$UHM_QUEUE" && clean_expired_macs
                    flock -u 201
                fi
                if [[ "$(sha256sum < "$UHM_MACAUTH")" != "$(cat "$boot_mark" 2>/dev/null)" ]]; then
                    boot_reload
                fi
                log "ERROR: no UniFi login in ${STARTUP_GRACE_SECONDS}s -abort"
                exit 1
            fi
            sleep 10
        done

        # stat/voucher can still fail right after login even though the login
        # endpoint itself just answered -- UniFi-OS brings its subsystems up
        # gradually after a reboot. Without this, a guest authorized by the
        # very first run_cycle() would get its hostname written without the
        # voucher-code suffix (process_sessions() falls back to plain "guestN"
        # when voucher_cache is empty), and that hostname is never
        # recomputed later. Same grace pattern as unifi_login above, but a
        # persistent failure only logs a warning and continues instead of
        # exiting -- the daemon can still authorize/revoke without vouchers.
        local voucher_start voucher_elapsed
        voucher_start=$(date +%s)
        load_all_vouchers
        while (( vouchers_ok == 0 )); do
            voucher_elapsed=$(( $(date +%s) - voucher_start ))
            if (( voucher_elapsed >= STARTUP_GRACE_SECONDS )); then
                log "WARNING: no vouchers at startup, names without code -alert"
                break
            fi
            sleep 10
            load_all_vouchers
        done
    fi

    boot_reload

    while true; do
        cycle_active=1
        run_cycle
        if [[ -e "$cycle_mark_file" ]]; then
            log_raw "INFO: uhmd cycle end"
        fi
        cycle_active=0
        sleep "$POLL_INTERVAL"
    done
}

main "$@"
