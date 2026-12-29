#!/bin/bash
# maravento.com
#
################################################################################
#
# uhmbk -- configuration backup for uhm
# FILE: tools/uhmbk.sh
#
# USAGE:
# COMMAND                         ACTION
# sudo bash uhmbk.sh              Create a backup now
# sudo bash uhmbk.sh --install    Register the @monthly cron entry
# sudo bash uhmbk.sh --uninstall  Remove the cron entry (keeps archives)
# sudo bash uhmbk.sh --restore    Restore a backup chosen from the list
#
# LOG: /var/log/uhm.log
#
################################################################################

set -euo pipefail

# root check
if [ "$(command -p id -u)" != "0" ]; then
    echo "$(command -p date '+%Y-%m-%d %H:%M:%S') ERROR: This script must be run as root -abort" >&2
    exit 1
fi

# ------------------------------------------------------------------------------
# REQUIREMENTS
# ------------------------------------------------------------------------------

# path for cron
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# logging
log_file="/var/log/uhm.log"
log() {
    local log_msg="$(date '+%Y-%m-%d %H:%M:%S') $1"
    echo "$log_msg" >> "$log_file" 2>/dev/null || true
    if [[ "$1" == ERROR:* ]]; then
        echo "$log_msg" >&2
    else
        echo "$log_msg"
    fi
}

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
for dep_pkg in zip unzip iproute2 sudo coreutils findutils util-linux cron diffutils grep; do
    if [[ "$(dpkg-query -W -f='${Status}' "$dep_pkg" 2>/dev/null)" != *"ok installed"* ]]; then
        log "ERROR: dependency '$dep_pkg' is not installed -abort"
        exit 1
    fi
done

# ------------------------------------------------------------------------------
# VARIABLES
# ------------------------------------------------------------------------------

# validation - integer only; use directly with =~
UH_UINT='^(0|[1-9][0-9]*)$'

uhm_env="/etc/uhm/uhm.env"
installed_path="/etc/uhm/tools/$(basename "$0")"
restore_tmp=""

# ------------------------------------------------------------------------------
# FUNCTIONS
# ------------------------------------------------------------------------------

# CRON_D
# Replace one task; retain other project tasks and serialize writers.
cron_d_set() (
    local match="$1" line="$2"
    local cron_file="/etc/cron.d/uhm"
    local cron_tmp cron_status

    [ -n "$match" ] || return 1
    [ ! -L "$cron_file" ] || return 1
    [ ! -e "$cron_file" ] || [ -f "$cron_file" ] || return 1
    [ ! -L "${cron_file}.lock" ] || return 1
    (umask 077; : >> "${cron_file}.lock") || return 1
    exec 201>"${cron_file}.lock" || return 1
    flock -x 201 || return 1
    if [ -e "${cron_file}.update-disabled" ] && [ "${UPDATE_CRON_OWNER:-}" != "$$" ]; then
        return 1
    fi

    cron_tmp=$(mktemp "${cron_file}.XXXXXX") || return 1
    trap 'rm -f -- "$cron_tmp"' EXIT
    if [ -f "$cron_file" ]; then
        grep -vF -- "$match" "$cron_file" > "$cron_tmp" || {
            cron_status=$?
            [ "$cron_status" -eq 1 ] || return 1
        }
    fi
    if [ -n "$line" ]; then
        printf '%s\n' "$line" >> "$cron_tmp" || return 1
    fi
    if [ -s "$cron_tmp" ]; then
        chmod 644 "$cron_tmp" && chown root:root "$cron_tmp" || return 1
        mv -fT -- "$cron_tmp" "$cron_file" || return 1
    else
        rm -f -- "$cron_file" || return 1
    fi
)

# Monthly is the floor, not a recommendation: it exists so an untouched
# system still has a recent copy. Run it by hand before any change.
register_cron() {
    # Deploy self first: the cron entry must point at a path that exists,
    # whether this ran from the repo or from its final location.
    local script_path
    script_path="$(readlink -f "$0")"
    if [ "$script_path" != "$installed_path" ]; then
        if ! mkdir -p "$(dirname "$installed_path")"; then
            log "ERROR: cannot create $(dirname "$installed_path") -abort"
            exit 1
        fi
        install -m 644 -o root -g root "$(dirname "$script_path")/uhmenv.sh" "$(dirname "$installed_path")/uhmenv.sh" \
            || { log "ERROR: cannot deploy uhmenv.sh -abort"; exit 1; }
        cmp -s -- "$(dirname "$script_path")/uhmenv.sh" "$(dirname "$installed_path")/uhmenv.sh" \
            || { log "ERROR: src and dst do not match: uhmenv.sh -abort"; exit 1; }
        install -m 750 -o root -g root "$script_path" "$installed_path" \
            || { log "ERROR: cannot deploy $(basename "$installed_path") -abort"; exit 1; }
        cmp -s -- "$script_path" "$installed_path" \
            || { log "ERROR: src and dst do not match: $(basename "$installed_path") -abort"; exit 1; }
        log "INFO: deployed to $installed_path"
    fi

    cron_d_set "$installed_path" "@monthly root $installed_path" || { log "ERROR: cannot write project cron -abort"; return 1; }
    log "INFO: uhmbk backup cron registered, runs @monthly"
}

deregister_cron() {
    cron_d_set "$installed_path" "" || { log "ERROR: cannot write project cron -abort"; return 1; }
    log "INFO: uhmbk backup cron removed, archives kept"
}

# Keep only the last 3 backups. --restore calls it at the end, so a failed
# restore never loses the chosen backup.
prune_backups() {
    if [[ "$(readlink -m -- "$backup_dir")" != "$backup_dir" ]]; then
        log "ERROR: BACKUP_DIR must be $backup_dir -abort"
        exit 1
    fi
    backup_pattern=".*/uhmbk_[0-9]{8}_[0-9]{6}[.]zip"
    retention_ok=1
    find "$backup_dir" -mindepth 1 -maxdepth 1 -regextype posix-extended \
        \( ! -type f -o ! -regex "$backup_pattern" \) -exec rm -rf -- {} + || retention_ok=0
    find "$backup_dir" -mindepth 1 -maxdepth 1 -regextype posix-extended \
        -type f -regex "$backup_pattern" -print0 |
        sort -z | head -z -n -3 | xargs -0 -r rm -f -- || retention_ok=0
    (( retention_ok )) || log "WARNING: backup retention incomplete -alert"
}

do_backup() {
    if ! install -d -m 700 -o root -g root "$backup_dir"; then
        log "ERROR: cannot create BACKUP_DIR from $(basename "$uhm_env") -abort"
        exit 1
    fi

    # Project files and relevant system configuration are listed explicitly
    # so the project state can be restored.
    backup_list=()
    for backup_item in \
        /etc/uhm \
        /etc/systemd/system/uhmd.service \
        /etc/systemd/system/uhmalert.service \
        /etc/apache2/sites-available/uhmweb.conf \
        /etc/apache2/ports.conf \
        /etc/sudoers.d/uhmweb \
        /etc/logrotate.d/uhm \
        /etc/cron.d/uhm \
        /var/www/uhm
    do
        if [ -e "$backup_item" ]; then
            backup_list+=("$backup_item")
        else
            log "INFO: $backup_item not found"
        fi
    done

    if (( ${#backup_list[@]} == 0 )); then
        log "ERROR: cannot find UHM installation paths -abort"
        exit 1
    fi

    # Build under a .part name so zip always starts from nothing, and so a failed
    # run can only ever delete its own work. The archive takes its final name once
    # zip has succeeded, which also keeps the retention glob from seeing a partial.
    while [[ -e "$backup_zip" || -L "$backup_zip" \
          || -e "${backup_zip}.part" || -L "${backup_zip}.part" ]]; do
        sleep 1
        backup_zip="${backup_dir}/uhmbk_$(date +%Y%m%d_%H%M%S).zip"
    done
    backup_part="${backup_zip}.part"
    trap 'rm -f -- "$backup_part"; log "ERROR: backup interrupted -abort"; exit 130' INT
    if (
        umask 077
        if [[ -t 2 ]] && zip_output=$(mktemp); then
            printf 'Compressing' >&2
            # fd 200 is closed here so the orphan sleep cannot keep the lock after the script exits
            while sleep 1; do printf '.' >&2; done 200>&- &
            progress_pid=$!
            trap '
                kill "$progress_pid" 2>/dev/null || true
                wait "$progress_pid" 2>/dev/null || true
                printf "\n" >&2
                cat -- "$zip_output" >&2
                rm -f -- "$zip_output"
            ' EXIT
            zip -MM -r -q -y "$backup_part" "${backup_list[@]}" >"$zip_output" 2>&1
        else
            zip -MM -r -q -y "$backup_part" "${backup_list[@]}"
        fi
    ); then
        trap - INT
        chmod 600 "$backup_part"
        if ! mv -fT -- "$backup_part" "$backup_zip"; then
            rm -f "$backup_part"
            log "ERROR: cannot rename to $(basename "$backup_zip") -abort"
            exit 1
        fi
        log "INFO: backup written to $(basename "$backup_zip")"
    else
        zip_status=$?
        trap - INT
        rm -f "$backup_part"
        log "ERROR: zip failed ($zip_status): $(basename "$backup_zip") -abort"
        exit 1
    fi
}

# Restore one backup chosen from the list. A new backup is made first.
do_restore() {
    local copies=() entries=() copy_name stamp choice confirm entry copy_index stage
    local allowed restore_item unit web_installed=0

    if [[ ! -t 0 ]]; then
        log "ERROR: restore needs an interactive terminal -abort"
        exit 1
    fi
    if [ ! -f /etc/uhm/core/uhmd.sh ]; then
        log "ERROR: uhm is not installed; run uhmsetup.sh first -abort"
        exit 1
    fi
    [ -d /var/www/uhm ] && web_installed=1
    # The installer lock: an update in progress also pauses the cron
    (umask 077; : >> /var/lock/uhmsetup.lock)
    exec 204>>/var/lock/uhmsetup.lock
    if ! flock -n 204; then
        log "ERROR: uhmsetup.sh is running; try again later -abort"
        exit 1
    fi
    mapfile -t copies < <(find "$backup_dir" -mindepth 1 -maxdepth 1 -type f -regextype posix-extended \
        -regex '.*/uhmbk_[0-9]{8}_[0-9]{6}[.]zip' 2>/dev/null | sort -r)
    if (( ${#copies[@]} == 0 )); then
        log "ERROR: no backups found in $backup_dir -abort"
        exit 1
    fi

    echo ""
    echo "==== UHM Restore ===="
    for copy_index in "${!copies[@]}"; do
        copy_name="$(basename "${copies[$copy_index]}")"
        echo "$((copy_index + 1))) ${copy_name:6:4}-${copy_name:10:2}-${copy_name:12:2} ${copy_name:15:2}:${copy_name:17:2}:${copy_name:19:2}"
    done
    while true; do
        read -r -p "Select backup [Enter cancels]: " choice || {
            log "ERROR: cannot read backup selection -abort"
            exit 1
        }
        if [ -z "$choice" ]; then
            log "INFO: restore cancelled"
            return 0
        fi
        if [[ "$choice" =~ $UH_UINT ]] && (( ${#choice} <= 3 )) && (( choice >= 1 && choice <= ${#copies[@]} )); then
            break
        fi
        log "INFO: invalid backup selection -retry"
    done
    copy_name="$(basename "${copies[choice - 1]}")"
    stamp="${copy_name:6:4}-${copy_name:10:2}-${copy_name:12:2} ${copy_name:15:2}:${copy_name:17:2}:${copy_name:19:2}"

    # Work on a copy: the new backup can remove the oldest one by retention
    restore_tmp="$(mktemp -d /var/tmp/uhmbk-restore.XXXXXX)" || {
        log "ERROR: cannot create the restore folder -abort"
        exit 1
    }
    trap 'rm -rf -- "$restore_tmp"' EXIT
    stage="${restore_tmp}/stage"
    if ! cp -- "${copies[choice - 1]}" "${restore_tmp}/copy.zip"; then
        log "ERROR: cannot copy $copy_name -abort"
        exit 1
    fi
    if ! unzip -tq "${restore_tmp}/copy.zip" >/dev/null 2>&1; then
        log "ERROR: backup $copy_name is damaged -abort"
        exit 1
    fi
    # Entries a backup may hold; anything else stops the restore
    allowed='^(etc/uhm/.*|etc/systemd/system/(uhmd|uhmalert)\.service|etc/(sudoers\.d/uhmweb|logrotate\.d/uhm|cron\.d/uhm)|etc/apache2/(sites-available/uhmweb|ports)\.conf|var/www/uhm/.*)$'
    mapfile -t entries < <(unzip -Z1 "${restore_tmp}/copy.zip")
    for entry in "${entries[@]}"; do
        if [[ "$entry" =~ (^|/)\.\.(/|$) ]] || ! [[ "$entry" =~ $allowed ]]; then
            log "ERROR: [1/2] unexpected entry in backup: $entry"
            log "ERROR: [2/2] the restore was not started -abort"
            exit 1
        fi
    done
    if ! (umask 022; unzip -X -K -q "${restore_tmp}/copy.zip" -d "$stage"); then
        log "ERROR: cannot extract $copy_name -abort"
        exit 1
    fi
    if [ ! -f "${stage}${uhm_env}" ]; then
        log "ERROR: uhm.env missing from backup -abort"
        exit 1
    fi
    # With another BACKUP_DIR the next backups and updates would abort
    if ! (
        unset BACKUP_DIR
        load_uhm_env "${stage}${uhm_env}" 'BACKUP_DIR' line
        [ "${BACKUP_DIR:-}" = "$backup_dir" ]
    ) >/dev/null 2>&1; then
        log "ERROR: [1/2] invalid uhm.env in the backup"
        log "ERROR: [2/2] the restore was not started -abort"
        exit 1
    fi
    if ! (
        load_uhm_env "${stage}${uhm_env}" 'WAN_IFACE' line
        ip link show dev "$WAN_IFACE"
    ) >/dev/null 2>&1; then
        log "ERROR: [1/2] the WAN interface of the backup is not here"
        log "ERROR: [2/2] the restore was not started -abort"
        exit 1
    fi
    # A wrong file in sudoers.d disables sudo in the whole system
    if (( web_installed )) && [ -e "${stage}/etc/sudoers.d/uhmweb" ] \
       && ! visudo -cqf "${stage}/etc/sudoers.d/uhmweb" >/dev/null 2>&1; then
        log "ERROR: [1/2] invalid sudo rule in the backup: uhmweb"
        log "ERROR: [2/2] the restore was not started -abort"
        exit 1
    fi
    # Not restored: the live hotspot lists. uhmd keeps them up to date, and an
    # old grace list would block its devices at once
    # find does not follow links: a linked folder in the backup is never emptied
    find "$stage" \( -path "${stage}/etc/uhm/acl" -o -path "${stage}/etc/uhm/acl/*" \) -delete
    find "$stage" -path "${stage}${installed_path}" -delete

    echo ""
    echo "This replaces the UHM configuration and code, its firewall and its web"
    echo "panel with the backup of $stamp."
    echo "The UniFi address, user and password return to those of that date."
    echo "Current hotspot lists are kept. UHM stops for a few seconds."
    echo "A new backup is made first."
    read -r -p "Type RESTORE to continue: " confirm || {
        log "ERROR: cannot read confirmation -abort"
        exit 1
    }
    if [ "$confirm" != "RESTORE" ]; then
        log "INFO: restore cancelled"
        return 0
    fi

    do_backup

    # The same locks that uhmd, uhmreload.sh and uhmleases.sh use
    (umask 077; : >> /var/lock/uhmreload.lock; : >> /var/lock/uhmd-cycle.lock)
    exec 202>/var/lock/uhmreload.lock 203>/var/lock/uhmd-cycle.lock
    if ! flock -w 10 202 || ! flock -w 10 203; then
        log "ERROR: uhm is reloading; try again later -abort"
        exit 1
    fi
    for unit in uhmd.service uhmalert.service; do
        [ -e "/etc/systemd/system/$unit" ] || continue
        if ! systemctl stop "$unit" || systemctl is-active --quiet "$unit"; then
            log "ERROR: cannot stop $unit -abort"
            exit 1
        fi
    done

    # Not restored: ports.conf, shared with other software
    for restore_item in \
        /etc/uhm \
        /etc/systemd/system/uhmd.service \
        /etc/systemd/system/uhmalert.service \
        /etc/logrotate.d/uhm \
        /etc/cron.d/uhm \
        /etc/sudoers.d/uhmweb \
        /etc/apache2/sites-available/uhmweb.conf \
        /var/www/uhm
    do
        [ -e "${stage}${restore_item}" ] || continue
        case "$restore_item" in
            */uhmalert.service)
                if [ ! -e "$restore_item" ]; then
                    log "INFO: uhmalert not installed, skipped"
                    continue
                fi
                ;;
            */uhmweb|*/uhmweb.conf|/var/www/uhm)
                if (( ! web_installed )); then
                    [ "$restore_item" != /var/www/uhm ] || log "INFO: web panel not installed, skipped"
                    continue
                fi
                ;;
        esac
        if ! cp -a --remove-destination -T -- "${stage}${restore_item}" "$restore_item"; then
            log "ERROR: [1/2] cannot restore $(basename "$restore_item")"
            log "ERROR: [2/2] uhmd is stopped; run --restore again -abort"
            exit 1
        fi
    done

    # A failed update leaves apache2 stopped
    if [ -e /etc/cron.d/uhm.update-disabled ] && (( web_installed )) && systemctl is-enabled --quiet apache2; then
        systemctl start apache2 || log "WARNING: cannot start apache2 -alert"
    fi
    # A failed update leaves the project cron paused; the restored one replaces it
    if [ -e "${stage}/etc/cron.d/uhm" ]; then
        rm -f -- /etc/cron.d/uhm.update-disabled || log "WARNING: cannot clear paused cron -alert"
    fi
    systemctl daemon-reload || log "WARNING: cannot reload systemd units -alert"
    exec 202>&- 203>&-
    systemctl reset-failed uhmd uhmalert 2>/dev/null || true
    if systemctl is-enabled --quiet uhmd.service; then
        systemctl restart uhmd.service || true
        sleep 3
        if ! systemctl is-active --quiet uhmd.service; then
            log "ERROR: [1/2] uhmd does not start with this backup"
            log "ERROR: [2/2] run --restore with a known good backup -abort"
            exit 1
        fi
    fi
    # uhmalert is optional: its failure does not stop the project
    if systemctl is-enabled --quiet uhmalert.service 2>/dev/null; then
        systemctl restart uhmalert.service || true
        sleep 3
        systemctl is-active --quiet uhmalert.service \
            || log "WARNING: uhmalert does not start; install it again -alert"
    fi
    if (( web_installed )) && systemctl is-active --quiet apache2; then
        systemctl reload apache2 || log "WARNING: cannot reload apache2 -alert"
    fi
    prune_backups
    log "INFO: restored the backup of $stamp"
}

# ------------------------------------------------------------------------------
# ENV
# ------------------------------------------------------------------------------

# PERMS
# Owner and mode of every .env this script reads
env_specs=("$uhm_env root:root 600")
# --restore must work when this file is missing or damaged
if [ "${1:-}" = "--restore" ]; then env_specs=(); fi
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
# Load the shared reader and select BACKUP_DIR
if ! source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/uhmenv.sh" 2>/dev/null; then
    log "ERROR: cannot load uhmenv.sh -abort"
    exit 1
fi
env_keys='BACKUP_DIR'
unset BACKUP_DIR
# LOAD
# Use the fixed restore directory or read BACKUP_DIR from the environment file
if [ "${1:-}" = "--restore" ]; then
    BACKUP_DIR="/etc/bak/uhm"
else
    load_uhm_env "$uhm_env" "$env_keys" || { log "ERROR: cannot load uhm.env -abort"; exit 1; }
fi

# KEY CHECK
# Check that BACKUP_DIR resolves to the expected directory
backup_dir="/etc/bak/uhm"
if [[ "${BACKUP_DIR:-}" != "$backup_dir" ]] \
   || [[ "$(readlink -m -- "$backup_dir")" != "$backup_dir" ]]; then
    log "ERROR: BACKUP_DIR must be $backup_dir -abort"
    exit 1
fi
backup_zip="${backup_dir}/uhmbk_$(date +%Y%m%d_%H%M%S).zip"

# ------------------------------------------------------------------------------
# ACTIONS
# ------------------------------------------------------------------------------

case "${1:-}" in
    --install)
        log "INFO: uhmbk start..."
        register_cron || exit 1
        log "INFO: uhmbk done"
        exit 0
        ;;
    --uninstall)
        log "INFO: uhmbk start..."
        deregister_cron || exit 1
        log "INFO: uhmbk done"
        exit 0
        ;;
    --restore)
        log "INFO: uhmbk start..."
        do_restore
        log "INFO: uhmbk done"
        exit 0
        ;;
    "")
        log "INFO: uhmbk start..."
        ;;
    *)
        log "ERROR: invalid option -abort"
        echo "Usage: $(basename "$0") [--install|--uninstall|--restore]"
        echo "Without arguments: create a backup"
        exit 1
        ;;
esac

# ------------------------------------------------------------------------------
# BACKUP
# ------------------------------------------------------------------------------

do_backup
prune_backups

# ------------------------------------------------------------------------------
# END
# ------------------------------------------------------------------------------

log "INFO: uhmbk done"
