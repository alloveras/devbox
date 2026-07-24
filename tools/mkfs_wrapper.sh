#!/bin/bash
export PATH="/bin:/usr/bin:$PATH"

if [[ -n "$RUNFILES_DIR" ]]; then
    SEARCH_DIR="$RUNFILES_DIR"
else
    SEARCH_DIR="."
fi

BTRFS_STATIC=$(find -L "$SEARCH_DIR" -name btrfs.box.static -o -name btrfs.box.static-arm | grep -v "\.runfiles/" | head -n 1)

if [ -z "$BTRFS_STATIC" ]; then
    BTRFS_STATIC=$(find -L "$SEARCH_DIR" -name btrfs.box.static -o -name btrfs.box.static-arm | head -n 1)
fi

exec -a mkfs.btrfs "$BTRFS_STATIC" "$@"
