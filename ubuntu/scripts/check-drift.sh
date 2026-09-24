#!/usr/bin/env bash
# Diffs GitHub's hosted-runner Ubuntu toolsets against ours: go/node versions
# we track vs. GitHub's (both directions), plus Ubuntu codenames GitHub ships
# that we don't have a toolset for yet. Prints a markdown report to stdout;
# empty output means no drift.
set -euo pipefail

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
  if ! upstream=$(curl -fsSL "$upstream_url"); then
    report+=$'\n'"- \`$toolset\`: failed to fetch upstream toolset at $upstream_url"
    continue
  fi

  for tool in go node; do
    case "$tool" in
      go) slice='split(".")[0:2] | join(".")' ;;
      *)  slice='split(".")[0]' ;;
    esac
    ours=$(jq -r --arg t "$tool" ".toolcache[] | select(.name==\$t) | .versions[].version | $slice" "$toolset" | sort -u)
    theirs=$(jq -r --arg t "$tool" ".toolcache[] | select(.name==\$t) | .versions[]? | $slice" <<<"$upstream" | sort -u)

    only_theirs=$(comm -13 <(echo "$ours") <(echo "$theirs"))
    if [[ -n "$only_theirs" ]]; then
      report+=$'\n'"- \`$toolset\`: GitHub tracks $tool $(echo "$only_theirs" | tr '\n' ' ')that we don't"
    fi

    only_ours=$(comm -23 <(echo "$ours") <(echo "$theirs"))
    if [[ -n "$only_ours" ]]; then
      report+=$'\n'"- \`$toolset\`: we track $tool $(echo "$only_ours" | tr '\n' ' ')that GitHub dropped"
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

if ! gh_ubuntu_dir=$(curl -fsSL "https://api.github.com/repos/actions/runner-images/contents/images/ubuntu"); then
  echo "Failed to fetch GitHub runner-images contents listing" >&2
  exit 1
fi

gh_releases=$(jq -r '.[]?.name // empty' <<<"$gh_ubuntu_dir" | grep -oE 'Ubuntu[0-9]{4}-Readme\.md' | grep -oE '[0-9]{4}' | sort -u)
for r in $gh_releases; do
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
