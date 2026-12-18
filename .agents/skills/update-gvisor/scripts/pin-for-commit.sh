#!/bin/bash
# Usage: pin-for-commit.sh <gvisor-clone> <commit>
#
# Prints the full SHA to pass to `go get gvisor.dev/gvisor@<sha>` in order to
# get <commit>. If <commit> is on the first-parent mainline of origin/go, it is
# printed as is. Otherwise (e.g. a master commit), the first mainline
# "Merge release-... (automated)" commit that includes it is printed.

set -euo pipefail

if [ $# -ne 2 ]; then
	echo "usage: $0 <gvisor-clone> <commit>" >&2
	exit 2
fi

cd "$1"

if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
	echo "error: $1 is a shallow clone, use a blobless clone (--filter=blob:none) instead" >&2
	exit 1
fi

if ! commit=$(git rev-parse --verify --quiet "$2^{commit}"); then
	echo "error: unknown commit $2" >&2
	exit 1
fi

if grep -qx "$commit" < <(git rev-list --first-parent origin/go); then
	echo "$commit"
	exit 0
fi

for c in $(git rev-list --first-parent --reverse "$commit"..origin/go); do
	if git merge-base --is-ancestor "$commit" "$c"; then
		echo "$c"
		exit 0
	fi
done

echo "error: $commit is not included in origin/go" >&2
exit 1
