#!/usr/bin/env bash
# Diffs GitHub's hosted-runner Ubuntu toolsets against ours: go/node major
# versions we track vs. GitHub's, plus Ubuntu codenames GitHub ships that we
# don't have a toolset for yet. Prints a markdown report to stdout; empty
# output means no drift.
# Usage: check-drift.sh <toolset.json> [<toolset.json> ...]
set -euo pipefail

# codename -> release number, for Ubuntu versions GitHub's runner-images repo
# has shipped. Extend as new LTS/interim releases appear.
declare -A CODENAME_BY_RELEASE=(
  [2204]=jammy
  [2404]=noble
  [2604]=resolute
)

report=""

for toolset in "$@"; do
  codename=$(jq -r '.codename' "$toolset")
  release=""
  for r in "${!CODENAME_BY_RELEASE[@]}"; do
    [[ "${CODENAME_BY_RELEASE[$r]}" == "$codename" ]] && release="$r"
  done
  if [[ -z "$release" ]]; then
    report+=$'\n'"- \`$toolset\`: codename \`$codename\` has no known GitHub release mapping"
    continue
  fi

  upstream_url="https://raw.githubusercontent.com/actions/runner-images/main/images/ubuntu/toolsets/toolset-${release}.json"
  upstream=$(curl -fsSL "$upstream_url" 2>/dev/null) || {
    report+=$'\n'"- \`$toolset\`: no upstream toolset at $upstream_url"
    continue
  }

  for tool in go node; do
    case "$tool" in
      go) slice='split(".")[0:2] | join(".")' ;;
      *)  slice='split(".")[0]' ;;
    esac
    ours=$(jq -r --arg t "$tool" ".toolcache[] | select(.name==\$t) | .versions[].version | $slice" "$toolset" | sort -u)
    theirs=$(jq -r --arg t "$tool" ".toolcache[] | select(.name==\$t) | .versions[]? | $slice" <<<"$upstream" | sort -u)
    only_theirs=$(comm -13 <(echo "$ours") <(echo "$theirs"))
    if [[ -n "$only_theirs" ]]; then
      report+=$'\n'"- \`$toolset\`: GitHub tracks $tool $(echo "$only_theirs" | tr '\n' ' ')we don't"
    fi
  done
done

ours_codenames=$(for toolset in "$@"; do jq -r '.codename' "$toolset"; done | sort -u)
max_ours_release=$(for toolset in "$@"; do
  codename=$(jq -r '.codename' "$toolset")
  for r in "${!CODENAME_BY_RELEASE[@]}"; do
    [[ "${CODENAME_BY_RELEASE[$r]}" == "$codename" ]] && echo "$r"
  done
done | sort -n | tail -1)

gh_ubuntu_dir=$(curl -fsSL "https://api.github.com/repos/actions/runner-images/contents/images/ubuntu" 2>/dev/null) || gh_ubuntu_dir=""
gh_releases=$(jq -r '.[]?.name // empty' <<<"$gh_ubuntu_dir" | grep -oE 'Ubuntu[0-9]{4}-Readme\.md' | grep -oE '[0-9]{4}' | sort -u)
for r in $gh_releases; do
  # Only flag releases newer than what we track; older ones (e.g. jammy)
  # are intentionally out of scope, not drift.
  [[ -n "$max_ours_release" && "$r" -le "$max_ours_release" ]] && continue
  codename="${CODENAME_BY_RELEASE[$r]:-}"
  if [[ -z "$codename" ]]; then
    report+=$'\n'"- GitHub ships an Ubuntu release ($r) with no known codename mapping in this script"
    continue
  fi
  if ! grep -qx "$codename" <<<"$ours_codenames"; then
    report+=$'\n'"- GitHub ships Ubuntu \`$codename\` ($r) that we don't track yet"
  fi
done

if [[ -n "$report" ]]; then
  echo "## Upstream drift"
  echo "$report"
fi
