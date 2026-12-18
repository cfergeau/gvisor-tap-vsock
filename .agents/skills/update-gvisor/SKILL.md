---
name: update-gvisor
description: >-
  Use when the user wants to update, bump, or refresh the gvisor.dev/gvisor
  dependency. Bump using commits from upstream’s go branch only; surface
  several candidate commits with a changelog from the repo’s current version.
  Only pin first-parent "Merge release-… (automated)" commits of go; the
  master commits they merge lack the generated Go files and do not build.
---

# Update gvisor.dev/gvisor

## Which commits can be pinned

Only commits on the first-parent mainline of upstream's [`go`](https://github.com/google/gvisor/tree/go) branch, i.e. the `Merge release-… (automated)` commits. Each one merges a `master` commit and adds the generated Go files (`*_state_autogen.go`, `*_list.go`, …) on top. Everything else fails to build (see `doc/MAINTAINERS.md`):

- `master` commits, including those reachable from `go` through the merges (so `git branch --contains` is not a valid check);
- `release-*` tags;
- `@latest`: gvisor has no semver tags, so it resolves to `master` HEAD.

Always `go get` a full 40-character SHA.

## Step 1 — Clone the `go` branch

Use a blobless clone, not a shallow one: the scripts below need the full commit graph.

```bash
git clone --filter=blob:none -b go https://github.com/google/gvisor.git /tmp/gvisor-go
CURRENT_FULL=$(git -C /tmp/gvisor-go rev-parse <commit-suffix-of-the-gvisor-pseudo-version-in-go.mod>)
```

## Step 2 — Propose candidates

Propose at least 3 distinct mainline commits and let the user choose; don't default to the tip:

| Option | How to pick |
|--------|-------------|
| A — Conservative | An older mainline merge close to our current commit |
| B — Middle | A mainline merge roughly halfway to the tip |
| C — Aggressive | `origin/go` HEAD |

If there are fewer than 3 mainline merges after our current commit, present the ones that exist. For each candidate, give the full SHA, date, subject, its `go` directive and a short rationale.

Run every candidate through this script, including any `master` commit picked for a specific fix. It prints the SHA to pin: the commit itself if it is on the mainline, otherwise the first mainline merge that includes it. Say so when the two differ.

```bash
.agents/skills/update-gvisor/scripts/pin-for-commit.sh /tmp/gvisor-go <COMMIT>
```

### Go version

`go get` raises our `go` directive to gvisor's, which drops support for the older Go versions in the CI matrix (`.github/workflows/go.yml`). Flag every candidate whose `go` directive is newer than ours, and get the user's explicit approval before using one.

Also offer the newest commit that keeps our `go` directive, with the changelog it misses compared with the tip:

```bash
.agents/skills/update-gvisor/scripts/newest-compatible-pin.sh /tmp/gvisor-go
```

## Step 3 — Changelog

For each candidate, summarize the delta from our current commit, focusing on the packages we vendor (`vendor/modules.txt`) and on API changes that would need code changes outside `vendor/`:

```bash
git log --oneline --no-merges CURRENT_FULL..CANDIDATE_FULL -- pkg/tcpip pkg/buffer pkg/waiter pkg/sync pkg/atomicbitops
```

`--no-merges` drops the automated merges, whose subjects carry no information.

## Step 4 — Apply the selected commit

```bash
go get gvisor.dev/gvisor@<FULL_40_CHAR_SHA>
go mod tidy
go mod vendor
make cross
```

If the `go` or `toolchain` line in `go.mod` changed without the user's approval, stop and ask. If a new minimum Go version was approved, drop the older versions from the `go-version` matrix in `.github/workflows/go.yml`. Also update the `upload-artifact` step's `if: matrix.go-version == '…'` condition in that file to a version still in the matrix, otherwise CI silently stops uploading the binaries.

In the commit message, give the old and new pseudo-versions, any `go` directive change and the main changelog items.
