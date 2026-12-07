#!/usr/bin/env bash
set -euo pipefail

report="${1?usage: drift-issue.sh <report, empty when there is no drift> <run url>}"
run_url="${2:?usage: drift-issue.sh <report, empty when there is no drift> <run url>}"
title="upstream-drift: GitHub hosted-runner toolset diverges from ours"
today=$(date -u +%Y-%m-%d)

# Anyone can open an issue with this title; only the one the workflow's own
# token opened is the rolling report (D010).
existing=$(gh issue list --search "upstream-drift in:title" --state open --json number,title,author \
  --jq "[.[] | select(.author.login == \"app/github-actions\" and .title == \"$title\")][0].number // empty")

if [[ -z "$report" ]]; then
  if [[ -n "$existing" ]]; then
    gh issue close "$existing" --comment "No upstream drift detected as of $today."
  fi
  exit 0
fi

body="$report

_Last checked: $today by [this run]($run_url)._"

if [[ -n "$existing" ]]; then
  gh issue edit "$existing" --body "$body"
else
  gh issue create --title "$title" --body "$body"
fi
