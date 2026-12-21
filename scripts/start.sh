#!/bin/bash
source /home/steam/server/functions.sh

cd $SERVER_DIR || exit

content_dir="steamapps/workshop/content/221100"
  
args=(
  -config=serverDZ.cfg
  -port="${PORT:-2302}"
  -BEpath="${SERVER_DIR}/battleye"
  -profiles=server-logs
  -dologs
  -adminlog
  -netlog
)

if [[ -n "${MODS:-}" ]]; then
    args+=(-mod="${content_dir}/${MODS//;/;${content_dir}/}")
fi

if [[ -n "${SERVER_MODS}" ]]; then
    args+=(-serverMod="${content_dir}/${SERVER_MODS//;/;${content_dir}/}")
fi

if [[ -n "${EXTRA_ARGS}" ]]; then
    read -ra extra <<< "$EXTRA_ARGS";
    args+=("${extra[@]}")
fi

LogAction "Starting server with args ${args[*]}"
$SERVER_DIR/DayZServer "${args[@]}"