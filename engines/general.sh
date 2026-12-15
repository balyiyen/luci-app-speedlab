#!/bin/sh
# SPDX-License-Identifier: MIT
# SpeedLab engine: general line test (Cloudflare speed endpoints).
#
# This is the "does the line itself work" test: 25 MB download, 5 MB upload
# and a small latency probe. It does not pretend to be Ookla's result.

LC_ALL=C
export LC_ALL

UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126 Safari/537.36"
DL_BYTES=25000000
UL_BYTES=5242880
UL_MIN_OK=4980736
MAX_DL=60
MAX_UL=75

say() { printf '%s=%s\n' "$1" "$2"; }
fail() { say ok 0; say err "$1"; exit 1; }
mbps() { awk -v s="$1" -v t="$2" 'BEGIN { if (s > 0 && t > 0) printf "%.1f", s * 8 / t / 1000000 }'; }

say site general
say started "$(date +%s)"

# --- latency: three tiny requests, take the best TCP connect time
BEST=""
i=1
while [ "$i" -le 3 ]; do
    T=$(curl -4 -o /dev/null -s -A "$UA" --connect-timeout 8 --max-time 10 \
        -w "%{time_connect}" "https://speed.cloudflare.com/__down?bytes=0" 2>/dev/null)
    if [ -n "$T" ]; then
        if [ -z "$BEST" ]; then
            BEST=$T
        else
            BEST=$(awk -v a="$BEST" -v b="$T" 'BEGIN { print (b < a) ? b : a }')
        fi
    fi
    i=$((i + 1))
done

[ -n "$BEST" ] || fail "Cloudflare latency probe failed"
say ping "$(awk -v t="$BEST" 'BEGIN { printf "%.1f", t * 1000 }')"

# --- download
# No -s on the throughput transfers: curl's progress meter written to stderr
# is what the LuCI gauge reads as the live speed while the test runs.
R=$(curl -4 -o /dev/null -L -A "$UA" \
    --connect-timeout 10 --max-time "$MAX_DL" \
    -w "%{http_code} %{time_starttransfer} %{time_total} %{size_download}" \
    "https://speed.cloudflare.com/__down?bytes=$DL_BYTES")

set -- $R
[ $# -ge 4 ] || fail "Cloudflare download could not be measured"
[ "$4" -gt 0 ] 2>/dev/null || fail "Cloudflare download failed"

say dl_http "$1"
say dl_ttfb "$2"
say dl_total "$3"
say dl_size "$4"
[ "$4" -lt 2097152 ] 2>/dev/null && say dl_small 1 || say dl_small 0
say dl_mbps "$(mbps "$4" "$(awk -v t="$3" -v f="$2" 'BEGIN { d = t - f; if (d < 0.05) d = t; print d }')")"

# --- upload
R=$(head -c "$UL_BYTES" /dev/zero | curl -4 -o /dev/null -X POST \
    --data-binary @- -H "Content-Type: application/octet-stream" -A "$UA" \
    --connect-timeout 10 --max-time "$MAX_UL" \
    -w "%{http_code} %{time_pretransfer} %{time_total} %{speed_upload} %{size_upload}" \
    "https://speed.cloudflare.com/__up")

set -- $R
[ $# -ge 5 ] || set -- 000 0 0 0 0
say ul_http "$1"
say ul_total "$3"
say ul_sent "$5"

if [ "$5" -ge "$UL_MIN_OK" ] 2>/dev/null; then
    say ul_ok 1
    say ul_mbps "$(mbps "$5" "$(awk -v t="$3" -v f="$2" 'BEGIN { d = t - f; if (d < 0.05) d = t; print d }')")"
else
    say ul_ok 0
fi
say ul_tries 1

say ok 1
exit 0
