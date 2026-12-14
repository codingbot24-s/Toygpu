#!/usr/bin/env bash
# Move our QEMU changes between a QEMU source tree and patches/qemu/.
#
#   qemu-patches.sh export          Save the QEMU tree's commits as patches
#   qemu-patches.sh apply <dir>     Apply the patches to a fresh QEMU tree
#
# The QEMU tree is a git repo whose first commit (tagged $BASE_TAG) is the
# unmodified release tarball. Every commit after it is one of our changes.
# See docs/qemu-workflow.md.
set -euo pipefail

project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
QEMU_VERSION=11.1.4
BASE_TAG="upstream-$QEMU_VERSION"
QEMU_DIR=${QEMU_DIR:-"$project/qemu/qemu-$QEMU_VERSION"}
PATCH_DIR="$project/patches/qemu"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
    printf 'usage: %s export | apply <qemu-source-dir>\n' "${0##*/}" >&2
    exit 2
}

# Turn an unmodified QEMU source tree into a git repo with a tagged baseline.
init_baseline() {
    local dir=$1
    git -C "$dir" init -q -b toygpu
    git -C "$dir" add -A
    git -C "$dir" commit -q -m "Upstream QEMU $QEMU_VERSION (release tarball)"
    git -C "$dir" tag "$BASE_TAG"
}

cmd_export() {
    [[ -d "$QEMU_DIR/.git" ]] || die "$QEMU_DIR is not a git repo; run 'apply' on it first"
    git -C "$QEMU_DIR" rev-parse -q --verify "refs/tags/$BASE_TAG" >/dev/null ||
        die "$QEMU_DIR has no $BASE_TAG tag"
    [[ -z "$(git -C "$QEMU_DIR" status --porcelain)" ]] ||
        die "$QEMU_DIR has uncommitted changes; commit them in the QEMU tree first"

    mkdir -p "$PATCH_DIR"
    rm -f "$PATCH_DIR"/*.patch
    git -C "$QEMU_DIR" format-patch -q --no-signature --zero-commit \
        -o "$PATCH_DIR" "$BASE_TAG..HEAD"
    printf 'Exported %s patch(es) to %s\n' \
        "$(find "$PATCH_DIR" -name '*.patch' | wc -l)" "${PATCH_DIR#"$project"/}"
}

cmd_apply() {
    local dir=${1:-}
    [[ -n "$dir" ]] || usage
    [[ -f "$dir/VERSION" ]] || die "$dir does not look like a QEMU source tree"
    [[ "$(<"$dir/VERSION")" == "$QEMU_VERSION" ]] ||
        die "$dir is QEMU $(<"$dir/VERSION"), patches are for $QEMU_VERSION"

    if [[ ! -d "$dir/.git" ]]; then
        init_baseline "$dir"
    elif [[ "$(git -C "$dir" rev-parse HEAD)" != "$(git -C "$dir" rev-parse "$BASE_TAG")" ]]; then
        die "$dir already has commits after $BASE_TAG; apply only to a fresh tree"
    fi

    shopt -s nullglob
    local patches=("$PATCH_DIR"/*.patch)
    if (( ${#patches[@]} == 0 )); then
        printf 'No patches in %s\n' "${PATCH_DIR#"$project"/}"
        return
    fi
    git -C "$dir" am -q --committer-date-is-author-date "${patches[@]}"
    printf 'Applied %s patch(es) to %s\n' "${#patches[@]}" "$dir"
}

case ${1:-} in
    export) cmd_export ;;
    apply)  cmd_apply "${2:-}" ;;
    *)      usage ;;
esac
