#!/bin/bash
# Usage: newest-compatible-pin.sh <gvisor-clone> [go.mod]
#
# Prints the full SHA of the newest first-parent commit of origin/go whose
# go.mod `go` directive is not newer than the one in [go.mod] (default:
# ./go.mod), i.e. the newest gvisor pin that does not raise our minimum Go
# version.
#
# It walks the first-parent commits of origin/go that changed go.mod, newest
# first, until one is compatible; the newest compatible pin is then the first
# parent of the incompatible commit right after it.

set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
	echo "usage: $0 <gvisor-clone> [go.mod]" >&2
	exit 2
fi

gomod=${2:-go.mod}
ours=$(awk '$1=="go"{print $2}' "$gomod")
if [ -z "$ours" ]; then
	echo "error: no go directive found in $gomod" >&2
	exit 1
fi

cd "$1"

if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
	echo "error: $1 is a shallow clone, use a blobless clone (--filter=blob:none) instead" >&2
	exit 1
fi

newer=
for c in $(git log --first-parent --format=%H origin/go -- go.mod); do
	v=$(git show "$c:go.mod" | awk '$1=="go"{print $2}')
	if [ "$(printf '%s\n%s\n' "$v" "$ours" | sort -V | tail -n1)" = "$ours" ]; then
		if [ -z "$newer" ]; then
			git rev-parse origin/go
		else
			git rev-parse "$newer^1"
		fi
		exit 0
	fi
	newer=$c
done

echo "error: no commit on origin/go is compatible with go $ours" >&2
exit 1
