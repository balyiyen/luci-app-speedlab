#!/bin/sh
# SPDX-License-Identifier: MIT
# SpeedLab engine: Ookla Speedtest CLI, only if the user installed it.
#
# Ookla's binary is proprietary and may not be redistributed, so SpeedLab
# never ships it. The LuCI page can download the official build from
# install.speedtest.net on request; this engine just uses whatever
# /usr/bin/speedtest is present.

LC_ALL=C
export LC_ALL

say() { printf '%s=%s\n' "$1" "$2"; }
fail() { say ok 0; say err "$1"; exit 1; }

say site ookla
say started "$(date +%s)"

# The CLI keeps its settings under $HOME and aborts when HOME is unset, which
# is exactly how LuCI/uhttpd starts the engine. Give it a writable directory.
[ -n "$HOME" ] || HOME="/tmp/speedlab/ookla-home"
mkdir -p "$HOME" 2>/dev/null
export HOME

if ! command -v speedtest >/dev/null 2>&1; then
    fail "Ookla CLI not installed. Install it from https://www.speedtest.net/apps/cli and retry."
fi

J=$(speedtest -f json --accept-license --accept-gdpr 2>/dev/null | tr -d '\r')
[ -n "$J" ] || fail "Ookla CLI produced no output (licence not accepted?)"

P=$(printf '%s' "$J" | awk '
    BEGIN { mode = "" }
    /"ping"[ ]*:/          { mode = "ping" }
    /"download"[ ]*:/      { mode = "dl" }
    /"upload"[ ]*:/        { mode = "ul" }
    /"latency"[ ]*:/ && mode == "ping" {
        line = $0; gsub(/[^0-9.]/, "", line); print line; exit
    }')

D=$(printf '%s' "$J" | awk '
    BEGIN { mode = ""; n = 0 }
    /"download"[ ]*:/ { mode = "dl" }
    /"upload"[ ]*:/   { mode = "ul" }
    /"bandwidth"[ ]*:/ {
        line = $0; gsub(/[^0-9]/, "", line)
        if (line == "") next
        if (mode == "dl") { dl = line; n++ }
        if (mode == "ul") { ul = line; n++ }
    }
    /"server"[ ]*:/   { mode = "server" }
    END { printf "%s %s", (dl == "" ? 0 : dl), (ul == "" ? 0 : ul) }')

set -- $D
DL=$1
UL=$2

[ "$DL" -gt 0 ] 2>/dev/null || fail "Ookla report has no download figure"

# Ookla reports bytes/second in "bandwidth".
say server "$(printf '%s' "$J" | awk '/"name"[ ]*:/ { line = $0; gsub(/^[^:]*:[ ]*"|",?$/, "", line); print line; exit }')"
say ping "${P:-0}"
say dl_mbps "$(awk -v b="$DL" 'BEGIN { printf "%.1f", b * 8 / 1000000 }')"
say dl_size 0
say dl_http 200
say dl_small 0

if [ "$UL" -gt 0 ] 2>/dev/null; then
    say ul_ok 1
    say ul_mbps "$(awk -v b="$UL" 'BEGIN { printf "%.1f", b * 8 / 1000000 }')"
    say ul_sent 0
else
    say ul_ok 0
fi
say ul_tries 1

say ok 1
exit 0
