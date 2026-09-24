#!/usr/bin/env bash
# Diffs GitHub's hosted-runner Ubuntu toolsets against ours. Reports:
# - go/node versions they track that we don't, and vice versa
# - apt packages in their vital/common/cmd lists that our inventory lacks
# - docker plugins they ship that we don't, and vice versa
# - node.default difference (informational; ours is pinned by decision)
# - new Ubuntu releases with buildpack-deps tag availability
# Prints a markdown report to stdout; empty output means no drift. Fetch
# failures and missing inventory are hard errors.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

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
    if [[ "${CODENAME_BY_RELEASE[$r]}" == "$codename" ]]; then release="$r"; fi
  done
  if [[ -z "$release" ]]; then
    report+=$'\n'"- \`$toolset\`: codename \`$codename\` has no known GitHub release mapping"
    continue
  fi

  # Inventory is required for apt drift checks.
  version="${toolset##*ubuntu-}"
  version="${version%.json}"
  inventory="$SCRIPT_DIR/../../inventory/ubuntu-${version}.txt"
  if [[ ! -f "$inventory" ]]; then
    echo "missing inventory file: $inventory" >&2
    exit 1
  fi

  upstream_url="https://raw.githubusercontent.com/actions/runner-images/main/images/ubuntu/toolsets/toolset-${release}.json"
  if ! upstream=$(curl -fsSL "$upstream_url"); then
    echo "failed to fetch upstream toolset at $upstream_url" >&2
    exit 1
  fi

  # --- go/node version line comparison (both directions) ---
  for tool in go node; do
    case "$tool" in
      go) slice='split(".")[0:2] | join(".")' ;;
      *) slice='split(".")[0]' ;;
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

  # --- apt drift: upstream lists vs our installed packages ---
  # Strip architecture qualifiers (e.g. libssl-dev:amd64 -> libssl-dev) so
  # the package names match the upstream list.
  installed=$(awk -F= '/^[a-z]/ && NF >= 2 {sub(/:.*/, "", $1); print $1}' "$inventory" | sort -u)
  for list in vital_packages common_packages cmd_packages; do
    their_pkgs=$(jq -r ".apt.${list}[]" <<<"$upstream" 2>/dev/null | sort -u) || continue
    missing=$(comm -23 <(echo "$their_pkgs") <(echo "$installed") | tr '\n' ' ')
    if [[ -n "${missing// /}" ]]; then
      report+=$'\n'"- \`$toolset\`: GitHub installs ($list) ${missing}that our image lacks"
    fi
  done

  # --- docker plugin drift ---
  # Skip docker.components: we ship Ubuntu's docker.io, GitHub ships Docker CE;
  # the package names are not comparable.
  our_plugins=$(jq -r '.docker.plugins[].cli' "$toolset" | sort -u)
  their_plugins=$(jq -r '.docker.plugins[].plugin' <<<"$upstream" | sort -u)
  only_their_plugins=$(comm -13 <(echo "$our_plugins") <(echo "$their_plugins") | tr '\n' ' ')
  if [[ -n "${only_their_plugins// /}" ]]; then
    report+=$'\n'"- \`$toolset\`: GitHub ships docker plugins ${only_their_plugins}that we don't"
  fi
  only_our_plugins=$(comm -23 <(echo "$our_plugins") <(echo "$their_plugins") | tr '\n' ' ')
  if [[ -n "${only_our_plugins// /}" ]]; then
    report+=$'\n'"- \`$toolset\`: we ship docker plugins ${only_our_plugins}that GitHub doesn't"
  fi

  # --- node.default drift (informational) ---
  our_default=$(jq -r '.node.default' "$toolset")
  their_default=$(jq -r '.node.default' <<<"$upstream")
  if [[ "$our_default" != "$their_default" ]]; then
    report+=$'\n'"- \`$toolset\`: node.default is $our_default, GitHub is $their_default"
  fi
done

# --- new Ubuntu releases ---
if ! gh_ubuntu_dir=$(curl -fsSL "https://api.github.com/repos/actions/runner-images/contents/images/ubuntu"); then
  echo "failed to fetch GitHub runner-images contents listing" >&2
  exit 1
fi

ours_codenames=$(for toolset in "$@"; do jq -r '.codename' "$toolset"; done | sort -u)
max_ours_release=$(for toolset in "$@"; do
  codename=$(jq -r '.codename' "$toolset")
  for r in "${!CODENAME_BY_RELEASE[@]}"; do
    if [[ "${CODENAME_BY_RELEASE[$r]}" == "$codename" ]]; then echo "$r"; fi
  done
done | sort -n | tail -1)

gh_releases=$(jq -r '.[]?.name // empty' <<<"$gh_ubuntu_dir" | grep -oE 'Ubuntu[0-9]{4}-Readme\.md' | grep -oE '[0-9]{4}' | sort -u)
for r in $gh_releases; do
  [[ -n "$max_ours_release" && "$r" -le "$max_ours_release" ]] && continue
  codename="${CODENAME_BY_RELEASE[$r]:-}"
  if [[ -z "$codename" ]]; then
    report+=$'\n'"- GitHub ships an Ubuntu release ($r) with no known codename mapping in this script"
    continue
  fi
  if ! grep -qx "$codename" <<<"$ours_codenames"; then
    available="unknown"
    tag_url="https://hub.docker.com/v2/repositories/library/buildpack-deps/tags/$codename"
    if status=$(curl -s -o /dev/null -w '%{http_code}' "$tag_url"); then
      if [[ "$status" == "200" ]]; then
        available="yes"
      else
        available="no"
      fi
    fi
    report+=$'\n'"- GitHub ships Ubuntu \`$codename\` ($r) that we don't track yet (buildpack-deps:$codename available: $available)"
  fi
done

if [[ -n "$report" ]]; then
  echo "## Upstream drift"
  echo "$report"
fi
