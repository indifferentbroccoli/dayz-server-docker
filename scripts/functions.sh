#!/bin/bash

LogInfo()    { printf '%s\n' "$1"; }
LogWarn()    { printf '\033[1;33m%s\033[0m\n' "$1"; }
LogError()   { printf '\033[1;31m%s\033[0m\n' "$1"; }
LogSuccess() { printf '\033[1;32m%s\033[0m\n' "$1"; }
LogAction()  { printf '\033[1;36m==== %s ====\033[0m\n' "$1"; }

check_server_folder_permissions() {
    if [ -n "$(find /dayz ! -writable -print -quit 2>/dev/null)" ]; then
        LogError "Folder data is not writable by user $(id -u):$(id -g)"
        LogError "Give the folder you mounted to that user, e.g. sudo chown -R $(id -u):$(id -g) ./data"
        exit 1
    fi
}

pre_setup_directories() {
    mkdir -p $WORKSHOP_DIR $SERVER_DIR $BACKUPS_DIR
    rm -rf /home/steam/Steam
    ln -s $WORKSHOP_DIR /home/steam/Steam
}

is_server_installed() {
    [ -f "$SERVER_DIR/DayZServer" ]
}

is_update_on_start() {
    [ "${UPDATE_ON_START:-false}" = "true" ]
}

get_server_app_id() {
    case "${STEAM_BRANCH:-stable}" in
        stable)       echo 223350 ;;
        experimental) echo 1042420 ;;
        *) LogError "Unknown STEAM_BRANCH '${STEAM_BRANCH}'" >&2; return 1 ;;
    esac
}

add_steam_login_args() {
    local -n out="$1"
    local mode="${STEAM_LOGIN_MODE:-interactive}"

    case "$mode" in
        interactive)
            [ -n "${STEAM_USER:-}" ] || { LogError "Steam user not provided, this is necessary to download the files."; exit 1; }
            out+=(+login "$STEAM_USER")
            [[ -t 0 ]] || LogWarn "Interactive login with no terminal attached. This only works if a saved token exists."
            ;;
        automated)
            [ -n "${STEAM_USER:-}" ] || { LogError "STEAM_LOGIN_MODE=automated requires STEAM_USER"; exit 1; }
            [[ -n "${STEAM_PASSWORD:-}" ]] || { LogError "STEAM_LOGIN_MODE=automated requires STEAM_PASSWORD"; exit 1; }
            out+=(+@NoPromptForPassword 1 +login "$STEAM_USER" "$STEAM_PASSWORD")
            ;;
        *)
            LogError "Unknown STEAM_LOGIN_MODE '${mode}'. Use interactive or automated."
            exit 1
            ;;
    esac
}

do_install_server() {
    LogAction "Installing server"

    local steamcmd_settings=(
        +@sSteamCmdForcePlatformType linux
        +@ShutdownOnFailedCommand 1
        +force_install_dir "${SERVER_DIR}"
    )

    #Do not log args past this point to prevent secrets in log files.
    local login_info=()
    add_steam_login_args login_info

    local app_info=(
        +app_update "$(get_server_app_id)" validate
        +quit
    )

    LogInfo "SteamCMD Args: ${steamcmd_settings[*]} +login <redacted> ${app_info[*]}"

    if ! /opt/steamcmd/steamcmd.sh "${steamcmd_settings[@]}" "${login_info[@]}" "${app_info[@]}"; then
        LogError "Server install failed"
        return 1
    fi

    LogSuccess "Server installed"
}

install_or_update_server() {
    if is_update_on_start || ! is_server_installed; then
        if ! do_install_server; then
            is_server_installed || exit 1
            LogWarn "Update failed, starting the installed version"
        fi
    else
        LogWarn "UPDATE_ON_START is false, skipping server update"
    fi
}

do_mod_download() {
    local ids=()
    read -ra ids <<< "${MODS//[;]/ } ${SERVER_MODS//[;]/ }"

    local workshop_content_dir="$SERVER_DIR/steamapps/workshop/content/221100"

    LogAction "SteamCMD: Downloading mods: ${ids[*]}"

    if (( ${#ids[@]} == 0 )); then
        LogInfo "SteamCMD: No mods configured"
    else
        local steamcmd_settings=(
            +@sSteamCmdForcePlatformType linux
            +@ShutdownOnFailedCommand 1
            +force_install_dir "$SERVER_DIR"
        )

        local login_info=()
        add_steam_login_args login_info

        local workshop_items=()
        for id in "${ids[@]}"; do workshop_items+=(+workshop_download_item 221100 "$id" validate); done

        /opt/steamcmd/steamcmd.sh "${steamcmd_settings[@]}" "${login_info[@]}" "${workshop_items[@]}" +quit || LogError "SteamCMD: Workshop mod download failed."

        for id in "${ids[@]}"; do
            [ -d "$workshop_content_dir/$id" ] || LogError "SteamCMD: Mod $id failed to download"
        done
    fi

    local id dir
    for dir in "$workshop_content_dir"/*/; do
        [[ -d "$dir" ]] || continue
        id="$(basename "$dir")"
        [[ " ${ids[*]} " == *" $id "* ]] && continue
        LogInfo "SteamCMD: Removing unlisted mod $id"
        rm -rf -- "$dir"
    done
}

sync_mod_keys() {
    LogAction "Linking mod keys."
    local server_keys="${SERVER_DIR}/keys"
    local workshop="${SERVER_DIR}/steamapps/workshop/content/221100"

    local ids=()
    read -ra ids <<< "${MODS//[;]/ } ${SERVER_MODS//[;]/ }"

    find "$server_keys" -type l -delete

    for id in "${ids[@]}"; do
        while IFS= read -r -d '' key; do
            LogInfo "Linking key $(basename "$key") -> $server_keys"
            ln -sf "$key" "$server_keys/"
        done < <(find "$workshop/$id" -type f -iname '*.bikey' -print0)
    done
}

delete_aging_error_logs() {
    #SMAA error logs in server root, deleting after 3 days so they don't pile up.
    find "${SERVER_DIR}" -maxdepth 1 -type f -name 'error_*.log' -mtime +3 -delete
}

backup_saves() {
    LogAction "Backing up all saves"
    local storage_dirs
    local cur_date; cur_date="$(date +%Y-%m-%d_%H-%M-%S)"
    local archive="${BACKUPS_DIR}/backup_${cur_date}.tar.gz"

    mapfile -d '' storage_dirs < <(cd "$SERVER_DIR" && find mpmissions -type d -name 'storage_*' -prune -print0 2>/dev/null)

    if (( ${#storage_dirs[@]} == 0 )); then
        LogInfo "No saves found yet, skipping backup"
        return 0
    fi

    if ! tar -C "$SERVER_DIR" -czf "$archive" "${storage_dirs[@]}"; then
        LogError "Backup failed"
        rm -f "$archive"
        return 1
    fi

    LogInfo "Saves backed up to $archive"

    local backup_count=${BACKUPS_TO_KEEP:-2}
    ls -1t "$BACKUPS_DIR"/backup_*.tar.gz 2>/dev/null \
        | tail -n +$((backup_count + 1)) | xargs -r rm -f
}

config_update() {
    local key=$1
    local value_type="$2"
    local value=$3
    local config_file=$4

    if [[ $value_type = "string" ]]; then
        sed -i -E "s|^[[:space:]]*${key}[[:space:]]*=.*|${key} = \"${value}\";|" "$SERVER_DIR/$config_file"
    else
        sed -i -E "s|^[[:space:]]*${key}[[:space:]]*=.*|${key} = ${value};|" "$SERVER_DIR/$config_file"
    fi
}

set_configs() {
    [[ ! -f "${SERVER_DIR}/serverDZ.cfg" ]] && { LogWarn "serverDZ.cfg is not available."; return 0; }
    LogAction "Updating Configurations from .env"
    [[ -v SERVER_NAME ]] && config_update hostname string "$SERVER_NAME" serverDZ.cfg
    [[ -v SERVER_PASSWORD ]] && config_update password string "$SERVER_PASSWORD" serverDZ.cfg
    [[ -v SERVER_ADMIN_PASSWORD ]] && config_update passwordAdmin string "$SERVER_ADMIN_PASSWORD" serverDZ.cfg
    [[ -v MAX_PLAYERS ]] && config_update maxPlayers int $MAX_PLAYERS serverDZ.cfg
    [[ -v MISSION_TEMPLATE ]] && config_update template string "$MISSION_TEMPLATE" serverDZ.cfg
}

write_be_cfg() {
    local be_dir="${SERVER_DIR}/battleye"

    rm -f "$be_dir"/beserver_x64_active_*.cfg

    if [[ "${ENABLE_BATTLEYE:-false}" != "true" ]]; then
        rm -f "$be_dir/beserver_x64.cfg"
        LogInfo "BattlEye RCon disabled"
        return 0
    fi

    if [[ -z "${RCON_PASSWORD:-}" ]]; then
        rm -f "$be_dir/beserver_x64.cfg"
        LogWarn "ENABLE_BATTLEYE=true but RCON_PASSWORD is not set, RCon disabled"
        return 0
    fi

    cat > "$be_dir/beserver_x64.cfg" <<EOF
RConPassword ${RCON_PASSWORD}
RConPort ${RCON_PORT:-2306}
RestrictRCon 0
EOF
    chmod 600 "$be_dir/beserver_x64.cfg"
}