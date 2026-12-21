#!/bin/bash
source /home/steam/server/functions.sh

check_server_folder_permissions

pre_setup_directories

cat /branding

backup_saves

install_or_update_server

do_mod_download

sync_mod_keys

delete_aging_error_logs

set_configs

write_be_cfg

term_handler() {
    kill -SIGTERM "$(pidof DayZServer)"

    tail --pid="$killpid" -f 2>/dev/null
}

trap 'term_handler' SIGTERM

/home/steam/server/start.sh &

killpid="$!"
wait "$killpid"