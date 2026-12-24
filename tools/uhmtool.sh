#!/bin/bash
# maravento.com
#
################################################################################
#
# uhmtool -- JSON backend for the uhm web interface
# FILE: tools/uhmtool.sh
#
# USAGE:
# COMMAND                                         ACTION
# sudo bash uhmtool.sh log --tail [pos] [lines]   Read log lines
# sudo bash uhmtool.sh log --grep <term>          Search the log
# sudo bash uhmtool.sh log --status               Show log status
# sudo bash uhmtool.sh acl --list                 List ACL files
# sudo bash uhmtool.sh acl --read <name>          Read an ACL
# sudo bash uhmtool.sh acl --write <name> [hash]  Write an ACL from stdin
# sudo bash uhmtool.sh fw --read                  Read firewall settings
# sudo bash uhmtool.sh fw --write <KEY> <on|off>  Set a firewall option
# sudo bash uhmtool.sh report --mac <mac>         Look up a MAC address
# sudo bash uhmtool.sh report --grace             Show grace periods
# sudo bash uhmtool.sh report --consistency       Check consistency
# sudo bash uhmtool.sh report --search <query>    Search records
# sudo bash uhmtool.sh unifi --status             Show UniFi status
# sudo bash uhmtool.sh unifi --authorized         List authorized clients
# sudo bash uhmtool.sh unifi --vouchers           List vouchers
# sudo bash uhmtool.sh unifi --guests             List guests
# sudo bash uhmtool.sh unifi --unauthorized       List unauthorized clients
# sudo bash uhmtool.sh -h                         Show usage
# sudo bash uhmtool.sh --help                     Show usage
#
################################################################################

set -uo pipefail

# root check
if [ "$(id -u)" != "0" ]; then
    echo '{"error":"This script must be run as root"}'
    exit 1
fi

# ------------------------------------------------------------------------------
# REQUIREMENTS
# ------------------------------------------------------------------------------

# awk is a command, not a package: check it before its first use
command -v awk >/dev/null 2>&1 || { printf '{"error":"awk not found"}\n'; exit 1; }

# dependencies
for dep_pkg in curl jq coreutils util-linux grep sed systemd gzip findutils; do
    if [[ "$(dpkg-query -W -f='${Status}' "$dep_pkg" 2>/dev/null)" != *"ok installed"* ]]; then
        printf '{"error":"missing dependency %s"}\n' "$dep_pkg"
        exit 1
    fi
done

temp_files=()
cleanup_temp() {
    local temp_file
    for temp_file in "${temp_files[@]+"${temp_files[@]}"}"; do
        rm -f "$temp_file" 2>/dev/null || true
    done
}
trap cleanup_temp EXIT

# ------------------------------------------------------------------------------
# VARIABLES
# ------------------------------------------------------------------------------

# validation - one variable per thing validated; use directly with =~
UH_IPV4='^(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])\.(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]|[0-9])$'
UH_UINT='^(0|[1-9][0-9]*)$'
UH_SINT='^(0|-?[1-9][0-9]*)$'
UH_MAX=9223372036854775807
UH_MIN=-9223372036854775808
UH_MAC_RE='([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}'
UH_MAC="^${UH_MAC_RE}$"

uhm_log_file="/var/log/uhm.log"
pydhcp_env="/etc/pydhcp/pydhcp.env"
uhm_env="/etc/uhm/uhm.env"
cycle_lock="/var/lock/uhmd-cycle.lock"
max_grep_lines=3000
max_upload_bytes=1048576
fw_lock="/var/lock/uhmfw.lock"

# ACL line formats, same definitions normalize_acl_lists() enforces in
# uhmleases.sh. A line the daemon would reject must never be written here.
acl_ip_re='[0-9.]+'
acl_host_re='[A-Za-z0-9._-]{1,63}'
commentable_no_epoch_pattern="^#?a;${UH_MAC_RE};${acl_ip_re};${acl_host_re};\$"
commentable_epoch_pattern="^#?a;${UH_MAC_RE};${acl_ip_re};${acl_host_re};[0-9]+;\$"
strict_no_epoch_pattern="^a;${UH_MAC_RE};${acl_ip_re};${acl_host_re};\$"
strict_epoch_pattern="^a;${UH_MAC_RE};${acl_ip_re};${acl_host_re};[0-9]+;\$"
bare_mac_pattern="^${UH_MAC_RE}\$"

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

json_error() {
    jq -cn --arg message "$1" '{error: $message}'
}

json_escape() {
    local escaped_text="$1"
    escaped_text="${escaped_text//\\/\\\\}"
    escaped_text="${escaped_text//\"/\\\"}"
    escaped_text="${escaped_text//$'\t'/\\t}"
    escaped_text="${escaped_text//$'\n'/\\n}"
    escaped_text="${escaped_text//$'\r'/\\r}"
    escaped_text="${escaped_text//$'\b'/\\b}"
    escaped_text="${escaped_text//$'\f'/\\f}"
    printf '%s' "$escaped_text"
}

# ------------------------------------------------------------------------------
# ENV
# ------------------------------------------------------------------------------

# LOAD_CONF
# Read known key=value pairs from a config file, without sourcing it
if ! source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/uhmenv.sh" 2>/dev/null; then
    json_error "cannot load uhmenv.sh"
    exit 1
fi
env_keys='UNIFI_HOTSPOT_ENABLED BLOCKDHCP_GRACE_SECONDS UHM_MACAUTH UHM_GRACE UHM_QUEUE UHM_ESSID ACL_BLOCK_FILE ACL_PATH PYDHCPD_LEASES UNIFI_CONTROLLER_URL UNIFI_USERNAME UNIFI_PASSWORD UNIFI_TYPE UNIFI_SITE UNIFI_CERT_PIN UHM_API_TIMEOUT_SECONDS'

# The log group only needs the log file, which has no
# credentials in it. Loading the configuration is deferred to the groups
# that read ACL files or call the controller, so this stays a function
# instead of a top-level ENV section.
#
# Errors leave as a single JSON object, not as log lines: the caller is
# web/api.php. The shape of KEY CHECK is kept -- every failure is collected
# first and reported once -- but the whole list goes out in one json_error.
load_env() {
    # PERMS
    # Owner and mode of every .env this script reads
    local env_specs env_spec env_path env_owner_want env_perms_want
    local env_owner env_perms key_errors env_key
    env_specs=("$pydhcp_env root:pydhcpd 640" "$uhm_env root:root 600")
    for env_spec in "${env_specs[@]}"; do
        read -r env_path env_owner_want env_perms_want <<< "$env_spec"
        if [ ! -f "$env_path" ]; then
            json_error "$(basename "$env_path") not found"
            exit 1
        fi
        env_owner=$(stat -c '%U:%G' "$env_path" 2>/dev/null)
        env_perms=$(stat -c '%a' "$env_path" 2>/dev/null)
        if [[ "$env_owner" != "$env_owner_want" ]] \
           || [[ "$env_perms" != "$env_perms_want" ]]; then
            if ! chown "$env_owner_want" "$env_path" 2>/dev/null \
               || ! chmod "$env_perms_want" "$env_path" 2>/dev/null; then
                json_error "cannot fix $(basename "$env_path") perms"
                exit 1
            fi
        fi
    done

    # LOAD
    # Reads both files; a malformed line returns a JSON error
    load_uhm_env "$pydhcp_env" "$env_keys" json
    load_uhm_env "$uhm_env" "$env_keys" json

    # KEY CHECK
    # Collect every failure first, then decide -- a single error reports them all
    key_errors=()
    for env_key in ACL_BLOCK_FILE ACL_PATH PYDHCPD_LEASES; do
        if ! grep -q "^${env_key}=" "$pydhcp_env"; then
            key_errors+=("$env_key missing line")
        elif [[ -z "${!env_key:-}" ]]; then
            key_errors+=("$env_key not set")
        fi
    done
    for env_key in UHM_MACAUTH UHM_GRACE UHM_QUEUE; do
        if ! grep -q "^${env_key}=" "$uhm_env"; then
            key_errors+=("$env_key missing line")
        elif [[ -z "${!env_key:-}" ]]; then
            key_errors+=("$env_key not set")
        fi
    done
    for env_key in UNIFI_CONTROLLER_URL UNIFI_USERNAME UNIFI_PASSWORD; do
        if ! grep -q "^${env_key}=" "$uhm_env"; then
            key_errors+=("$env_key missing line")
        elif [[ -z "${!env_key:-}" ]]; then
            key_errors+=("$env_key not set")
        fi
    done
    if ! grep -q "^UNIFI_TYPE=" "$uhm_env"; then
        key_errors+=("UNIFI_TYPE missing line")
    elif [[ -z "${UNIFI_TYPE:-}" ]]; then
        key_errors+=("UNIFI_TYPE not set")
    elif [[ "$UNIFI_TYPE" != "unifi-os" ]] && [[ "$UNIFI_TYPE" != "classic" ]]; then
        key_errors+=("UNIFI_TYPE invalid type, expected unifi-os or classic")
    fi
    # UNIFI_SITE is interpolated directly into API URLs -- reject anything
    # outside the character set UniFi itself uses for site names.
    if ! grep -q "^UNIFI_SITE=" "$uhm_env"; then
        key_errors+=("UNIFI_SITE missing line")
    elif [[ -z "${UNIFI_SITE:-}" ]]; then
        key_errors+=("UNIFI_SITE not set")
    elif [[ ! "$UNIFI_SITE" =~ ^[a-zA-Z0-9._-]+$ ]]; then
        key_errors+=("UNIFI_SITE invalid characters")
    fi
    if ! grep -q "^UHM_API_TIMEOUT_SECONDS=" "$uhm_env"; then
        key_errors+=("UHM_API_TIMEOUT_SECONDS missing line")
    elif [[ -z "${UHM_API_TIMEOUT_SECONDS:-}" ]]; then
        key_errors+=("UHM_API_TIMEOUT_SECONDS not set")
    elif ! [[ "$UHM_API_TIMEOUT_SECONDS" =~ $UH_UINT ]] || [[ "$UHM_API_TIMEOUT_SECONDS" == 0 ]]; then
        key_errors+=("UHM_API_TIMEOUT_SECONDS invalid seconds")
    fi
    if [[ "${UNIFI_HOTSPOT_ENABLED:-}" == true ]]; then
        if ! grep -q "^UHM_ESSID=" "$uhm_env"; then
            key_errors+=("UHM_ESSID missing line")
        elif [[ -z "${UHM_ESSID:-}" ]]; then
            key_errors+=("UHM_ESSID not set")
        fi
        if ! grep -q "^BLOCKDHCP_GRACE_SECONDS=" "$uhm_env"; then
            key_errors+=("BLOCKDHCP_GRACE_SECONDS missing line")
        elif [[ -z "${BLOCKDHCP_GRACE_SECONDS:-}" ]]; then
            key_errors+=("BLOCKDHCP_GRACE_SECONDS not set")
        elif ! [[ "$BLOCKDHCP_GRACE_SECONDS" =~ $UH_UINT ]]; then
            key_errors+=("BLOCKDHCP_GRACE_SECONDS invalid seconds")
        elif ! uh_fits "$BLOCKDHCP_GRACE_SECONDS"; then
            key_errors+=("BLOCKDHCP_GRACE_SECONDS exceeds the Bash integer range")
        fi
    elif [[ "${UNIFI_HOTSPOT_ENABLED:-}" != false ]]; then
        key_errors+=("UNIFI_HOTSPOT_ENABLED must be true or false")
    fi
    if (( ${#key_errors[@]} > 0 )); then
        json_error "invalid keys: ${key_errors[*]}"
        exit 1
    fi

    if [ ! -d "$ACL_PATH" ]; then
        json_error "cannot read $ACL_PATH"
        exit 1
    fi
}

# The fw group reads only the switches path. load_env would tie FWView to
# UniFi and DHCP keys the firewall never uses.
load_fw_env() {
    # PERMS
    # Owner and mode of the .env this group reads
    local env_specs env_spec env_path env_owner_want env_perms_want
    local env_owner env_perms
    env_specs=("$uhm_env root:root 600")
    for env_spec in "${env_specs[@]}"; do
        read -r env_path env_owner_want env_perms_want <<< "$env_spec"
        if [ ! -f "$env_path" ]; then
            json_error "$(basename "$env_path") not found"
            exit 1
        fi
        env_owner=$(stat -c '%U:%G' "$env_path" 2>/dev/null)
        env_perms=$(stat -c '%a' "$env_path" 2>/dev/null)
        if [[ "$env_owner" != "$env_owner_want" ]] \
           || [[ "$env_perms" != "$env_perms_want" ]]; then
            if ! chown "$env_owner_want" "$env_path" 2>/dev/null \
               || ! chmod "$env_perms_want" "$env_path" 2>/dev/null; then
                json_error "cannot fix $(basename "$env_path") perms"
                exit 1
            fi
        fi
    done

    # LOAD
    # Reads uhm.env; a malformed line returns a JSON error
    load_uhm_env "$uhm_env" 'UHM_TOGGLES' json

    # KEY CHECK
    # A missing or empty key stops the group before any file is touched
    if ! grep -q "^UHM_TOGGLES=" "$uhm_env"; then
        json_error "invalid keys: UHM_TOGGLES missing line"
        exit 1
    elif [[ -z "${UHM_TOGGLES:-}" ]]; then
        json_error "invalid keys: UHM_TOGGLES not set"
        exit 1
    fi
    fw_conf="$UHM_TOGGLES"
}

# ------------------------------------------------------------------------------
# LOG
# ------------------------------------------------------------------------------

# Emits the rows array of a log payload. Lines without a timestamp are
# dropped, and a line with no level is reported as INFO.
print_log_rows() {
    local log_data="$1"
    local log_line row_ts row_level row_msg first_row=1

    printf '['
    while IFS= read -r log_line; do
        [[ -z "$log_line" ]] && continue

        row_ts="" row_level="" row_msg=""
        if [[ "$log_line" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2}\ [0-9]{2}:[0-9]{2}:[0-9]{2})\ (INFO|WARNING|ERROR):\ (.*) ]]; then
            row_ts="${BASH_REMATCH[1]}"
            row_level="${BASH_REMATCH[2]}"
            row_msg="${BASH_REMATCH[3]}"
        elif [[ "$log_line" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2}\ [0-9]{2}:[0-9]{2}:[0-9]{2})\ (.*) ]]; then
            row_ts="${BASH_REMATCH[1]}"
            row_level="INFO"
            row_msg="${BASH_REMATCH[2]}"
        else
            continue
        fi

        [[ $first_row -eq 0 ]] && printf ','
        first_row=0
        printf '{"ts":"%s","level":"%s","msg":"%s"}' \
            "$(json_escape "$row_ts")" "$(json_escape "$row_level")" "$(json_escape "$row_msg")"
    done <<< "$log_data"
    printf ']'
}

log_status() {
    local service_active=0 service_pid="" service_uptime="" service_mem="" service_cpu="" status_out

    status_out=$(systemctl status uhmd.service 2>&1 || true)
    if echo "$status_out" | grep -q 'Active: active (running)'; then
        service_active=1
    fi
    service_pid=$(echo "$status_out" | grep -oP 'Main PID:\s+\K\d+' || true)
    service_uptime=$(echo "$status_out" | grep -oP 'Active:.*;\s+\K.+' | sed 's/\s*$//' || true)
    service_mem=$(echo "$status_out" | grep -oP 'Memory:\s+\K[^\(]+' | sed 's/\s*$//' || true)
    service_cpu=$(echo "$status_out" | grep -oP 'CPU:\s+\K.+' | sed 's/\s*$//' || true)

    jq -cn --argjson active "$service_active" --arg pid "$service_pid" \
        --arg uptime "$service_uptime" --arg mem "$service_mem" --arg cpu "$service_cpu" \
        '{active: $active, pid: $pid, uptime: $uptime, mem: $mem, cpu: $cpu, log: "'"$uhm_log_file"'"}'
}

# Searches every rotation, compressed ones included, oldest first.
# The live view (log_tail) reads only the active file.
log_grep() {
    local search_term="$1" grep_output file_size rotation log_files=()

    if [[ -z "$search_term" ]]; then
        json_error "empty search term"
        return 1
    fi
    if [[ ! "$search_term" =~ ^[[:alnum:][:space:].:/@_-]+$ ]]; then
        json_error "invalid search term"
        return 1
    fi
    if [[ ! -f "$uhm_log_file" ]]; then
        json_error "log file not found"
        return 1
    fi

    file_size=$(stat -c%s "$uhm_log_file" 2>/dev/null || echo 0)
    for rotation in 7 6 5 4 3 2; do
        [[ -f "$uhm_log_file.$rotation.gz" ]] && log_files+=("$uhm_log_file.$rotation.gz")
    done
    [[ -f "$uhm_log_file.1" ]] && log_files+=("$uhm_log_file.1")
    log_files+=("$uhm_log_file")
    grep_output=$(timeout 20 zcat -f -- "${log_files[@]}" 2>/dev/null \
        | grep -Fia -e "$search_term" | tail -n "$max_grep_lines" || true)

    printf '{"rows":'
    print_log_rows "$grep_output"
    printf ',"offset":%d,"grep":true}\n' "$file_size"
}

# Reads by byte offset instead of following the file, so a request always
# returns and the viewer keeps its own position between polls.
log_tail() {
    local byte_pos="$1" log_lines="$2"
    local file_size log_data log_rotated bytes_to_read log_chunk partial

    if [[ ! -f "$uhm_log_file" ]]; then
        json_error "log file not found"
        return 1
    fi
    file_size=$(stat -c%s "$uhm_log_file" 2>/dev/null || echo 0)

    [[ "$byte_pos" =~ $UH_UINT ]] \
        && [ "$byte_pos" -le "$file_size" ] 2>/dev/null || byte_pos=0
    [[ "$log_lines" =~ $UH_UINT ]] || log_lines=200
    { [ "${#log_lines}" -gt 4 ] || [ "$log_lines" -gt 5000 ]; } && log_lines=5000
    (( log_lines < 50 )) && log_lines=50

    if (( byte_pos == 0 )) || (( byte_pos > file_size )); then
        log_chunk=$({ cat -- "$uhm_log_file.1" 2>/dev/null
            head -c "$file_size" "$uhm_log_file" 2>/dev/null; } |
            tail -n "$log_lines"; printf X)
        log_rotated=true
    else
        if (( byte_pos >= file_size )); then
            printf '{"rows":[],"pos":%d}\n' "$file_size"
            return 0
        fi
        bytes_to_read=$(( file_size - byte_pos ))
        log_chunk=$(tail -c +"$(( byte_pos + 1 ))" "$uhm_log_file" 2>/dev/null \
            | head -c "$bytes_to_read"; printf X)
        log_rotated=false
    fi

    # The X is stripped here; it only keeps the trailing newlines that
    # command substitution would otherwise discard.
    log_chunk=${log_chunk%X}
    partial=${log_chunk##*$'\n'}
    byte_pos=$(( file_size - $(LC_ALL=C; printf '%s' "${#partial}") ))
    if [[ "$log_chunk" == *$'\n'* ]]; then
        log_data=${log_chunk%$'\n'*}
    else
        log_data=""
    fi

    printf '{"rows":'
    print_log_rows "$log_data"
    printf ',"pos":%d,"rotated":%s}\n' "$byte_pos" "$log_rotated"
}

# ------------------------------------------------------------------------------
# ACL
# ------------------------------------------------------------------------------

# Resolves an editable name to its path. Only the names listed here are
# reachable, so a crafted request can never read or write another file.
acl_path_of() {
    local acl_name="$1" mac_file

    case "$acl_name" in
        uhm-auth) printf '%s' "$UHM_MACAUTH"; return 0 ;;
        uhm-grace) printf '%s' "$UHM_GRACE"; return 0 ;;
        uhm-queue) printf '%s' "${UHM_QUEUE:-}"; return 0 ;;
        blockdhcp) printf '%s' "$ACL_BLOCK_FILE"; return 0 ;;
    esac

    shopt -s nullglob
    for mac_file in "$ACL_PATH"/mac-*.txt; do
        if [[ "$(basename "$mac_file" .txt)" == "$acl_name" ]]; then
            shopt -u nullglob
            printf '%s' "$mac_file"
            return 0
        fi
    done
    shopt -u nullglob
    return 1
}

acl_pattern_of() {
    local acl_name="$1"

    case "$acl_name" in
        uhm-auth) printf '%s' "$commentable_epoch_pattern" ;;
        uhm-grace) printf '%s' "$strict_epoch_pattern" ;;
        uhm-queue) printf '%s' "$bare_mac_pattern" ;;
        blockdhcp) printf '%s' "$strict_no_epoch_pattern" ;;
        *) printf '%s' "$commentable_no_epoch_pattern" ;;
    esac
}

acl_list() {
    local mac_file entries=() acl_name acl_file

    for acl_name in uhm-auth uhm-grace uhm-queue blockdhcp; do
        acl_file=$(acl_path_of "$acl_name") || continue
        [ -n "$acl_file" ] && [ -f "$acl_file" ] && entries+=("$acl_name")
    done

    shopt -s nullglob
    for mac_file in "$ACL_PATH"/mac-*.txt; do
        entries+=("$(basename "$mac_file" .txt)")
    done
    shopt -u nullglob

    printf '%s\n' "${entries[@]+"${entries[@]}"}" | jq -Rcn '{files: [inputs | select(length > 0)]}'
}

acl_read() {
    local acl_name="$1" acl_file line_count acl_hash

    if ! acl_file=$(acl_path_of "$acl_name") || [ -z "$acl_file" ]; then
        json_error "unknown ACL file"
        return 1
    fi
    if [ ! -f "$acl_file" ]; then
        json_error "$(basename "$acl_file") not found"
        return 1
    fi

    # Hash first: a change between both reads then rejects the save
    acl_hash=$(sha256sum < "$acl_file") || { json_error "cannot read $(basename "$acl_file")"; return 1; }
    line_count=$(grep -c '' "$acl_file" 2>/dev/null) || line_count=0
    jq -Rsc --arg name "$acl_name" --arg path "$acl_file" --argjson lines "$line_count" --arg hash "${acl_hash%% *}" \
        '{name: $name, path: $path, lines: $lines, hash: $hash, content: .}' < "$acl_file"
}

# Writes only after every line matches the format its own file requires.
# Reject the entire edit on any malformed line. During reload, uhmleases.sh
# aborts for mac-*.txt and uhm-auth.txt but drops bad lines from
# blockdhcp.txt, uhm-grace.txt and uhm-queue.txt.
acl_write() {
    local acl_name="$1" read_hash="${2:-}" acl_file line_pattern acl_hash
    local new_content line_number=0 acl_line tmp_file byte_count

    if ! acl_file=$(acl_path_of "$acl_name") || [ -z "$acl_file" ]; then
        json_error "unknown ACL file"
        return 1
    fi
    if [ ! -f "$acl_file" ]; then
        json_error "$(basename "$acl_file") not found"
        return 1
    fi

    new_content=$(cat) || { json_error "cannot read ACL content"; return 1; }
    byte_count=${#new_content}
    if (( byte_count > max_upload_bytes )); then
        json_error "content too large"
        return 1
    fi

    line_pattern=$(acl_pattern_of "$acl_name")
    tmp_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    temp_files+=("$tmp_file")

    while IFS= read -r acl_line || [ -n "$acl_line" ]; do
        acl_line="${acl_line%$'\r'}"
        line_number=$((line_number + 1))
        [[ -z "$acl_line" ]] && continue
        if ! [[ "$acl_line" =~ $line_pattern ]]; then
            jq -cn --argjson line "$line_number" --arg content "$acl_line" \
                '{error: "malformed line", line: $line, content: $content}'
            return 1
        fi
        if [[ "$acl_name" != "uhm-queue" ]]; then
            local malformed_ip
            malformed_ip="$(printf '%s' "$acl_line" | cut -d';' -f3)"
            if [[ -n "$malformed_ip" ]] && ! [[ "$malformed_ip" =~ $UH_IPV4 ]]; then
                jq -cn --argjson line "$line_number" --arg content "$acl_line" \
                    '{error: "invalid IP", line: $line, content: $content}'
                return 1
            fi
        fi
        if [[ "$acl_name" == "uhm-auth" || "$acl_name" == "uhm-grace" ]]; then
            local entry_epoch
            entry_epoch=$(printf '%s' "$acl_line" | cut -d';' -f5)
            if ! [[ "$entry_epoch" =~ $UH_UINT ]] || ! uh_fits "$entry_epoch"; then
                jq -cn --argjson line "$line_number" --arg content "$acl_line" \
                    '{error: "invalid epoch", line: $line, content: $content}'
                return 1
            fi
        fi
        printf '%s\n' "$acl_line" >> "$tmp_file" \
            || { json_error "cannot write ACL content"; return 1; }
    done <<< "$new_content"

    # Same lock the daemon takes while it mutates the ACL files, on the same
    # descriptor 201, so a web save and a cycle never overlap.
    (umask 077; : >> "$cycle_lock")
    exec 201>"$cycle_lock"
    flock -w 10 201 || { json_error "ACL file busy"; return 1; }
    if ! recover_uhm_expiry "$UHM_MACAUTH" "$UHM_QUEUE"; then
        flock -u 201
        json_error "$(uhm_expiry_recovery_message "$UHM_MACAUTH")"
        return 1
    fi

    # The list changed after it was read: saving would erase that change
    if [ -n "$read_hash" ]; then
        acl_hash=$(sha256sum < "$acl_file") || acl_hash=""
        if [[ "${acl_hash%% *}" != "$read_hash" ]]; then
            flock -u 201
            json_error "not saved: the list changed; reload it and repeat your edit"
            return 1
        fi
    fi

    # Owner, group and mode go on a sibling temporary file. One rename publishes it.
    local publish_file
    if ! publish_file=$(mktemp "${acl_file}.XXXXXX"); then
        flock -u 201
        json_error "cannot save $(basename "$acl_file")"
        return 1
    fi
    temp_files+=("$publish_file")
    if ! { cp -f "$acl_file" "${acl_file}.bak" \
        && cat "$tmp_file" > "$publish_file" \
        && chown root:root "$publish_file" \
        && chmod 600 "$publish_file" \
        && mv -fT -- "$publish_file" "$acl_file"; }; then
        rm -f -- "$publish_file"
        flock -u 201
        json_error "cannot save $(basename "$acl_file")"
        return 1
    fi
    acl_hash=$(sha256sum < "$acl_file") || acl_hash=""
    line_number=$(grep -c '' "$acl_file" 2>/dev/null) || line_number=0
    flock -u 201

    jq -cn --arg name "$acl_name" --argjson lines "$line_number" --arg hash "${acl_hash%% *}" \
        '{saved: true, name: $name, lines: $lines, hash: $hash}'
}

# ------------------------------------------------------------------------------
# FIREWALL
# ------------------------------------------------------------------------------

# Same file checks uhmiptables.sh applies before it trusts the switches.
fw_check_conf() {
    local fw_owner fw_mode
    if [ -L "$fw_conf" ] || [ ! -f "$fw_conf" ]; then
        json_error "toggles.conf not found"
        return 1
    fi
    fw_owner=$(stat -c %u "$fw_conf") && fw_mode=$(stat -c %a "$fw_conf") || {
        json_error "cannot read toggles.conf"; return 1; }
    if [[ "$fw_owner" != 0 ]] || (( (8#$fw_mode & 022) != 0 )); then
        json_error "toggles.conf: unsafe owner or permissions"
        return 1
    fi
}

# Lists every switch with its value and the comment line above it as label.
fw_read() {
    local fw_line fw_label="" fw_key fw_value
    fw_check_conf || return 1
    while IFS= read -r fw_line || [ -n "$fw_line" ]; do
        fw_line="${fw_line%$'\r'}"
        if [[ "$fw_line" =~ ^#[[:space:]]?(.*)$ ]]; then
            fw_label="${BASH_REMATCH[1]}"
            continue
        fi
        if [[ "$fw_line" =~ ^([A-Z][A-Z0-9_]*)=(on|off)$ ]]; then
            fw_key="${BASH_REMATCH[1]}"
            fw_value="${BASH_REMATCH[2]}"
            printf '%s\t%s\t%s\n' "$fw_key" "$fw_value" "$fw_label"
        fi
        fw_label=""
    done < "$fw_conf" | jq -Rcn --arg path "$fw_conf" \
        '{path: $path, toggles: [inputs | split("\t") | {key: .[0], value: .[1], label: .[2]}]}'
}

# Changes one existing switch. Only a key already in the file is accepted,
# and only on/off as value, so the web never writes free text here.
fw_write() {
    local fw_key="$1" fw_value="$2" publish_file
    if ! [[ "$fw_key" =~ ^[A-Z][A-Z0-9_]*$ ]] || ! [[ "$fw_value" =~ ^(on|off)$ ]]; then
        json_error "invalid switch"
        return 1
    fi
    fw_check_conf || return 1
    (umask 077; : >> "$fw_lock")
    exec 202>"$fw_lock"
    flock -w 10 202 || { json_error "toggles.conf busy"; return 1; }
    if ! grep -qE "^${fw_key}=(on|off)"$'\r?$' "$fw_conf"; then
        flock -u 202
        json_error "unknown switch"
        return 1
    fi
    # Owner, group and mode go on a sibling temporary file. One rename publishes it.
    if ! publish_file=$(mktemp "${fw_conf}.XXXXXX"); then
        flock -u 202
        json_error "cannot save toggles.conf"
        return 1
    fi
    temp_files+=("$publish_file")
    if ! { awk -v k="$fw_key" -v v="$fw_value" \
            '{ sub(/\r$/, "") } $0 ~ "^" k "=(on|off)$" { print k "=" v; next } { print }' \
            "$fw_conf" > "$publish_file" \
        && chown root:root "$publish_file" \
        && chmod 600 "$publish_file" \
        && mv -fT -- "$publish_file" "$fw_conf"; }; then
        rm -f -- "$publish_file"
        flock -u 202
        json_error "cannot save toggles.conf"
        return 1
    fi
    flock -u 202
    jq -cn --arg key "$fw_key" --arg value "$fw_value" '{saved: true, key: $key, value: $value}'
}

# ------------------------------------------------------------------------------
# REPORT
# ------------------------------------------------------------------------------

found_in() {
    grep -qiE "^a;${1};" "$2"
}

found_in_leases() {
    grep -qiF "$1" "$2"
}

found_in_acl_dir() {
    grep -qiE "^#?a;${1};" "$ACL_PATH"/mac-*.txt 2>/dev/null
}

# Per-MAC presence across every local source, plus the warnings raised by
# the state combinations uhm never produces on its own.
report_mac_object() {
    local mac_addr="$1"
    local in_hotspot=0 in_grace=0 in_block=0 in_acl=0 in_leases=0
    local mac_files="" warnings=() grace_line grace_ts grace_end
    local remaining_seconds grace_left=""

    found_in "$mac_addr" "$UHM_MACAUTH" && in_hotspot=1
    found_in "$mac_addr" "$UHM_GRACE" && in_grace=1
    found_in "$mac_addr" "$ACL_BLOCK_FILE" && in_block=1
    found_in_acl_dir "$mac_addr" && in_acl=1
    found_in_leases "$mac_addr" "$PYDHCPD_LEASES" && in_leases=1

    if (( in_acl == 1 )); then
        mac_files=$(grep -liE "^#?a;${mac_addr};" "$ACL_PATH"/mac-*.txt 2>/dev/null | xargs -r -n1 basename | paste -sd, -)
    fi

    if (( in_grace == 1 )); then
        grace_line=$(grep -iE "^a;${mac_addr};" "$UHM_GRACE" | head -1)
        grace_ts=$(echo "$grace_line" | awk -F';' '{print $5}')
        if [[ "$grace_ts" =~ $UH_UINT ]] \
           && grace_end=$(uh_calc add "$grace_ts" "$BLOCKDHCP_GRACE_SECONDS") \
           && remaining_seconds=$(uh_calc sub "$grace_end" "$(date +%s)"); then
            if (( remaining_seconds > 0 )); then
                grace_left=$(printf '%dh %dm' "$((remaining_seconds/3600))" "$(( (remaining_seconds%3600)/60 ))")
            else
                grace_left="EXPIRED"
            fi
        else
            grace_left="malformed"
        fi
    fi

    if (( in_block == 1 )); then
        (( in_acl == 1 )) && warnings+=("In blockdhcp AND mac -- should be in one, not both")
        (( in_grace == 1 )) && warnings+=("In blockdhcp AND uhm-grace -- contradictory state")
        (( in_leases == 1 )) && warnings+=("In blockdhcp AND leases -- lease should have been cleared")
    fi
    if (( in_grace == 1 )) && (( in_leases == 0 )); then
        warnings+=("In uhm-grace without active lease -- normal with a short pool lease")
    fi
    if (( in_hotspot == 1 )) && (( in_grace == 1 )); then
        warnings+=("In uhm-auth AND uhm-grace -- run uhmreload.sh to clear uhm-grace")
    fi
    if (( in_hotspot + in_grace + in_block + in_acl + in_leases == 0 )); then
        warnings+=("MAC not found in any data source")
    fi

    printf '%s\n' "${warnings[@]+"${warnings[@]}"}" | jq -Rsc \
        --arg mac "$mac_addr" \
        --argjson auth "$in_hotspot" --argjson grace "$in_grace" \
        --argjson block "$in_block" --argjson acl "$in_acl" \
        --argjson leases "$in_leases" \
        --arg files "$mac_files" --arg left "$grace_left" \
        '{mac: $mac, auth: $auth, grace: $grace, block: $block, acl: $acl,
          leases: $leases, files: $files, grace_left: $left,
          warnings: (split("\n") | map(select(length > 0)))}'
}

report_mac() {
    local mac_addr="${1,,}"

    if ! [[ "$mac_addr" =~ $UH_MAC ]]; then
        json_error "invalid MAC format"
        return 1
    fi
    report_mac_object "$mac_addr" | jq -c '{rows: [.]}'
}

report_grace() {
    local now_epoch acl_status mac_addr client_ip client_name grace_ts rest_of_line
    local total_entries=0 expired_count=0 tmp_file

    now_epoch=$(date +%s)
    tmp_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    temp_files+=("$tmp_file")

    while IFS=';' read -r acl_status mac_addr client_ip client_name grace_ts rest_of_line; do
        [[ -z "$acl_status$mac_addr$client_ip$client_name$grace_ts" ]] && continue
        [[ "$acl_status" != "a" ]] && continue
        [[ "$grace_ts" =~ $UH_UINT ]] || continue
        local grace_end remaining_seconds
        grace_end=$(uh_calc add "$grace_ts" \
            "$BLOCKDHCP_GRACE_SECONDS") || continue
        remaining_seconds=$(uh_calc sub "$grace_end" "$now_epoch") || continue
        total_entries=$((total_entries+1))
        if (( remaining_seconds > 0 )); then
            printf '%s\t%s\t%s\t%dh %dm\n' "$mac_addr" "$client_ip" "$client_name" \
                "$((remaining_seconds/3600))" "$(( (remaining_seconds%3600)/60 ))" >> "$tmp_file"
        else
            expired_count=$((expired_count+1))
            printf '%s\t%s\t%s\tEXPIRED\n' "$mac_addr" "$client_ip" "$client_name" >> "$tmp_file"
        fi
    done < "$UHM_GRACE"

    jq -Rsc --argjson total "$total_entries" --argjson expired "$expired_count" \
        '{total: $total, expired: $expired, active: ($total - $expired),
          rows: [split("\n")[] | select(length > 0) | split("\t")
                 | {mac: .[0], ip: .[1], name: .[2], expires: .[3]}]}' < "$tmp_file"
}

# Collects every MAC every local source knows about, then reports the ones
# whose combination of states is contradictory, plus the totals.
collect_all_macs() {
    local tmp_file="$1" acl_file

    for acl_file in "$UHM_MACAUTH" "$UHM_GRACE" "$ACL_BLOCK_FILE"; do
        awk -F';' '$1=="a"{print tolower($2)}' "$acl_file" >> "$tmp_file"
    done

    shopt -s nullglob
    for acl_file in "$ACL_PATH"/mac-*.txt; do
        grep -hioE "^#?a;$UH_MAC_RE" "$acl_file" | cut -d';' -f2 \
            | tr '[:upper:]' '[:lower:]' >> "$tmp_file"
    done
    shopt -u nullglob

    grep -ioE "$UH_MAC_RE" "$PYDHCPD_LEASES" \
        | tr '[:upper:]' '[:lower:]' >> "$tmp_file"
}

report_consistency() {
    local tmp_file rows_file all_macs=() mac_addr
    local cnt_grace=0 cnt_block=0 cnt_acl=0 cnt_hotspot=0 cnt_leases=0 total_warnings=0
    local mac_object warn_count

    tmp_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    rows_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    temp_files+=("$tmp_file" "$rows_file")

    collect_all_macs "$tmp_file"
    mapfile -t all_macs < <(sort -u "$tmp_file" | grep -E "$UH_MAC")

    for mac_addr in "${all_macs[@]+"${all_macs[@]}"}"; do
        mac_object=$(report_mac_object "$mac_addr")
        cnt_hotspot=$((cnt_hotspot + $(jq -r '.auth' <<< "$mac_object")))
        cnt_grace=$((cnt_grace + $(jq -r '.grace' <<< "$mac_object")))
        cnt_block=$((cnt_block + $(jq -r '.block' <<< "$mac_object")))
        cnt_acl=$((cnt_acl + $(jq -r '.acl' <<< "$mac_object")))
        cnt_leases=$((cnt_leases + $(jq -r '.leases' <<< "$mac_object")))
        warn_count=$(jq -r '.warnings | length' <<< "$mac_object")
        if (( warn_count > 0 )); then
            total_warnings=$((total_warnings + warn_count))
            printf '%s\n' "$mac_object" >> "$rows_file"
        fi
    done

    jq -sc --argjson total "${#all_macs[@]}" --argjson grace "$cnt_grace" \
        --argjson block "$cnt_block" --argjson acl "$cnt_acl" \
        --argjson auth "$cnt_hotspot" --argjson leases "$cnt_leases" \
        --argjson warnings "$total_warnings" \
        '{summary: {total: $total, grace: $grace, block: $block, acl: $acl,
                    auth: $auth, leases: $leases, warnings: $warnings},
          rows: .}' "$rows_file"
}

report_search() {
    local search_query="${1,,}" tmp_file rows_file acl_file found_macs=() mac_addr

    if [[ -z "$search_query" ]]; then
        json_error "empty search term"
        return 1
    fi
    if [[ ! "$search_query" =~ ^[[:alnum:].:_-]+$ ]]; then
        json_error "invalid search term"
        return 1
    fi

    tmp_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    rows_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    temp_files+=("$tmp_file" "$rows_file")

    for acl_file in "$UHM_MACAUTH" "$UHM_GRACE" "$ACL_BLOCK_FILE"; do
        grep -iF -- "$search_query" "$acl_file" \
            | awk -F';' '$1=="a"{print tolower($2)}' >> "$tmp_file"
    done

    shopt -s nullglob
    for acl_file in "$ACL_PATH"/mac-*.txt; do
        grep -hiF -- "$search_query" "$acl_file" \
            | grep -ioE "^#?a;$UH_MAC_RE" | cut -d';' -f2 \
            | tr '[:upper:]' '[:lower:]' >> "$tmp_file"
    done
    shopt -u nullglob

    awk -v query="${search_query,,}" '
        /^lease [0-9.]+ \{$/ { mac=""; found=0 }
        { if (index(tolower($0), query)) found=1 }
        /^[[:space:]]*hardware[[:space:]]+ethernet[[:space:]]+/ {
            mac=$3; sub(/;$/, "", mac)
        }
        /^}$/ { if (found && mac != "") print tolower(mac) }
    ' "$PYDHCPD_LEASES" >> "$tmp_file"

    mapfile -t found_macs < <(sort -u "$tmp_file" | grep -E "$UH_MAC")
    for mac_addr in "${found_macs[@]+"${found_macs[@]}"}"; do
        report_mac_object "$mac_addr" >> "$rows_file"
    done

    jq -sc --arg query "$search_query" '{query: $query, rows: .}' "$rows_file"
}

# ------------------------------------------------------------------------------
# UNIFI
# ------------------------------------------------------------------------------

session_cookie=""
csrf_token=""
api_base_url=""

# Derives the API prefix from keys load_env() already validated -- no key
# checking of its own, KEY CHECK is the only place that validates.
unifi_require_config() {
    if [[ "$UNIFI_TYPE" == "classic" ]]; then
        api_base_url="$UNIFI_CONTROLLER_URL/api/s/$UNIFI_SITE"
    else
        api_base_url="$UNIFI_CONTROLLER_URL/proxy/network/api/s/$UNIFI_SITE"
    fi
}

# Credentials reach jq through the environment and curl through stdin, so
# the password never appears in any process argv.
do_login() {
    local login_path login_payload login_response auth_token
    local jwt_payload pad_len padded_jwt
    local tls_opts=(-k)

    [[ -n "${UNIFI_CERT_PIN:-}" ]] && tls_opts=(-k --pinnedpubkey "$UNIFI_CERT_PIN")
    if [[ "$UNIFI_TYPE" == "classic" ]]; then
        login_path="/api/login"
    else
        login_path="/api/auth/login"
    fi

    login_payload=$(UH_JQ_USER="$UNIFI_USERNAME" UH_JQ_PASS="$UNIFI_PASSWORD" jq -n \
        '{username: env.UH_JQ_USER, password: env.UH_JQ_PASS}')
    login_response=$(curl -si "${tls_opts[@]}" -X POST -H "Content-Type: application/json" \
        --data-binary @- \
        --connect-timeout 10 --max-time 40 \
        "$UNIFI_CONTROLLER_URL$login_path" <<< "$login_payload")

    if [[ "$UNIFI_TYPE" == "classic" ]]; then
        session_cookie=$(echo "$login_response" | grep -i "^set-cookie:" | grep -i "unifises=" | head -1 \
            | sed -E "s/.*unifises=([^;]+).*/unifises=\1/" | tr -d "\r")
        csrf_token=$(echo "$login_response" | grep -iE "^x-(updated-)?csrf-token:" | tail -1 | awk '{print $2}' | tr -d "\r")
    else
        auth_token=$(echo "$login_response" | grep -i "^set-cookie:" | grep -i "TOKEN=" | head -1 \
            | sed -E "s/.*TOKEN=([^;]+).*/\1/" | tr -d "\r")
        if [ -z "$auth_token" ]; then
            json_error "UniFi login failed"
            exit 1
        fi
        session_cookie="TOKEN=${auth_token}"
        jwt_payload=$(echo "$auth_token" | cut -d'.' -f2 | tr '_-' '/+')
        pad_len=$(( (4 - ${#jwt_payload} % 4) % 4 ))
        padded_jwt="$jwt_payload"
        if (( pad_len > 0 )); then
            padded_jwt="${jwt_payload}$(printf '%*s' "$pad_len" '' | tr ' ' '=')"
        fi
        csrf_token=$(echo "$padded_jwt" | base64 -d 2>/dev/null \
            | jq -r '.csrfToken // empty' 2>/dev/null || true)
        if [[ -z "$csrf_token" ]]; then
            csrf_token=$(echo "$login_response" | grep -iE "^x-(updated-)?csrf-token:" | tail -1 | awk '{print $2}' | tr -d "\r")
        fi
    fi

    if [ -z "$session_cookie" ]; then
        json_error "UniFi login failed"
        exit 1
    fi
}

# Session headers reach curl through stdin, same reason as the password
api_get() {
    local tls_opts=(-k)

    [[ -n "${UNIFI_CERT_PIN:-}" ]] && tls_opts=(-k --pinnedpubkey "$UNIFI_CERT_PIN")
    curl -s "${tls_opts[@]}" -X GET \
        --connect-timeout 10 --max-time "$UHM_API_TIMEOUT_SECONDS" \
        -H @- \
        "$api_base_url/$1" <<< $'X-CSRF-Token: '"$csrf_token"$'\nCookie: '"$session_cookie"
}

unifi_fetch() {
    local endpoint="$1" response_json response_rc

    response_json=$(api_get "$endpoint")
    response_rc=$(jq -r '.meta.rc // "error"' <<< "$response_json" 2>/dev/null)
    if [[ "$response_rc" != "ok" ]]; then
        json_error "$endpoint query failed"
        return 1
    fi
    printf '%s' "$response_json"
}

# Check the selected WLAN before issuing a report that depends on it.
check_selected_essid() {
    local wlan_json

    wlan_json=$(unifi_fetch "rest/wlanconf") || { printf '%s\n' "$wlan_json"; return 1; }
    if ! jq -e --arg essid "$UHM_ESSID" '
        [.data[] | select(.name == $essid)] | length == 1
    ' <<< "$wlan_json" >/dev/null 2>&1; then
        json_error "The configured SSID ($UHM_ESSID) must match exactly one SSID in UniFi. Check UHM_ESSID in uhm.env."
        return 1
    fi
}

# Writes every MAC listed in any mac-*.txt, active or commented, one per
# line. A managed device is authorized through authorize-guest by design,
# so it must never be reported as an anomaly.
managed_macs() {
    local mac_file

    shopt -s nullglob
    for mac_file in "$ACL_PATH"/mac-*.txt; do
        grep -hioE "^#?a;$UH_MAC_RE" "$mac_file" | cut -d';' -f2 | tr '[:upper:]' '[:lower:]'
    done
    shopt -u nullglob
}

unifi_status() {
    local sta_json guest_json voucher_json
    local sta_file guest_file voucher_file

    sta_json=$(unifi_fetch "stat/sta") || { printf '%s\n' "$sta_json"; exit 1; }
    guest_json=$(unifi_fetch "stat/guest") || { printf '%s\n' "$guest_json"; exit 1; }
    voucher_json=$(unifi_fetch "stat/voucher") || { printf '%s\n' "$voucher_json"; exit 1; }

    sta_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    guest_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    voucher_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    temp_files+=("$sta_file" "$guest_file" "$voucher_file")
    printf '%s' "$sta_json" > "$sta_file"
    printf '%s' "$guest_json" > "$guest_file"
    printf '%s' "$voucher_json" > "$voucher_file"

    jq -cn --slurpfile sta "$sta_file" --slurpfile guest "$guest_file" --slurpfile voucher "$voucher_file" \
        --arg url "$UNIFI_CONTROLLER_URL" --arg site "$UNIFI_SITE" --arg type "$UNIFI_TYPE" \
        '$sta[0] as $sta | $guest[0] as $guest | $voucher[0] as $voucher |
         {controller: $url, site: $site, type: $type,
          rows: [{endpoint: "stat/sta", rc: ($sta.meta.rc // "error"), entries: ($sta.data|length)},
                 {endpoint: "stat/guest", rc: ($guest.meta.rc // "error"), entries: ($guest.data|length)},
                 {endpoint: "stat/voucher", rc: ($voucher.meta.rc // "error"), entries: ($voucher.data|length)}]}'
}

# Voucher resolution, same order uhmhotspot.sh uses: the code written into
# the hostname field at authorization time, verified against stat/voucher,
# and stat/guest only as a fallback for a client still connected.
unifi_authorized() {
    local sta_json guest_json voucher_json auth_file
    local sta_file guest_file voucher_file

    sta_json=$(unifi_fetch "stat/sta") || { printf '%s\n' "$sta_json"; exit 1; }
    guest_json=$(unifi_fetch "stat/guest") || { printf '%s\n' "$guest_json"; exit 1; }
    voucher_json=$(unifi_fetch "stat/voucher") || { printf '%s\n' "$voucher_json"; exit 1; }

    auth_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    sta_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    guest_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    voucher_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    temp_files+=("$auth_file" "$sta_file" "$guest_file" "$voucher_file")
    awk -F';' '$1=="a"{print tolower($2)"\t"$3"\t"$4"\t"$5}' "$UHM_MACAUTH" > "$auth_file"
    printf '%s' "$sta_json" > "$sta_file"
    printf '%s' "$guest_json" > "$guest_file"
    printf '%s' "$voucher_json" > "$voucher_file"

    jq -Rsc --slurpfile sta "$sta_file" --slurpfile guest "$guest_file" --slurpfile voucher "$voucher_file" '
        ($voucher[0].data // []) as $vouchers |
        ($guest[0].data // []) as $guests |
        ($sta[0].data // []) as $stations |
        {rows: [split("\n")[] | select(length > 0) | split("\t") |
            .[0] as $mac | .[1] as $ip | .[2] as $host | (.[3] // "") as $end |
            (($host | capture("-(?<code>[0-9]+)$") | .code) // "") as $hostcode |
            (first($guests[] | select((.mac // "" | ascii_downcase) == $mac) | .voucher_code) // "") as $guestcode |
            (if $hostcode != "" then $hostcode else $guestcode end) as $code |
            (first($vouchers[] | select(.code == $code)) // null) as $found |
            {mac: $mac, ip: $ip, host: $host, code: $code,
             status: (if $code == "" then "NO-VOUCHER"
                      elif $found == null then "NO-RECORD"
                      else ($found.status // "N/A"
                            | sub("USED_MULTIPLE"; "MULTI")
                            | sub("VALID_MULTI"; "MULTI")
                            | sub("VALID_ONE"; "VALID")) end),
             expires: (try ($end | tonumber | localtime | strftime("%Y-%m-%d %H:%M:%S")) catch "N/A"),
             online: ([$stations[] | select((.mac // "" | ascii_downcase) == $mac)] | length > 0)}]}
    ' < "$auth_file"
}

unifi_vouchers() {
    local voucher_json

    voucher_json=$(unifi_fetch "stat/voucher") || { printf '%s\n' "$voucher_json"; exit 1; }
    jq -c --rawfile authfile "$UHM_MACAUTH" '
        [(.data // [])[] | {code: .code, quota: (.quota // 0), used: (.used // 0),
            duration: (.duration // 0), end_time: (.end_time // null),
            note: (.note // ""), create_time: (.create_time // 0)}] as $api |
        ($api | map(.code)) as $listed |
        ($authfile | split("\n") | map(select(startswith("a;")) | split(";"))
           | map(select((.[3] // "") | test("-[0-9]+$")))
           | map({code: ((.[3] | capture("-(?<c>[0-9]+)$")).c),
                  end_time: ((.[4] // "") | try tonumber catch null)})
           | map(select(.code as $c | ($listed | index($c)) | not))
           | group_by(.code) | map(.[0])
           | map({code: .code, quota: null, used: null, duration: null,
                  end_time: .end_time, note: "", create_time: 0})) as $local |
        {rows: ($api + $local)}
    ' <<< "$voucher_json"
}

# Three mutually exclusive categories, decided by where the MAC lives and
# never by authorized_by, so a real anomaly is not buried under the
# routine mac-*.txt traffic.
unifi_guests() {
    local guest_json managed_file guest_file

    guest_json=$(unifi_fetch "stat/guest") || { printf '%s\n' "$guest_json"; exit 1; }
    managed_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    guest_file=$(mktemp) || { json_error "cannot create temp file"; return 1; }
    temp_files+=("$managed_file" "$guest_file")
    managed_macs | sort -u > "$managed_file"
    printf '%s' "$guest_json" > "$guest_file"

    jq -Rsc --slurpfile guest "$guest_file" --rawfile authfile "$UHM_MACAUTH" '
        (split("\n") | map(select(length > 0))) as $managed |
        ($authfile | split("\n") | map(select(startswith("a;")) | split(";")[1] | ascii_downcase)) as $authorized |
        {rows: [($guest[0].data // [])[] |
            (.mac // "" | ascii_downcase) as $mac |
            {mac: $mac, hostname: (.hostname // ""), authorized_by: (.authorized_by // ""),
             code: (.voucher_code // ""),
             category: (if ($managed | index($mac)) then "MANAGED"
                        elif ($authorized | index($mac)) then "VOUCHER"
                        else "UNKNOWN" end)}]}
    ' < "$managed_file"
}

unifi_unauthorized() {
    local sta_json

    sta_json=$(unifi_fetch "stat/sta") || { printf '%s\n' "$sta_json"; exit 1; }
    jq -c --arg essid "${UHM_ESSID:-}" \
        '{rows: [(.data // [])[] | select((.essid // "") == $essid and (.authorized // false) == false)
          | {mac: (.mac // "" | ascii_downcase), ip: (.ip // ""), hostname: (.hostname // ""),
             essid: (.essid // ""), is_guest: (.is_guest // false)}]}' <<< "$sta_json"
}

# ------------------------------------------------------------------------------
# ACTIONS
# ------------------------------------------------------------------------------

usage() {
    cat <<EOF
Usage: sudo bash $(basename "$0") <group> --<action> [arguments]

Groups and actions:
  log    --tail [pos] [lines] | --grep <term> | --status
  acl    --list | --read <name> | --write <name> (content on stdin)
  fw     --read | --write <KEY> <on|off>
  report --mac <mac> | --grace | --consistency | --search <query>
  unifi  --status | --authorized | --vouchers | --guests | --unauthorized
EOF
}

tool_group="${1:-}"
tool_action="${2:-}"

case "$tool_group" in
    -h|--help)
        usage
        exit 0
        ;;
    "")
        usage
        exit 1
        ;;
esac

# start
# Both messages go to stderr: stdout carries the JSON document, and
# web/api.php discards stderr, so neither reaches the consumer.
echo "$(date '+%Y-%m-%d %H:%M:%S') INFO: uhmtool start..." >&2

case "$tool_group" in
    log)
        case "$tool_action" in
            --tail) log_tail "${3:-0}" "${4:-200}" || exit 1 ;;
            --grep) log_grep "${3:-}" || exit 1 ;;
            --status) log_status || exit 1 ;;
            *) json_error "unknown log action"; exit 1 ;;
        esac
        ;;
    acl)
        load_env
        case "$tool_action" in
            --list) acl_list || exit 1 ;;
            --read) acl_read "${3:-}" || exit 1 ;;
            --write) acl_write "${3:-}" "${4:-}" || exit 1 ;;
            *) json_error "unknown acl action"; exit 1 ;;
        esac
        ;;
    fw)
        load_fw_env
        case "$tool_action" in
            --read) fw_read || exit 1 ;;
            --write) fw_write "${3:-}" "${4:-}" || exit 1 ;;
            *) json_error "unknown fw action"; exit 1 ;;
        esac
        ;;
    report)
        load_env
        case "$tool_action" in
            --mac) report_mac "${3:-}" || exit 1 ;;
            --grace) report_grace || exit 1 ;;
            --consistency) report_consistency || exit 1 ;;
            --search) report_search "${3:-}" || exit 1 ;;
            *) json_error "unknown report action"; exit 1 ;;
        esac
        ;;
    unifi)
        load_env
        case "$tool_action" in
            --authorized|--vouchers|--guests|--unauthorized)
                if [[ "${UNIFI_HOTSPOT_ENABLED:-}" != true ]]; then
                    json_error "This report is only available in Hotspot mode. UHM is configured in Manual mode."
                    exit 1
                fi
                ;;
        esac
        unifi_require_config
        do_login
        if [[ "$tool_action" == --unauthorized ]]; then
            check_selected_essid || exit 1
        fi
        case "$tool_action" in
            --status) unifi_status || exit 1 ;;
            --authorized) unifi_authorized || exit 1 ;;
            --vouchers) unifi_vouchers || exit 1 ;;
            --guests) unifi_guests || exit 1 ;;
            --unauthorized) unifi_unauthorized || exit 1 ;;
            *) json_error "unknown unifi action"; exit 1 ;;
        esac
        ;;
    *)
        json_error "unknown group"
        exit 1
        ;;
esac

# ------------------------------------------------------------------------------
# END
# ------------------------------------------------------------------------------

echo "$(date '+%Y-%m-%d %H:%M:%S') INFO: uhmtool done" >&2

exit 0
