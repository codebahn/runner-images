#!/usr/bin/env bash
set -euo pipefail

branch="${1:?usage: rolling-pr.sh <branch> <title> <body>}"
title="${2:?usage: rolling-pr.sh <branch> <title> <body>}"
body="${3:?usage: rolling-pr.sh <branch> <title> <body>}"

# --head matches fork branches of the same name too; only this repo's own
# branch is the bot's proposal (D009).
existing=$(gh pr list --head "$branch" --state open --json number,isCrossRepository \
  --jq '[.[] | select(.isCrossRepository | not)][0].number // empty')
if [[ -n "$existing" ]]; then
  gh pr edit "$existing" --body "$body"
else
  gh pr create --title "$title" --body "$body" --base main --head "$branch"
fi
