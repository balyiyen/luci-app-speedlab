#!/bin/sh
# SPDX-License-Identifier: MIT
# SpeedLab engine: TikTok (mobile-user-agent homepage -> biggest JS chunk on
# ttwstatic, fetched over 6 parallel connections; upload retried twice because
# TikTok's WAF usually cuts the body around ~200 KB).
#
# Desktop user agents get a 1.4 KB WAF page, so the iPhone UA is required.

LC_ALL=C
export LC_ALL

UAM="Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
UL_BYTES=5242880
UL_MIN_OK=4980736
MAX_UL=75

TMPD="/tmp/speedlab/tmp.$$"
mkdir -p "$TMPD" || exit 1
trap 'rm -rf "$TMPD"' EXIT INT TERM

say() { printf '%s=%s\n' "$1" "$2"; }
fail() { say ok 0; say err "$1"; exit 1; }
mbps() { awk -v s="$1" -v t="$2" 'BEGIN { if (s > 0 && t > 0) printf "%.1f", s * 8 / t / 1000000 }'; }

say site tiktok
say started "$(date +%s)"

page="$TMPD/page.html"
curl -4 -sL --connect-timeout 10 --max-time 15 -A "$UAM" \
    "https://www.tiktok.com/" -o "$page" 2>/dev/null

grep -oE 'https://sf16-website-login[^" ]+\.js' "$page" 2>/dev/null \
    | sort -u | head -40 > "$TMPD/urls.txt"

# HEAD returns no Content-Length on this CDN, so sizes are probed with GET.
set --
n=0
while read -r U; do
    [ -z "$U" ] && continue
    set -- "$@" -o /dev/null "$U"
    n=$((n + 1))
done < "$TMPD/urls.txt"

BEST=""
if [ "$n" -gt 0 ]; then
    BEST=$(curl -4 -s -Z --parallel-max 10 --connect-timeout 8 --max-time 15 -A "$UAM" "$@" \
        -w "%{size_download} %{url_effective}\n" 2>/dev/null | sort -rn | head -1 | awk '{ print $2 }')
fi

[ -n "$BEST" ] || fail "TikTok CDN asset not found"

set --
i=1
while [ "$i" -le 6 ]; do
    set -- "$@" -o /dev/null "$BEST?sl=$i"
    i=$((i + 1))
done

# No -s on the measured transfers: curl's progress meter on stderr feeds the
# live gauge in LuCI. The discovery probe above stays quiet.
RAW=$(curl -4 -Z --parallel-max 6 --connect-timeout 8 --max-time 25 -A "$UAM" "$@" \
    -w "%{http_code} %{time_starttransfer} %{time_total} %{size_download}\n")

AGG=$(printf '%s\n' "$RAW" | awk '
    BEGIN { min = 999; t = 0; s = 0; ok = 0; n = 0 }
    NF >= 4 {
        n++
        if ($1 == 200) ok++
        if ($4 > 0) s += $4
        if ($3 > t) t = $3
        if ($2 > 0 && $2 < min) min = $2
    }
    END { printf "%d %.3f %.3f %d %d", s, t, (min == 999 ? 0 : min), ok, n }')

set -- $AGG
[ $# -ge 5 ] || fail "TikTok download could not be measured"
[ "$1" -gt 0 ] 2>/dev/null || fail "TikTok download failed"

say dl_size "$1"
say dl_total "$2"
say dl_ttfb "$3"
[ "$4" -gt 0 ] 2>/dev/null && say dl_http 200 || say dl_http 000
[ "$1" -lt 1048576 ] 2>/dev/null && say dl_small 1 || say dl_small 0
say dl_mbps "$(mbps "$1" "$(awk -v t="$2" -v f="$3" 'BEGIN { d = t - f; if (d < 0.05) d = t; print d }')")"

tries=0
try=1
while [ "$try" -le 2 ]; do
    tries=$((tries + 1))
    R=$(head -c "$UL_BYTES" /dev/zero | curl -4 -o /dev/null -X POST \
        --data-binary @- -H "Content-Type: application/json" -A "$UAM" \
        --connect-timeout 10 --max-time "$MAX_UL" \
        -w "%{http_code} %{time_pretransfer} %{time_total} %{speed_upload} %{size_upload}" \
        "https://www.tiktok.com/api/recommend/item_list/")
    set -- $R
    [ $# -ge 5 ] || set -- 000 0 0 0 0
    say ul_http "$1"
    say ul_total "$3"
    say ul_sent "$5"
    if [ "$5" -ge "$UL_MIN_OK" ] 2>/dev/null; then
        say ul_ok 1
        say ul_tries "$tries"
        say ul_mbps "$(mbps "$5" "$(awk -v t="$3" -v f="$2" 'BEGIN { d = t - f; if (d < 0.05) d = t; print d }')")"
        say ok 1
        exit 0
    fi
    try=$((try + 1))
    [ "$try" -le 2 ] && sleep 2
done

say ul_ok 0
say ul_tries "$tries"
say ok 1
exit 0
