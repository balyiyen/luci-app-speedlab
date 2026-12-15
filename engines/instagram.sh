#!/bin/sh
# SPDX-License-Identifier: MIT
# SpeedLab engine: Instagram (largest static asset on Instagram's own CDN
# plus a POST to instagram.com's own endpoint for the upload leg).
#
# The exact asset name changes with every deploy, so the homepage is scanned
# and the biggest candidate is picked.

LC_ALL=C
export LC_ALL

UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126 Safari/537.36"
UL_BYTES=5242880
UL_MIN_OK=4980736
MAX_DL=30
MAX_UL=75

TMPD="/tmp/speedlab/tmp.$$"
mkdir -p "$TMPD" || exit 1
trap 'rm -rf "$TMPD"' EXIT INT TERM

say() { printf '%s=%s\n' "$1" "$2"; }
fail() { say ok 0; say err "$1"; exit 1; }
mbps() { awk -v s="$1" -v t="$2" 'BEGIN { if (s > 0 && t > 0) printf "%.1f", s * 8 / t / 1000000 }'; }

say site instagram
say started "$(date +%s)"

page="$TMPD/page.html"
curl -4 -sL --connect-timeout 10 --max-time 15 -A "$UA" \
    "https://www.instagram.com/" -o "$page" 2>/dev/null

grep -oE 'https://static\.cdninstagram\.com/rsrc\.php/[^"\\ ]+\.js' "$page" 2>/dev/null \
    | sort -u | head -12 > "$TMPD/urls.txt"

BEST=""
BESTL=0
while read -r U; do
    [ -z "$U" ] && continue
    L=$(curl -4 -sI -L --connect-timeout 6 --max-time 6 -A "$UA" "$U" 2>/dev/null \
        | tr -d '\r' | awk 'tolower($1) == "content-length:" { print $2; exit }')
    [ -z "$L" ] && L=0
    if [ "$L" -gt "$BESTL" ] 2>/dev/null; then
        BESTL=$L
        BEST=$U
    fi
done < "$TMPD/urls.txt"

[ -n "$BEST" ] || fail "Instagram CDN asset not found"

# No -s on the throughput transfers: curl's progress meter on stderr feeds the
# live gauge in LuCI.
R=$(curl -4 -o /dev/null -L -A "$UA" \
    --connect-timeout 10 --max-time "$MAX_DL" --max-filesize 15728640 \
    -w "%{http_code} %{time_starttransfer} %{time_total} %{size_download}" "$BEST")

set -- $R
[ $# -ge 4 ] || fail "Instagram download could not be measured"
[ "$4" -gt 0 ] 2>/dev/null || fail "Instagram download failed"

say dl_http "$1"
say dl_ttfb "$2"
say dl_total "$3"
say dl_size "$4"
[ "$4" -lt 1048576 ] 2>/dev/null && say dl_small 1 || say dl_small 0
say dl_mbps "$(mbps "$4" "$(awk -v t="$3" -v f="$2" 'BEGIN { d = t - f; if (d < 0.05) d = t; print d }')")"

R=$(head -c "$UL_BYTES" /dev/zero | curl -4 -o /dev/null -X POST \
    --data-binary @- -H "Content-Type: application/json" -A "$UA" \
    --connect-timeout 10 --max-time "$MAX_UL" \
    -w "%{http_code} %{time_pretransfer} %{time_total} %{speed_upload} %{size_upload}" \
    "https://www.instagram.com/api/v1/web/accounts/edit/")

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
