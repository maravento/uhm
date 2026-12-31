#!/bin/bash
# maravento.com
#
################################################################################
#
# uhmleases -- DHCP Leases & ACL Manager for pydhcpd (UniFi Hotspot edition)
# FILE: core/uhmleases.sh
#
# USAGE:
# COMMAND                 ACTION
# sudo bash uhmleases.sh  Run (no arguments)
#
# LOG: /var/log/uhm.log
#
################################################################################

set -euo pipefail

# root check
if [ "$(id -u)" != "0" ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') ERROR: This script must be run as root -abort" >&2
    exit 1
fi

# ------------------------------------------------------------------------------
# REQUIREMENTS
# ------------------------------------------------------------------------------

# logging
log_file="/var/log/uhm.log"
log() {
    local log_date="$(date '+%Y-%m-%d %H:%M:%S')"
    local log_msg="$log_date $1"
    if (( $# == 2 )); then
        log_msg+=$'\n'"$log_date $2"
    fi
    echo "$log_msg" >> "$log_file" 2>/dev/null || true
    if [[ "$1" == ERROR:* ]]; then
        echo "$log_msg" >&2
    else
        echo "$log_msg"
    fi
}

# log file perms (as installed by uhmsetup.sh)
[ -e "$log_file" ] || touch "$log_file" 2>/dev/null || true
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
script_lock_rc=0
flock -n -E 75 200 || script_lock_rc=$?
if (( script_lock_rc == 75 )); then
    log "INFO: another uhmleases execution is in progress -skip"
    exit 75
elif (( script_lock_rc != 0 )); then
    log "ERROR: cannot acquire uhmleases lock -abort"
    exit 1
fi
unset script_lock_rc

# dependencies
if ! command -v awk >/dev/null 2>&1; then
    log "ERROR: awk is not installed -abort"
    exit 1
fi
for dep_pkg in python3 coreutils util-linux curl grep sed systemd unbound libc-bin; do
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
UH_FQDN='^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,63}$'
UH_DNS='^(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])(,(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9]))*$'
UH_UINT='^(0|[1-9][0-9]*)$'
UH_SINT='^(0|-?[1-9][0-9]*)$'
UH_MAX=9223372036854775807
UH_MIN=-9223372036854775808
UH_BOOL='^(true|false)$'
UH_MAC_RE='([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}'
UH_MAC="^${UH_MAC_RE}$"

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

# CYCLE_LOCK is the mechanism lock, distinct from script_lock above (which
# only prevents a second copy of this same script). It is acquired here
# unconditionally, whoever invoked this script -- the daemon cycle, its
# startup reload, uhmreload.sh, or a manual run -- because the protection
# belongs to the script that writes, not to whoever calls it. uhmreload.sh
# is a convenience wrapper around uhmleases.sh and uhmiptables.sh and may be
# replaced by two direct invocations at any time, so it must not be the one
# holding the guard.
#
# The descriptor is always opened here rather than reusing an inherited one:
# a lock taken on a descriptor the caller also holds open would not be
# released when this script exits, leaving the caller holding it silently.
# The daemon releases this lock before delegating, so opening it here never
# competes with a caller that still holds it.
#
# Held for the rest of the script execution, covering the whole
# stop->modify->start pydhcpd window, and released automatically on exit.
# serviceswatch.sh checks script_lock above before restarting pydhcpd.
cycle_lock="/var/lock/uhmd-cycle.lock"
exec 201>"$cycle_lock"
cycle_lock_rc=0
flock -w 10 -E 75 201 || cycle_lock_rc=$?
if (( cycle_lock_rc == 75 )); then
    log "INFO: uhmd-cycle.lock busy -skip"
    exit 75
elif (( cycle_lock_rc != 0 )); then
    log "ERROR: cannot acquire cycle lock -abort"
    exit 1
fi
unset cycle_lock_rc

# Set by is_pydhcp() if pydhcpd fails to start (even after the backup-config
# restore attempt) -- checked at the very end of the script so the script
# own exit code reflects the real outcome instead of always returning 0.
# Without this, uhmreload.sh/uhmd.sh treat a completed-but-DHCP-down reload
# as a success and never alert.
pydhcpd_start_failed=0

temp_files=()
cleanup_temp() {
    local check_file
    for check_file in "${temp_files[@]+"${temp_files[@]}"}"; do
        rm -f "$check_file" 2>/dev/null
    done
    # Lockfile is NOT removed: deleting it creates a TOCTOU race
    # where two processes could flock different inodes of the same path.
}
trap cleanup_temp EXIT

# IPv4 <-> integer. Callers validate with UH_IPV4 before calling, which
# rejects leading zeros. Ranges are compared as integers, so nothing below
# assumes a particular netmask or a three-octet prefix.
ip_to_int() {
    local octet_1 octet_2 octet_3 octet_4
    IFS='.' read -r octet_1 octet_2 octet_3 octet_4 <<< "$1"
    echo $(( (octet_1 << 24) + (octet_2 << 16) + (octet_3 << 8) + octet_4 ))
}

verify_dhcp_service() {
    if ! systemctl is-active --quiet pydhcpd; then
        log "ERROR: pydhcpd is not running -abort"
        exit 1
    fi
}

# Verifies the pydhcpd system user/group exist before any chown relies on
# them. Without this, a missing "pydhcpd" account (e.g. package removed or
# reinstalled without recreating its system user) would make chown fail
# with a raw, uncaught error instead of the usual clean
# "log + exit 1" pattern.
verify_dhcp_user() {
    if ! getent passwd pydhcpd &>/dev/null; then
        log "ERROR: system user 'pydhcpd' missing -abort"
        exit 1
    fi
    if ! getent group pydhcpd &>/dev/null; then
        log "ERROR: system group 'pydhcpd' missing -abort"
        exit 1
    fi
}

# Sets owner and mode on the opened file, never through a symlink: the
# pydhcpd group can write /etc/pydhcp, so a path can be swapped for a link.
# With "report", a change to an existing file is logged as a repair.
# Usage: fix_dhcp_file <file> <owner> <group> <mode> [report]
fix_dhcp_file() {
    local fix_result
    if ! fix_result=$(python3 -I - "$1" "$2" "$3" "$4" <<'PY'
import grp, os, pwd, stat, sys
path, owner, group, mode = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4], 8)
try:
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
except OSError:
    sys.exit(1)
try:
    st = os.fstat(fd)
    if not stat.S_ISREG(st.st_mode) or st.st_nlink != 1:
        sys.exit(1)
    uid, gid = pwd.getpwnam(owner).pw_uid, grp.getgrnam(group).gr_gid
    changed = (st.st_uid, st.st_gid, stat.S_IMODE(st.st_mode)) != (uid, gid, mode)
    os.fchown(fd, uid, gid)
    os.fchmod(fd, mode)
finally:
    os.close(fd)
if changed:
    print("changed")
PY
    ); then
        log "ERROR: cannot set owner and mode of $(basename "$1") -abort"
        exit 1
    fi
    if [[ "${5:-}" == report && "$fix_result" == changed ]]; then
        log "INFO: $(basename "$1") perms fixed -fixed"
    fi
}

verify_dhcp_files() {
    local leases_report=report
    if [ ! -d /etc/pydhcp ]; then
        log "ERROR: /etc/pydhcp does not exist -abort"
        exit 1
    fi
    if [ ! -f "$PYDHCPD_LEASES" ]; then
        leases_report=""
        if ! (set -C; umask 077; : > "$PYDHCPD_LEASES") 2>/dev/null; then
            log "ERROR: cannot create $(basename "$PYDHCPD_LEASES") -abort"
            exit 1
        fi
    fi
    fix_dhcp_file "$PYDHCPD_LEASES" "$DAEMON_USER" "$DAEMON_GROUP" 640 "$leases_report"
}

verify_dhcp_config() {
    if [ ! -f "$DHCPDv4_CONF" ]; then
        log "ERROR: pydhcpd.conf not found -abort"
        exit 1
    fi
    fix_dhcp_file "$DHCPDv4_CONF" root "$DAEMON_GROUP" 640 report
}

verify_directories() {
    if [ ! -d "$UHM_PATH" ]; then
        log "ERROR: directory $UHM_PATH does not exist -abort"
        exit 1
    fi
    local acl_hotspot_dir
    acl_hotspot_dir="$(dirname "$UHM_MACAUTH")"
    if [ ! -d "$acl_hotspot_dir" ]; then
        log "ERROR: directory $acl_hotspot_dir does not exist -abort"
        exit 1
    fi
}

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

initialize_empty_files() {
    shopt -s nullglob
    local mac_lists=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    acl_prepare "$ACL_PATH" 700 600 "$ACL_MAC_LIMITED" "$ACL_MAC_UNLIMITED" \
        "${mac_lists[@]+"${mac_lists[@]}"}"
    acl_prepare "$ACL_DHCP_PATH" 700 600 "$ACL_BLOCK_FILE"
    acl_prepare "$(dirname "$UHM_MACAUTH")" 700 600 \
        "$UHM_MACAUTH" "$UHM_GRACE" "$UHM_QUEUE"
}

# Guard: initialize_empty_files() above always creates mac-limited.txt and
# mac-unlimited.txt if missing, so this should never trigger -- kept as a
# defensive assertion in case ACL_PATH is repointed to a location that
# assumption does not hold for. Must run after initialize_empty_files().
verify_mac_files() {
    local mac_files
    shopt -s nullglob
    mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    if (( ${#mac_files[@]} == 0 )); then
        log "ERROR: no mac-*.txt in ACL_PATH -abort"
        exit 1
    fi
}

# Normalize each ACL file before parsing. Malformed entries in mac-*.txt
# or uhm-auth.txt abort the reload. In blockdhcp.txt, uhm-grace.txt and
# uhm-queue.txt, log and remove malformed entries, then continue.
#
# Only the two fixed-address lists -- mac-*.txt and uhm-auth.txt -- accept a
# leading "#" to deactivate an entry. They are the
# only lists that ever produce a `host { fixed-address ... }` block in
# pydhcpd.conf, so "commented out" has a real meaning there (drop the fixed
# address, fall back to blockdhcp treatment). Every other list already means
# something final or purely temporary, where a "#" has no meaning and is
# therefore treated as a malformed line like any other:
# - blockdhcp.txt: already a terminal deny state -- nothing to deactivate.
# - uhm-grace.txt: purely temporary, self-expiring -- nothing to deactivate.
# - the lease removal queue: working list, single MAC per line, no
#   "a;"/"#a;" syntax at all.
#
# mac-*.txt / blockdhcp.txt: 4 fields, no epoch.
# uhm-auth.txt / uhm-grace.txt: 5 fields, epoch is the expiry/first-seen timestamp.
# lease removal queue: one bare MAC per line, no delimiters.
normalize_acl_file() {
    local acl_file="$1" line_pattern="${2:-}" validate_ip="${3:-1}" on_bad="${4:-abort}"
    local line_number=0 acl_line malformed_ip line_error tmp_file dropped_count=0

    [ -f "$acl_file" ] || return 0

    # Remove blank (now-empty) lines.
    if grep -q '^$' "$acl_file"; then
        sed -i '/^$/d' "$acl_file"
        log "INFO: $(basename "$acl_file") blank lines removed -fixed"
    fi

    if [[ -n "$line_pattern" ]]; then
        tmp_file=$(mktemp "${acl_file}.XXXXXX") || { log "ERROR: cannot create temp file; check space -abort"; exit 1; }
        temp_files+=("$tmp_file")
        while IFS= read -r acl_line || [ -n "$acl_line" ]; do
            line_number=$((line_number + 1))
            line_error=""
            if ! [[ "$acl_line" =~ $line_pattern ]]; then
                line_error="malformed line $line_number"
            elif [[ "$validate_ip" == "1" ]]; then
                malformed_ip="$(printf '%s' "$acl_line" | cut -d';' -f3)"
                if [[ -n "$malformed_ip" ]] && ! [[ "$malformed_ip" =~ $UH_IPV4 ]]; then
                    line_error="invalid IP on line $line_number"
                fi
            fi
            if [[ -z "$line_error" ]]; then
                printf '%s\n' "$acl_line" >> "$tmp_file"
                continue
            fi
            if [[ "$on_bad" == "abort" ]]; then
                log "ERROR: $line_error in $(basename "$acl_file") -abort"
                exit 1
            fi
            log "INFO: $(basename "$acl_file"): $line_error; removed -fixed"
            dropped_count=$((dropped_count + 1))
        done < "$acl_file"
        if (( dropped_count > 0 )); then
            if ! mv -fT -- "$tmp_file" "$acl_file"; then
                log "ERROR: cannot replace $(basename "$acl_file") -abort"
                exit 1
            fi
            chmod 600 "$acl_file"
            chown root:root "$acl_file"
        else
            rm -f "$tmp_file"
        fi
    fi

    # Ensure a trailing newline. tail -c1 grabs the last byte;
    # command substitution strips a trailing \n from its output, so
    # a non-empty result here means the last byte was NOT a newline.
    if [ -s "$acl_file" ] && [ -n "$(tail -c1 "$acl_file" 2>/dev/null)" ]; then
        log "INFO: adding trailing newline to $(basename "$acl_file") -fixed"
        printf '\n' >> "$acl_file"
    fi
}

# LIST ORDER
# Sorts a list by its key and drops lines repeated exactly
# Usage: order_acl_list <file> [sort options]
order_acl_list() {
    local acl_file="$1" tmp_file before_count after_count
    shift
    [ -s "$acl_file" ] || return 0
    tmp_file=$(mktemp "${acl_file}.XXXXXX") || { log "ERROR: cannot create temp file; check space -abort"; exit 1; }
    temp_files+=("$tmp_file")
    if ! sort "$@" -- "$acl_file" | uniq > "$tmp_file"; then
        log "ERROR: cannot sort $(basename "$acl_file") -abort"
        exit 1
    fi
    if [[ "$(md5sum < "$tmp_file")" == "$(md5sum < "$acl_file")" ]]; then
        rm -f -- "$tmp_file"
        return 0
    fi
    before_count=$(wc -l < "$acl_file")
    after_count=$(wc -l < "$tmp_file")
    if ! mv -fT -- "$tmp_file" "$acl_file"; then
        log "ERROR: cannot replace $(basename "$acl_file") -abort"
        exit 1
    fi
    chmod 600 "$acl_file"
    chown root:root "$acl_file"
    if (( before_count > after_count )); then
        log "INFO: $(basename "$acl_file"): $((before_count - after_count)) duplicate(s) removed -fixed"
    fi
}

# Log lines below do not carry the function name -- they use short,
# generic phrasing instead.
normalize_acl_lists() {
    local mac_files=() check_file
    local mac_re="$UH_MAC_RE"
    local ip_re='[0-9.]+'
    local host_re='[A-Za-z0-9._-]{1,63}'
    # Fixed-address lists: "#" is a valid way to deactivate an entry.
    local commentable_no_epoch_pattern="^#?a;${mac_re};${ip_re};${host_re};\$"
    local commentable_epoch_pattern="^#?a;${mac_re};${ip_re};${host_re};[0-9]+;\$"
    # Everything else: no "#" variant -- a leading "#" is malformed there.
    local strict_no_epoch_pattern="^a;${mac_re};${ip_re};${host_re};\$"
    local strict_epoch_pattern="^a;${mac_re};${ip_re};${host_re};[0-9]+;\$"
    local bare_mac_pattern="^${mac_re}\$"

    shopt -s nullglob
    mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    for check_file in "${mac_files[@]}"; do
        normalize_acl_file "$check_file" "$commentable_no_epoch_pattern"
        order_acl_list "$check_file" -t';' -k3,3V
    done
    normalize_acl_file "$ACL_BLOCK_FILE" "$strict_no_epoch_pattern" 1 drop
    order_acl_list "$ACL_BLOCK_FILE" -V

    if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
        normalize_acl_file "$UHM_MACAUTH" "$commentable_epoch_pattern"
        order_acl_list "$UHM_MACAUTH" -t';' -k3,3V
        normalize_acl_file "$UHM_GRACE" "$strict_epoch_pattern" 1 drop
        order_acl_list "$UHM_GRACE" -V
        [ -f "$UHM_QUEUE" ] && normalize_acl_file "$UHM_QUEUE" "$bare_mac_pattern" 0 drop
        order_acl_list "$UHM_QUEUE"
    fi
}

# DUPLICATE GUARD
# Aborts if the same MAC is listed in more than one ACL file
# check_duplicate() is the single guard against duplicate ACL entries. Called
# twice: right after normalize_acl_lists (precondition -- catches a
# manually-edited/corrupt file before anything touches it) and again at the
# very end of the script (postcondition -- catches a bug in the processing
# done in between). Priority order: mac-*.txt (admin-owned, fatal on
# conflict) > uhm-auth.txt > uhm-grace.txt > blockdhcp.txt (owned by pydhcp,
# least relevant -- loses against any other list). No other function in this
# script does duplicate detection/removal -- everything related lives here.

# Silent self-defense: removes any active line from $1 whose MAC (field 2)
# either repeats within $1 itself or is already claimed by a higher-priority
# source among $3.. -- one pass, both checks share the same "seen" set.
dedup_mac_vs() {
    local acl_file="$1" acl_label="$2"; shift 2
    [ -f "$acl_file" ] || return 0
    local other_macs=""
    if (( $# > 0 )); then
        other_macs=$( { grep -hE '^#?a;' "$@" 2>/dev/null || true; } | awk -F';' '{print tolower($2)}' | sort -u )
    fi
    local tmp_file dropped_count mac_addr
    tmp_file=$(mktemp "${acl_file}.XXXXXX") || { log "ERROR: cannot create temp file; check space -abort"; exit 1; }
    temp_files+=("${tmp_file}")
    dropped_count=$(mktemp) || { log "ERROR: cannot create temp file; check /tmp -abort"; exit 1; }
    temp_files+=("${dropped_count}")
    awk -F';' -v others="$other_macs" -v outfile="$tmp_file" -v dropfile="$dropped_count" '
        BEGIN {
            n = split(others, arr, "\n")
            for (i = 1; i <= n; i++) if (arr[i] != "") seen[arr[i]] = 1
        }
        {
            if ($0 ~ /^a;/) {
                mac = tolower($2)
                if (mac in seen) { print mac >> dropfile; next }
                seen[mac] = 1
            }
            print >> outfile
        }
    ' "$acl_file"
    if [[ -s "$dropped_count" ]]; then
        if mv -fT -- "$tmp_file" "$acl_file"; then
            chmod 600 "$acl_file"
            while IFS= read -r mac_addr; do
                log "INFO: dup MAC $mac_addr in $acl_label -fixed"
            done < "$dropped_count"
        else
            while IFS= read -r mac_addr; do
                log "WARNING: duplicate MAC $mac_addr not removed -alert"
            done < "$dropped_count"
        fi
    fi
    rm -f "$tmp_file" "$dropped_count"
}

# uhm-auth.txt is the one list checked on 3 fields (MAC/IP/hostname) against
# itself, plus a MAC-only check against mac-*.txt (which always wins).
dedup_uhm_auth() {
    [ -f "$UHM_MACAUTH" ] || return 0
    shopt -s nullglob
    local acl_mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    local mac_wins=""
    if (( ${#acl_mac_files[@]} > 0 )); then
        mac_wins=$( { grep -hE '^#?a;' "${acl_mac_files[@]}" 2>/dev/null || true; } | awk -F';' '{print tolower($2)}' | sort -u )
    fi
    local tmp_file dropped_count mac_addr
    tmp_file=$(mktemp "${UHM_MACAUTH}.XXXXXX") || { log "ERROR: cannot create temp file; check space -abort"; exit 1; }
    temp_files+=("${tmp_file}")
    dropped_count=$(mktemp) || { log "ERROR: cannot create temp file; check /tmp -abort"; exit 1; }
    temp_files+=("${dropped_count}")
    awk -F';' -v macwins_list="$mac_wins" -v outfile="$tmp_file" -v dropfile="$dropped_count" '
        BEGIN {
            n = split(macwins_list, arr, "\n")
            for (i = 1; i <= n; i++) if (arr[i] != "") macwins[arr[i]] = 1
        }
        {
            if ($0 ~ /^a;/) {
                mac = tolower($2)
                if (mac in macwins) { print mac >> dropfile; next }
                key = mac ";" $3 ";" tolower($4)
                if (key in seen) { print mac >> dropfile; next }
                seen[key] = 1
            }
            print >> outfile
        }
    ' "$UHM_MACAUTH"
    if [[ -s "$dropped_count" ]]; then
        if mv -fT -- "$tmp_file" "$UHM_MACAUTH"; then
            chmod 600 "$UHM_MACAUTH"
            while IFS= read -r mac_addr; do
                log "INFO: removed MAC $mac_addr from uhm-auth.txt -fixed"
            done < "$dropped_count"
        else
            while IFS= read -r mac_addr; do
                log "WARNING: duplicate MAC $mac_addr not removed -alert"
            done < "$dropped_count"
        fi
    fi
    rm -f "$tmp_file" "$dropped_count"
}

check_duplicate() {
    # mac-*.txt vs itself: fatal, admin must fix by hand
    shopt -s nullglob
    local acl_mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    if (( ${#acl_mac_files[@]} > 0 )); then
        local field_count field_name dup_macs dup_mac duplicate_message has_error=0
        for field_count in 2 3 4; do
            case $field_count in 2) field_name="MAC" ;; 3) field_name="IP" ;; 4) field_name="hostname" ;; esac
            if [[ "$field_count" == 2 || "$field_count" == 4 ]]; then
                dup_macs=$(cut -d';' -f"$field_count" "${acl_mac_files[@]}" 2>/dev/null | tr '[:upper:]' '[:lower:]' | sort | uniq -d)
            else
                dup_macs=$(cut -d';' -f${field_count} "${acl_mac_files[@]}" 2>/dev/null | sort | uniq -d)
            fi
            if [[ -n "$dup_macs" ]]; then
                while IFS= read -r dup_mac; do
                    [[ -z "$dup_mac" ]] && continue
                    duplicate_message="WARNING: duplicate $field_name $dup_mac -alert"
                    if (( ${#duplicate_message} + 20 > 80 )); then
                        log "WARNING: [1/2] $dup_mac" "WARNING: [2/2] duplicate $field_name -alert"
                    else
                        log "$duplicate_message"
                    fi
                    has_error=1
                done <<< "$dup_macs"
            fi
        done
        if (( has_error )); then
            log "ERROR: mac-*.txt duplicate entry -abort"
            exit 1
        fi
    fi

    # uhm-auth.txt vs itself (MAC/IP/hostname) and vs mac-*.txt (MAC)
    local voucher_acl=()
    if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
        dedup_uhm_auth
        voucher_acl=("$UHM_MACAUTH")
    fi

    # reservations vs each other (MAC/IP): fatal, admin fixes by hand
    # Only active "a;" rows become host{} blocks, so commented rows are out
    local resv_lines resv_field resv_name dup_values dup_value resv_error=0
    local reservation_value reservation_message
    resv_lines=$(grep -hE '^a;' "${voucher_acl[@]}" "${acl_mac_files[@]}" /dev/null 2>/dev/null || true)
    for resv_field in 2 3; do
        case $resv_field in 2) resv_name="MAC" ;; 3) resv_name="IP" ;; esac
        dup_values=$(printf '%s\n' "$resv_lines" | cut -d';' -f${resv_field} \
            | tr '[:upper:]' '[:lower:]' | sort | uniq -d)
        [[ -z "$dup_values" ]] && continue
        while IFS= read -r dup_value; do
            [[ -z "$dup_value" ]] && continue
            printf -v reservation_value '%q' "$dup_value"
            reservation_message="WARNING: duplicate reservation $resv_name $reservation_value -alert"
            if (( ${#reservation_message} + 20 > 80 )); then
                log "WARNING: [1/2] $reservation_value" "WARNING: [2/2] duplicate reservation $resv_name -alert"
            else
                log "$reservation_message"
            fi
            resv_error=1
        done <<< "$dup_values"
    done
    if (( resv_error )); then
        log "ERROR: uhm-auth.txt reservation conflict -abort"
        exit 1
    fi

    # uhm-grace.txt vs itself, mac-*.txt, uhm-auth.txt (MAC only)
    if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
        dedup_mac_vs "$UHM_GRACE" "uhm-grace.txt" "${acl_mac_files[@]}" "$UHM_MACAUTH"
        voucher_acl+=("$UHM_GRACE")
    fi

    dedup_mac_vs "$ACL_BLOCK_FILE" "blockdhcp.txt" "${acl_mac_files[@]}" "${voucher_acl[@]}"
}

# IP RANGE GUARD
# Aborts if the configured ranges overlap or fall outside the subnet
# Administrator-assigned mac-*.txt addresses must stay outside both pools.
# uhm.env defines UHM_INI_RANGE/UHM_END_RANGE for uhm-auth.txt.
# pydhcp.env defines SERV_INI_RANGE_BLOCK/SERV_END_RANGE_BLOCK for
# blockdhcp.txt and uhm-grace.txt. Reject overlaps even for unused IPs.
# Keep this check separate from duplicate detection.
check_mac_ip_ranges() {
    shopt -s nullglob
    local mac_files=("$ACL_PATH"/mac-*.txt)
    shopt -u nullglob
    [[ ${#mac_files[@]} -eq 0 ]] && return
    local hotspot_start_int hotspot_end_int pool_start_int pool_end_int client_ip_int server_ip_int netmask_int network_int broadcast_int has_error=0
    if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
        hotspot_start_int=$(ip_to_int "$UHM_INI_RANGE")
        hotspot_end_int=$(ip_to_int "$UHM_END_RANGE")
    fi
    pool_start_int=$(ip_to_int "$SERV_INI_RANGE_BLOCK"); pool_end_int=$(ip_to_int "$SERV_END_RANGE_BLOCK")
    server_ip_int=$(ip_to_int "$SERVER_IP"); netmask_int=$(ip_to_int "$SERV_MASK")
    network_int=$(( $(ip_to_int "$SERV_SUBNET") & netmask_int ))
    broadcast_int=$(( network_int | (0xFFFFFFFF ^ netmask_int) ))
    local mac_addr client_ip acl_status
    while IFS=';' read -r acl_status mac_addr client_ip _; do
        [[ "$acl_status" != "a" || -z "$client_ip" ]] && continue
        [[ "$client_ip" =~ $UH_IPV4 ]] || continue
        client_ip_int=$(ip_to_int "$client_ip")
        if (( (client_ip_int & netmask_int) != network_int )); then
            log "WARNING: $mac_addr: IP outside subnet -alert"
            has_error=1
        elif (( client_ip_int == network_int || client_ip_int == broadcast_int )); then
            log "WARNING: $mac_addr: IP is net/broadcast -alert"
            has_error=1
        elif (( client_ip_int == server_ip_int )); then
            log "WARNING: $mac_addr: IP same as SERVER_IP -alert"
            has_error=1
        elif [[ "$UNIFI_HOTSPOT_ENABLED" == true ]] && (( client_ip_int >= hotspot_start_int && client_ip_int <= hotspot_end_int )); then
            log "WARNING: $mac_addr: IP inside hotspot range -alert"
            has_error=1
        elif (( client_ip_int >= pool_start_int && client_ip_int <= pool_end_int )); then
            log "WARNING: $mac_addr: IP inside blockdhcp pool -alert"
            has_error=1
        fi
    done < <(cat "${mac_files[@]}" 2>/dev/null)
    if (( has_error )); then
        log "ERROR: mac-*.txt IP conflict -abort"
        exit 1
    fi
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
# Reads keys as data instead of sourcing the file, so a tampered or
# maliciously replaced env file cannot execute code.
if ! source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../tools/uhmenv.sh" 2>/dev/null; then
    log "ERROR: cannot load uhmenv.sh -abort"
    exit 1
fi
env_keys='UNIFI_HOTSPOT_ENABLED SERVER_IP SERV_SUBNET SERV_BROADCAST SERV_MASK SERV_INI_RANGE_BLOCK SERV_END_RANGE_BLOCK SERV_DNS SERV_DOMAIN ACL_PATH ACL_DHCP_PATH UHM_PATH ACL_MAC_LIMITED ACL_MAC_UNLIMITED UHM_MACAUTH ACL_BLOCK_FILE UHM_GRACE BLOCKDHCP_GRACE_SECONDS CLEANUP_INTERVAL AUTHORIZED_LEASE_TIME QUARANTINE_DURATION WPAD_ENABLED WPAD_PORT PING_CHECK_ENABLED PING_TIMEOUT_SECONDS UHM_INI_RANGE UHM_END_RANGE PYDHCPD_LEASES UHM_QUEUE DHCPDv4_CONF DAEMON_USER DAEMON_GROUP'
# pydhcp.env first: it owns the network, ACL and lease values, and is the
# single source of truth for them. uhm.env is read after, so the uhm keys
# win if a name ever collides.

# LOAD
# Reads pydhcp.env first and uhm.env after, so each key keeps its owner.
# A missing key is handled by the check below.
load_uhm_env "$pydhcp_env" "$env_keys" line || true
load_uhm_env "$uhm_env" "$env_keys" line || true

# KEY CHECK
# Collect every failure first, then decide -- a single abort reports them all
key_errors=()
for env_key in ACL_PATH ACL_DHCP_PATH ACL_MAC_LIMITED \
               ACL_MAC_UNLIMITED ACL_BLOCK_FILE PYDHCPD_LEASES DHCPDv4_CONF \
               DAEMON_USER DAEMON_GROUP; do
    if ! grep -q "^${env_key}=" "$pydhcp_env"; then
        key_errors+=("$env_key missing line")
    elif [[ -z "${!env_key:-}" ]]; then
        key_errors+=("$env_key not set")
    fi
done
for env_key in WPAD_ENABLED PING_CHECK_ENABLED; do
    if ! grep -q "^${env_key}=" "$pydhcp_env"; then
        key_errors+=("$env_key missing line")
    elif [[ -z "${!env_key:-}" ]]; then
        key_errors+=("$env_key not set")
    elif ! [[ "${!env_key}" =~ $UH_BOOL ]]; then
        key_errors+=("$env_key invalid boolean")
    fi
done
for env_key in CLEANUP_INTERVAL AUTHORIZED_LEASE_TIME QUARANTINE_DURATION \
               PING_TIMEOUT_SECONDS; do
    if ! grep -q "^${env_key}=" "$pydhcp_env"; then
        key_errors+=("$env_key missing line")
    elif [[ -z "${!env_key:-}" ]]; then
        key_errors+=("$env_key not set")
    elif ! [[ "${!env_key}" =~ $UH_UINT ]] || [[ "${!env_key}" == 0 ]]; then
        key_errors+=("$env_key invalid seconds")
    fi
done
if ! grep -q "^WPAD_PORT=" "$pydhcp_env"; then
    key_errors+=("WPAD_PORT missing line")
elif [[ -z "${WPAD_PORT:-}" ]]; then
    key_errors+=("WPAD_PORT not set")
elif ! [[ "$WPAD_PORT" =~ $UH_UINT ]] \
     || [ "${#WPAD_PORT}" -gt 5 ] \
     || [ "$WPAD_PORT" -lt 1 ] || [ "$WPAD_PORT" -gt 65535 ]; then
    key_errors+=("WPAD_PORT invalid port")
fi
for env_key in SERVER_IP SERV_SUBNET SERV_BROADCAST SERV_INI_RANGE_BLOCK \
               SERV_END_RANGE_BLOCK; do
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
if ! grep -q "^SERV_DOMAIN=" "$pydhcp_env"; then
    key_errors+=("SERV_DOMAIN missing line")
elif [[ -z "${SERV_DOMAIN:-}" ]]; then
    key_errors+=("SERV_DOMAIN not set")
elif [[ ! "$SERV_DOMAIN" =~ $UH_FQDN ]] || (( ${#SERV_DOMAIN} > 253 )); then
    key_errors+=("SERV_DOMAIN invalid domain")
fi
if ! grep -q "^SERV_DNS=" "$pydhcp_env"; then
    key_errors+=("SERV_DNS missing line")
elif [[ -z "${SERV_DNS:-}" ]]; then
    key_errors+=("SERV_DNS not set")
elif ! [[ "$SERV_DNS" =~ $UH_DNS ]]; then
    key_errors+=("SERV_DNS invalid IPv4 list")
fi
if (( ${#key_errors[@]} > 0 )); then
    for key_error in "${key_errors[@]}"; do
        log "WARNING: $key_error -alert"
    done
    log "ERROR: ${#key_errors[@]} key(s) invalid in $(basename "$pydhcp_env") -abort"
    exit 1
fi

key_errors=()
for env_key in UHM_PATH UHM_MACAUTH UHM_GRACE UHM_QUEUE; do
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
    if ! grep -q "^BLOCKDHCP_GRACE_SECONDS=" "$uhm_env"; then
        key_errors+=("BLOCKDHCP_GRACE_SECONDS missing line")
    elif [[ -z "${BLOCKDHCP_GRACE_SECONDS:-}" ]]; then
        key_errors+=("BLOCKDHCP_GRACE_SECONDS not set")
    elif ! [[ "$BLOCKDHCP_GRACE_SECONDS" =~ $UH_UINT ]]; then
        key_errors+=("BLOCKDHCP_GRACE_SECONDS invalid seconds")
    elif ! uh_fits "$BLOCKDHCP_GRACE_SECONDS"; then
        key_errors+=("BLOCKDHCP_GRACE_SECONDS exceeds the Bash integer range")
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
if (( ${#key_errors[@]} > 0 )); then
    for key_error in "${key_errors[@]}"; do
        log "WARNING: $key_error -alert"
    done
    log "ERROR: ${#key_errors[@]} key(s) invalid in $(basename "$uhm_env") -abort"
    exit 1
fi
unset key_errors key_error env_key

# FALLBACK
# Keep defensive defaults after key validation
if [[ -z "${DAEMON_USER:-}" ]]; then
    log "WARNING: DAEMON_USER defaults to pydhcpd -fallback"
    DAEMON_USER="${DAEMON_USER:-pydhcpd}"
fi
if [[ -z "${DAEMON_GROUP:-}" ]]; then
    log "WARNING: DAEMON_GROUP defaults to pydhcpd -fallback"
    DAEMON_GROUP="${DAEMON_GROUP:-pydhcpd}"
fi

# KEY GUARD
# Reject incompatible network ranges before rebuilding DHCP state
if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]] && (( $(ip_to_int "$UHM_INI_RANGE") > $(ip_to_int "$UHM_END_RANGE") )); then
    log "ERROR: UHM_INI_RANGE is above UHM_END_RANGE -abort"
    exit 1
fi

# Guard: none of the three IP ranges/points this script writes into
# pydhcpd.conf may overlap one another -- SERVER_IP, the block-pool range
# (SERV_INI_RANGE_BLOCK-SERV_END_RANGE_BLOCK) and the hotspot voucher range
# (UHM_INI_RANGE-UHM_END_RANGE). pydhcpd.py only
# rejects the block-pool/SERVER_IP overlap, and only after this script has
# already stopped the daemon and rewritten pydhcpd.conf. Catching every
# combination here, before any destructive action, avoids leaving the daemon
# down over a config mistake that could have been caught up front.
server_ip_int=$(ip_to_int "$SERVER_IP")
pool_start_int=$(ip_to_int "$SERV_INI_RANGE_BLOCK")
pool_end_int=$(ip_to_int "$SERV_END_RANGE_BLOCK")
range_conflict=""
if (( pool_start_int <= server_ip_int && server_ip_int <= pool_end_int )); then
    range_conflict="SERVER_IP overlaps DHCP block range"
elif [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
    hotspot_start_int=$(ip_to_int "$UHM_INI_RANGE")
    hotspot_end_int=$(ip_to_int "$UHM_END_RANGE")
    netmask_int=$(ip_to_int "$SERV_MASK")
    network_int=$(( $(ip_to_int "$SERV_SUBNET") & netmask_int ))
    broadcast_int=$(( network_int | (0xFFFFFFFF ^ netmask_int) ))
    if ! (( network_int < hotspot_start_int && hotspot_start_int <= hotspot_end_int \
            && hotspot_end_int < broadcast_int )); then
        range_conflict="hotspot range not usable in pydhcp.env subnet"
    elif (( hotspot_start_int <= server_ip_int && server_ip_int <= hotspot_end_int )); then
        range_conflict="SERVER_IP overlaps hotspot range"
    elif (( pool_start_int <= hotspot_end_int && hotspot_start_int <= pool_end_int )); then
        range_conflict="DHCP block range overlaps hotspot range"
    fi
fi
if [[ -n "$range_conflict" ]]; then
    log "ERROR: $range_conflict -abort"
    exit 1
fi
unset range_conflict server_ip_int pool_start_int pool_end_int hotspot_start_int \
      hotspot_end_int netmask_int network_int broadcast_int

# ------------------------------------------------------------------------------
# DHCPD CONFIG
# ------------------------------------------------------------------------------

wpad_url="http://$SERVER_IP:$WPAD_PORT/wpad.pac"
wpad_ready=0
if [ "$WPAD_ENABLED" = true ]; then
    if wpad_http_code=$(curl -fsS --noproxy '*' --max-time 5 -o /dev/null --write-out '%{http_code}' "$wpad_url") \
       && [ "$wpad_http_code" = 200 ]; then
        wpad_ready=1
    else
        log "WARNING: WPAD_ENABLED=true but not served -alert"
    fi
fi

if (( wpad_ready )); then
    wpad_header="option wpad code 252 = text;"
    wpad_subnet="option wpad \"$wpad_url\";"
else
    wpad_header="#option wpad code 252 = text;"
    wpad_subnet="#option wpad \"$wpad_url\";"
fi

if [ "$PING_CHECK_ENABLED" = true ]; then
    ping_check_line="ping-check true;"
    ping_timeout_line="ping-timeout ${PING_TIMEOUT_SECONDS};"
else
    ping_check_line="ping-check false;"
    ping_timeout_line=""
fi

# ------------------------------------------------------------------------------
# MAIN
# ------------------------------------------------------------------------------

log "INFO: uhmleases start..."

if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]] && ! recover_uhm_expiry "$UHM_MACAUTH" "$UHM_QUEUE"; then
    log "ERROR: $(uhm_expiry_recovery_message "$UHM_MACAUTH") -abort"
    exit 1
fi

verify_dhcp_service
verify_dhcp_user
verify_dhcp_files
verify_dhcp_config
verify_directories
initialize_empty_files
verify_mac_files

normalize_acl_lists
check_duplicate
check_mac_ip_ranges

# Log lines below do not carry the function name -- they use short,
# generic phrasing instead.
expire_grace_entries() {
    [ ! -f "$UHM_GRACE" ] && return
    local file_temp now_epoch lease_age acl_status mac_addr client_ip client_name entry_epoch
    file_temp=$(mktemp "${UHM_GRACE}.XXXXXX") || { log "ERROR: cannot create temp file; check space -abort"; exit 1; }
    temp_files+=("${file_temp}")
    now_epoch=$(date +%s)
    # Malformed lines (bad status/MAC/epoch) are discarded here, not kept --
    # same posture clean_expired_macs() in uhmd.sh takes with an unreadable
    # END_TIME_EPOCH in uhm-auth.txt: a line whose timer cannot be read has
    # no expiry, so it is dropped rather than kept forever.
    # uhm-grace.txt is temporary and self-healing: its writers
    # (process_new_leases() in uhmd.sh and read_leases() here) always
    # write a fresh, valid epoch, so a MAC dropped here just gets re-added
    # correctly on its next DHCP lease renewal -- keeping the malformed line
    # would instead block that self-repair, since the MAC-match check in
    # those writers would see it as "already tracked" and never re-add a
    # valid entry for it.
    while IFS= read -r env_line; do
        IFS=';' read -r acl_status mac_addr client_ip client_name entry_epoch _ <<< "$env_line"
        if [[ "$acl_status" != "a" || -z "$mac_addr" || -z "$entry_epoch" ]] || ! [[ "$entry_epoch" =~ $UH_UINT ]] || ! uh_fits "$entry_epoch"; then
            continue
        fi
        lease_age=$(( now_epoch - entry_epoch ))
        if (( lease_age >= BLOCKDHCP_GRACE_SECONDS )); then
            log "INFO: $mac_addr expired (age=${lease_age}s) -> blockdhcp"
            if ! grep -qi "^a;${mac_addr};" "$ACL_BLOCK_FILE" 2>/dev/null; then
                echo "a;${mac_addr};${client_ip};${client_name};" >> "$ACL_BLOCK_FILE"
            fi
            # Queue lease removal so pydhcpd stops serving this MAC from the pool.
            if ! grep -qxF "$mac_addr" "$UHM_QUEUE" 2>/dev/null; then
                echo "$mac_addr" >> "$UHM_QUEUE"
                log "INFO: queued removal for $mac_addr"
            fi
        else
            echo "a;${mac_addr};${client_ip};${client_name};${entry_epoch};" >> "$file_temp"
        fi
    done < "$UHM_GRACE"

    if ! mv -fT -- "$file_temp" "$UHM_GRACE"; then
        log "ERROR: cannot replace $(basename "$UHM_GRACE") -abort"
        exit 1
    fi
    chmod 600 "$UHM_GRACE"
    chown root:root "$UHM_GRACE"
}

is_pydhcp() {
    leases_file="$PYDHCPD_LEASES"
    dhcp_conf="$DHCPDv4_CONF"
    dhcp_conf_temp=$(mktemp "/etc/pydhcp/.pydhcpd.conf.XXXXXX") || { log "ERROR: cannot create config temp; check /etc/pydhcp -abort"; exit 1; }
    temp_files+=("$dhcp_conf_temp")

    # Log lines below do not carry the function name -- they use short,
    # generic phrasing instead.
    read_leases() {
        # grep returns exit 1 on no-match, which is legitimate here and must
        # not abort the script. Disable pipefail for the duration of this
        # function and restore it on return -- restore only if it was
        # actually on before (a plain "set -o pipefail" would wrongly
        # re-enable it for a caller that had it off).
        local pipefail_was_on=0
        [[ "$(set +o | grep -c 'set -o pipefail')" == "1" ]] && pipefail_was_on=1
        set +o pipefail

        local temp_leases
        temp_leases=$(mktemp "${leases_file}.XXXXXX") || { log "ERROR: cannot create temp file; check space -abort"; exit 1; }
        temp_files+=("$temp_leases")
        local current_lease=""
        local lease_content=""
        local total_seen=0
        local dropped_blocked=0

        while IFS= read -r acl_line; do
            if echo "$acl_line" | grep -qE '^lease [0-9.]+ \{$'; then
                current_lease="$acl_line"
                lease_content="$acl_line"$'\n'
                continue
            fi

            if [ -n "$current_lease" ]; then
                lease_content+="$acl_line"$'\n'
            fi

            if echo "$acl_line" | grep -q '^}$'; then
                if [ -n "$current_lease" ]; then
                    mac_address=$(echo "$lease_content" | grep -oE "$UH_MAC_RE" | head -1 | tr '[:upper:]' '[:lower:]')
                    ip_address=$(echo "$lease_content" | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -1)
                    host_candidate=$(echo "$lease_content" | grep -oE 'client-hostname "[^"]+"' | cut -d'"' -f2 | tr " " "_")
                    host_candidate=$(echo "$host_candidate" | tr -cd 'A-Za-z0-9._-' | cut -c1-63)
                    client_name="${host_candidate:-no_name_$(head -c100 /dev/urandom | sha1sum | head -c10)}"

                    if [[ -n "$ip_address" ]] && ! [[ "$ip_address" =~ $UH_IPV4 ]]; then
                        log "INFO: invalid lease IP $ip_address -skip"
                        ip_address=""
                    fi

                    if [[ -n "$mac_address" && -n "$ip_address" ]]; then
                        (( total_seen++ )) || true

                        # Authoritative: managed MAC (mac-*) or voucher-authenticated (uhm-auth).
                        mac_authoritative=""
                        grep -qi "^a;${mac_address};" "$ACL_PATH"/mac-*.txt 2>/dev/null \
                            && mac_authoritative="yes" || true
                        if [[ "$UNIFI_HOTSPOT_ENABLED" == true && -z "$mac_authoritative" ]]; then
                            grep -qi "^a;${mac_address};" "$UHM_MACAUTH" 2>/dev/null \
                                && mac_authoritative="yes" || true
                        fi

                        mac_deactivated=""
                        grep -qi "^#a;${mac_address};" "$ACL_PATH"/mac-*.txt 2>/dev/null \
                            && mac_deactivated="yes" || true
                        if [[ "$UNIFI_HOTSPOT_ENABLED" == true && -z "$mac_deactivated" ]]; then
                            grep -qi "^#a;${mac_address};" "$UHM_MACAUTH" 2>/dev/null \
                                && mac_deactivated="yes" || true
                        fi

                        if [[ -n "$mac_authoritative" ]]; then
                            echo "$lease_content" >> "$temp_leases"
                        elif [[ -n "$mac_deactivated" ]]; then
                            (( dropped_blocked++ )) || true
                        elif grep -qi "^a;${mac_address};" "$ACL_BLOCK_FILE" 2>/dev/null; then
                            (( dropped_blocked++ )) || true
                        elif [[ "$UNIFI_HOTSPOT_ENABLED" == false ]]; then
                            if ! printf 'a;%s;%s;%s;\n' "$mac_address" "$ip_address" "$client_name" >> "$ACL_BLOCK_FILE"; then
                                log "ERROR: cannot add $mac_address to blockdhcp.txt -abort"
                                exit 1
                            fi
                            (( dropped_blocked++ )) || true
                        elif grep -qi "^a;${mac_address};" "$UHM_GRACE" 2>/dev/null; then
                            echo "$lease_content" >> "$temp_leases"
                        else
                            log "INFO: add $mac_address $ip_address to uhm-grace"
                            echo "a;${mac_address};${ip_address};${client_name};$(date +%s);" >> "$UHM_GRACE"
                            echo "$lease_content" >> "$temp_leases"
                        fi
                    fi
                    current_lease=""
                    lease_content=""
                fi
            fi
        done < "$leases_file"

        if [[ -s "$temp_leases" ]]; then
            if ! mv -fT -- "$temp_leases" "$leases_file"; then
                log "ERROR: cannot replace $(basename "$leases_file") -abort"
                exit 1
            fi
        else
            local original_count=0
            original_count=$(grep -c '^lease ' "$leases_file" 2>/dev/null) || original_count=0
            if (( total_seen > 0 )) && (( total_seen == dropped_blocked )); then
                # Every lease block was successfully parsed and every single one
                # belongs to a MAC that is now in blockdhcp.txt -- a legitimately
                # empty result, not a parsing failure. Safe to clear.
                log "INFO: all $total_seen lease(s) blocked, clearing pydhcpd.leases"
                if ! mv -fT -- "$temp_leases" "$leases_file"; then
                    log "ERROR: cannot replace $(basename "$leases_file") -abort"
                    exit 1
                fi
            elif (( original_count > 0 )); then
                # Empty result NOT fully explained by blocked MACs (parsing
                # failure, unexpected code path, etc.) -- preserve the original
                # to avoid losing lease data on a transient/unknown failure.
                log "WARNING: pydhcpd.leases unreadable, file untouched -alert"
                rm -f "$temp_leases"
            elif ! mv -fT -- "$temp_leases" "$leases_file"; then
                log "ERROR: cannot replace $(basename "$leases_file") -abort"
                exit 1
            fi
        fi
        fix_dhcp_file "$leases_file" "$DAEMON_USER" "$DAEMON_GROUP" 640

        # Restore pipefail to whatever it was before entering this function.
        # Explicit "if" + "return 0" so the function success does not
        # depend on the pipefail_was_on value being truthy.
        if (( pipefail_was_on )); then
            set -o pipefail
        fi
        return 0
    }

    # Log lines below do not carry the function name -- they use short,
    # generic phrasing instead.
    update_dhcp_conf() {
        local invalid_hostname
        echo "# pydhcpd Configuration
authoritative;
cleanup-interval $CLEANUP_INTERVAL;
abandon-lease-time $QUARANTINE_DURATION;
$wpad_header
server-identifier $SERVER_IP;
deny duplicates;
deny declines;
$ping_check_line
$ping_timeout_line
" >"$dhcp_conf_temp"

        shopt -s nullglob
        acl_files=("$ACL_PATH"/mac-*.txt)
        shopt -u nullglob
        if [ ${#acl_files[@]} -gt 0 ]; then
            acl_sources=$(cat "${acl_files[@]}")
        else
            acl_sources=""
        fi

        hotspot_normalized=""
        if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
            hotspot_normalized=$(awk -F';' 'NF>=5 && $2!="" && $3!=""{print $1";"$2";"$3";"$4";"}' \
                "$UHM_MACAUTH" 2>/dev/null || true)
        fi
        all_sources=$(printf '%s\n' "$acl_sources" "$hotspot_normalized" | sort -u)

        while IFS= read -r acl_line; do
            acl_status=$(echo "$acl_line" | cut -d ';' -f 1)
            mac_source=$(echo "$acl_line" | cut -d ';' -f 2)
            ip_source=$(echo "$acl_line" | cut -d ';' -f 3)
            user_source=$(echo "$acl_line" | cut -d ';' -f 4)
            if [[ $acl_status == "a" ]]; then
                # Validate every field before writing it into the config so an
                # ACL entry cannot inject arbitrary dhcpd directives.
                if ! [[ $mac_source =~ $UH_MAC ]]; then
                    log "INFO: invalid MAC $mac_source -skip"
                    continue
                fi
                if ! [[ "$ip_source" =~ $UH_IPV4 ]]; then
                    log "INFO: invalid IP $ip_source -skip"
                    continue
                fi
                if ! [[ $user_source =~ ^[A-Za-z0-9._-]{1,63}$ ]]; then
                    printf -v invalid_hostname '%q' "$user_source"
                    if (( ${#invalid_hostname} > 31 )); then
                        log "INFO: [1/2] $invalid_hostname" "INFO: [2/2] invalid hostname -skip"
                    else
                        log "INFO: invalid hostname $invalid_hostname -skip"
                    fi
                    continue
                fi
                echo "
host $user_source {
    hardware ethernet $mac_source;
    fixed-address $ip_source;
}" >>"$dhcp_conf_temp"
            fi
        done <<< "$all_sources"

        # uhm-grace clients retain
        # their pydhcpd pool lease and need no fixed-address entry here.

        echo '
class "blockdhcp" {
    match pick-first-value (option dhcp-client-identifier, hardware);
}' >>"$dhcp_conf_temp"

        # Deactivated fixed-address entries -- commented "#a;mac;..." lines in
        # mac-*.txt or uhm-auth.txt, the only two lists that ever produce a
        # fixed-address host{} block above -- join blockdhcp.txt entries in
        # the same "blockdhcp" class: pydhcpd denies them a lease outright,
        # exactly like a blocked MAC.
        # MACs active in a higher-priority list never join blockdhcp, even if
        # dedup_mac_vs() could not rewrite blockdhcp.txt
        local keep_macs
        local active_files=("${acl_files[@]}")
        if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
            active_files+=("$UHM_MACAUTH" "$UHM_GRACE")
        fi
        keep_macs=$( { grep -hE '^a;' /dev/null "${active_files[@]}" || [ "$?" -eq 1 ]; } |
            cut -d ';' -f 2 | tr '[:upper:]' '[:lower:]' | sort -u) || {
            log "ERROR: cannot read active MAC lists -abort"
            exit 1
        }
        {
            cut -d ';' -f 2 "$ACL_BLOCK_FILE" 2>/dev/null
            grep -h '^#a;' "$ACL_PATH"/mac-*.txt 2>/dev/null | cut -d ';' -f 2 || true
            if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
                grep -h '^#a;' "$UHM_MACAUTH" 2>/dev/null | cut -d ';' -f 2 || true
            fi
        } | grep -E "$UH_MAC" | tr '[:upper:]' '[:lower:]' | sort -u | grep -vxF -f <(printf '%s\n' "$keep_macs") \
          | while IFS= read -r mac_list; do
                printf 'subclass "blockdhcp" 1:%s;\n' "$mac_list" >>"$dhcp_conf_temp"
            done || true

        echo "" >>"$dhcp_conf_temp"

        echo "subnet $SERV_SUBNET netmask $SERV_MASK {
    $wpad_subnet
    option routers $SERVER_IP;
    option broadcast-address $SERV_BROADCAST;
    option domain-name-servers $SERV_DNS;
    option domain-name \"$SERV_DOMAIN\";
    min-lease-time $AUTHORIZED_LEASE_TIME;
    default-lease-time $AUTHORIZED_LEASE_TIME;
    max-lease-time $AUTHORIZED_LEASE_TIME;
    # Pool for unknown clients only — a blocked MAC gets no IP at all, and
    # authorized hosts use the fixed-address reservations above
    pool {
        min-lease-time $CLEANUP_INTERVAL;
        default-lease-time $CLEANUP_INTERVAL;
        max-lease-time $CLEANUP_INTERVAL;
        deny members of \"blockdhcp\";
        range $SERV_INI_RANGE_BLOCK $SERV_END_RANGE_BLOCK;
    }
}" >>"$dhcp_conf_temp"

        # Keep a backup of the previous config in case the new one is faulty.
        # -P copies a symlink as a symlink, so a restore can never read its target.
        if [ -f "$dhcp_conf" ]; then
            local bak_temp
            bak_temp=$(mktemp "${dhcp_conf}.bak.XXXXXX") || { log "ERROR: cannot create config backup; check /etc/pydhcp -abort"; exit 1; }
            temp_files+=("$bak_temp")
            if ! cp -fP -- "$dhcp_conf" "$bak_temp" || ! mv -fT -- "$bak_temp" "${dhcp_conf}.bak"; then
                log "ERROR: cannot back up pydhcpd.conf -abort"
                exit 1
            fi
        fi
        if ! mv -fT -- "$dhcp_conf_temp" "$dhcp_conf"; then
            log "ERROR: cannot replace $(basename "$dhcp_conf") -abort"
            exit 1
        fi
        fix_dhcp_file "$dhcp_conf" root "$DAEMON_GROUP" 640
    }

    order_files_acl() {
        sort -V "$ACL_BLOCK_FILE" -o "$ACL_BLOCK_FILE"
        if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
            sort -t';' -k3,3V "$UHM_MACAUTH" -o "$UHM_MACAUTH"
            sort -V "$UHM_GRACE" -o "$UHM_GRACE"
        fi
        # mac-*.txt: sorted by IP (field 3), same key as UHM_MACAUTH above.
        # Purely cosmetic -- update_dhcp_conf() and the pydhcpd.py host{} parsing
        # are both order-independent.
        shopt -s nullglob
        local order_mac_files=("$ACL_PATH"/mac-*.txt)
        shopt -u nullglob
        local normalize_file
        for normalize_file in "${order_mac_files[@]}"; do
            sort -t';' -k3,3V "$normalize_file" -o "$normalize_file"
        done
    }

    if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
        expire_grace_entries
    fi

    trap 'rm -f "${temp_files[@]}" 2>/dev/null; systemctl reset-failed pydhcpd 2>/dev/null; systemctl is-active --quiet pydhcpd || systemctl start pydhcpd' EXIT
    systemctl stop pydhcpd || {
        local stop_rc=$?
        log "ERROR: pydhcpd stop failed, leases not rebuilt -abort"
        exit "$stop_rc"
    }
    if [[ "$UNIFI_HOTSPOT_ENABLED" == true ]]; then
        drain_lease_queue
    fi
    read_leases
    order_files_acl
    update_dhcp_conf
    systemctl reset-failed pydhcpd 2>/dev/null || true
    systemctl start pydhcpd || true
    sleep 1
    if ! systemctl is-active --quiet pydhcpd; then
        log "WARNING: pydhcpd failed to start after rebuild -fallback"
        if [ -f "${dhcp_conf}.bak" ]; then
            if ! mv -fT -- "${dhcp_conf}.bak" "$dhcp_conf"; then
                log "ERROR: cannot restore $(basename "$dhcp_conf") -abort"
                exit 1
            fi
            fix_dhcp_file "$dhcp_conf" root "$DAEMON_GROUP" 640
            log "INFO: restored backup config, retrying start"
            systemctl reset-failed pydhcpd 2>/dev/null || true
            systemctl start pydhcpd || true
            sleep 1
            if ! systemctl is-active --quiet pydhcpd; then
                log "WARNING: pydhcpd down even with backup config -alert"
                pydhcpd_start_failed=1
            else
                log "INFO: pydhcpd recovered with backup config -up"
            fi
        else
            log "WARNING: no backup config found -alert"
            pydhcpd_start_failed=1
        fi
    fi
    trap cleanup_temp EXIT
}

# Log lines below do not carry the function name -- they use short,
# generic phrasing instead.
drain_lease_queue() {
    [[ ! -s "$UHM_QUEUE" ]] && return
    local dhcpd_leases="$PYDHCPD_LEASES"
    [[ ! -f "$dhcpd_leases" ]] && { : > "$UHM_QUEUE"; return; }

    local tmp_file removed_count=0
    tmp_file=$(mktemp "${dhcpd_leases}.XXXXXX") || { log "ERROR: cannot create temp file; check space -abort"; exit 1; }
    temp_files+=("${tmp_file}")
    local queue_macs
    queue_macs=$(tr '[:upper:]' '[:lower:]' < "$UHM_QUEUE" | sort -u)

    local in_block=0 block_line=""
    while IFS= read -r acl_line; do
        if echo "$acl_line" | grep -qE '^lease [0-9.]+ \{$'; then
            in_block=1; block_line="$acl_line"$'\n'; continue
        fi
        if [[ $in_block -eq 1 ]]; then
            block_line+="$acl_line"$'\n'
            if echo "$acl_line" | grep -q '^}$'; then
                in_block=0
                local lease_mac
                lease_mac=$(echo "$block_line" | { grep -oiE "$UH_MAC_RE" || true; } | head -1 | tr '[:upper:]' '[:lower:]')
                if [[ -n "$lease_mac" ]] && grep -qxF "$lease_mac" <<< "$queue_macs"; then
                    log "INFO: removing $lease_mac from leases"
                    (( removed_count++ )) || true
                else
                    printf '%s' "$block_line" >> "$tmp_file"
                fi
                block_line=""
            fi
            continue
        fi
        echo "$acl_line" >> "$tmp_file"
    done < "$dhcpd_leases"

    local before_leases after_leases
    before_leases=$(grep -c '^lease ' "$dhcpd_leases" 2>/dev/null) || before_leases=0
    after_leases=$(grep -c '^lease ' "$tmp_file" 2>/dev/null) || after_leases=0
    if (( before_leases - after_leases != removed_count )); then
        log "INFO: pydhcpd.leases not updated: count differs -skip"
        rm -f "$tmp_file"
        return
    fi
    if ! mv -fT -- "$tmp_file" "$dhcpd_leases"; then
        log "ERROR: cannot replace $(basename "$dhcpd_leases") -abort"
        exit 1
    fi
    fix_dhcp_file "$dhcpd_leases" "$DAEMON_USER" "$DAEMON_GROUP" 640
    if ! : > "$UHM_QUEUE" 2>/dev/null; then
        log "WARNING: cannot empty uhm-queue.txt -alert"
    fi

    if (( removed_count > 0 )); then
        log "INFO: removed $removed_count lease(s)"
    fi
}

is_pydhcp

check_duplicate
check_mac_ip_ranges

# Fingerprint of the list applied here; uhmreload.sh publishes it once the
# firewall has loaded too
md5sum < "$UHM_MACAUTH" 2>/dev/null | awk '{print $1}' > /run/uhm_auth_applied.next || true

# Final summary
count_active() { local active_count=0; active_count=$(grep -c '^a;' "$1" 2>/dev/null) || active_count=0; echo "$active_count"; }
log "INFO: blockdhcp=$(count_active "$ACL_BLOCK_FILE")|limited=$(count_active "$ACL_MAC_LIMITED")|unlimited=$(count_active "$ACL_MAC_UNLIMITED")|hotspot=$(count_active "$UHM_MACAUTH")|grace=$(count_active "$UHM_GRACE")"

# ------------------------------------------------------------------------------
# END
# ------------------------------------------------------------------------------

if (( pydhcpd_start_failed )); then
    log "ERROR: pydhcpd is down -abort"
    exit 1
fi

python3 -I /etc/pydhcp/core/pydns.py --configure || {
    log "ERROR: cannot synchronize DNS configuration -abort"
    exit 1
}

log "INFO: uhmleases done"
