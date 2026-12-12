#!/bin/sh
# SPDX-License-Identifier: MIT
# Fail the build when catalog.json no longer matches engines/*.sh.
set -e

CATALOG="luci-app-speedlab/root/usr/share/speedlab/catalog.json"
LIST="scripts/engines.list"

[ -f "$CATALOG" ] || { echo "missing $CATALOG" >&2; exit 1; }

# Every engine on disk must be listed, and every listing must have a file.
while IFS='|' read -r id _; do
    case "$id" in ''|\#*) continue ;; esac
    [ -f "engines/$id.sh" ] || { echo "missing engines/$id.sh" >&2; exit 1; }
done < "$LIST"

grep '"sha256"' "$CATALOG" > /tmp/speedlab-catalog.lines

while read -r spec; do
    id=$(printf '%s' "$spec" | sed -n 's/.*"id": "\([a-z0-9_-]*\)".*/\1/p')
    sha=$(printf '%s' "$spec" | sed -n 's/.*"sha256": "\([0-9a-f]*\)".*/\1/p')
    [ -n "$id" ] && [ -n "$sha" ] || continue

    [ -f "engines/$id.sh" ] || { echo "catalog lists unknown engine: $id" >&2; exit 1; }

    got=$(sha256sum "engines/$id.sh" | awk '{ print $1 }')
    if [ "$got" != "$sha" ]; then
        echo "checksum mismatch for $id (catalog $sha, file $got)" >&2
        echo "run scripts/gen-catalog.sh and commit the result" >&2
        exit 1
    fi
done < /tmp/speedlab-catalog.lines

rm -f /tmp/speedlab-catalog.lines

echo "catalog matches engines"
