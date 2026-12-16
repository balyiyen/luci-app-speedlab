#!/bin/sh
# SPDX-License-Identifier: MIT
# Regenerate root/usr/share/speedlab/catalog.json from engines/*.sh.
# Run from the repository root. Needs sha256sum and a POSIX shell.

set -e

BASE="${BASE:-https://raw.githubusercontent.com/balyiyen/luci-app-speedlab/v1.0.11/}"
OUT="luci-app-speedlab/root/usr/share/speedlab/catalog.json"
LIST="scripts/engines.list"

[ -f "$LIST" ] || { echo "missing $LIST" >&2; exit 1; }

tmp="${OUT}.tmp"
{
    printf '{\n'
    printf '  "version": 1,\n'
    printf '  "base": "%s",\n' "$BASE"
    printf '  "engines": [\n'

    first=1
    while IFS='|' read -r id name group colour desc; do
        case "$id" in ''|\#*) continue ;; esac
        file="engines/$id.sh"
        [ -f "$file" ] || { echo "missing $file" >&2; exit 1; }

        size=$(wc -c < "$file" | tr -d ' ')
        sha=$(sha256sum "$file" | awk '{ print $1 }')

        [ "$first" -eq 1 ] || printf ',\n'
        first=0

        printf '    { "id": "%s", "name": "%s", "group": "%s", "color": "%s", "size": %s, "sha256": "%s", "path": "engines/%s.sh", "desc": "%s" }' \
            "$id" "$name" "$group" "$colour" "$size" "$sha" "$id" "$desc"
    done < "$LIST"

    printf '\n  ]\n}\n'
} > "$tmp"

mv "$tmp" "$OUT"
echo "wrote $OUT"
