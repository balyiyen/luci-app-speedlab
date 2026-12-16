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

J=$(speedtest -f jsonl --accept-license --accept-gdpr 2>/dev/null | tr -d '\r' | grep '"type":"result"' | tail -n 1)
[ -n "$J" ] || fail "Ookla CLI produced no result (licence not accepted?)"

# The result line is compact JSON on one line, so pull the fields with sed.
jfield() { printf '%s' "$J" | sed -n "$1"; }

P=$(jfield 's/.*"ping":{[^}]*"latency":\([0-9.]*\).*/\1/p')
DL=$(jfield 's/.*"download":{[^}]*"bandwidth":\([0-9]*\).*/\1/p')
UL=$(jfield 's/.*"upload":{[^}]*"bandwidth":\([0-9]*\).*/\1/p')
SRV=$(jfield 's/.*"server":{[^}]*"name":"\([^"]*\)".*/\1/p')

[ "$DL" -gt 0 ] 2>/dev/null || fail "Ookla report has no download figure"

# Ookla reports bytes/second in "bandwidth".
say server "$SRV"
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
