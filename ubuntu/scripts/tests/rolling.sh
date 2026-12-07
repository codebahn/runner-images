#!/usr/bin/env bash
# Tests for the rolling pull request and the rolling drift issue. In a public
# repo anyone can open a pull request from a same-named fork branch or an
# issue with the same title; neither may be adopted as the bot's own (D009, D010).
# shellcheck disable=SC2317,SC2329  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

gh() { # answers "list" from $CASE/list.json through the caller's --jq filter, logs every other call
  local filter="" args="$*"
  if [[ "$2" == list ]]; then
    while (($#)); do
      if [[ "$1" == --jq ]]; then filter="$2"; fi
      shift
    done
    jq -r "$filter" "$CASE/list.json"
    return
  fi
  printf '%s\n' "$args" >>"$CASE/gh.log"
}
export -f gh

calls() { cat "$CASE/gh.log" 2>/dev/null || true; }

test_pr_from_a_fork_branch_of_the_same_name_is_not_adopted() {
  new_case
  echo '[{"number": 66, "isCrossRepository": true}]' >"$CASE/list.json"
  run_script rolling-pr.sh bump-toolcache "the title" "the body"
  assert_status 0
  assert_eq "$(calls)" "pr create --title the title --body the body --base main --head bump-toolcache" "gh calls"
}

test_our_own_open_pr_is_updated() {
  new_case
  echo '[{"number": 66, "isCrossRepository": true}, {"number": 7, "isCrossRepository": false}]' >"$CASE/list.json"
  run_script rolling-pr.sh bump-toolcache "the title" "the body"
  assert_status 0
  assert_eq "$(calls)" "pr edit 7 --body the body" "gh calls"
}

FOREIGN='{"number": 66, "title": "upstream-drift: GitHub hosted-runner toolset diverges from ours", "author": {"is_bot": false, "login": "stranger"}}'
OTHER_BOT='{"number": 67, "title": "upstream-drift: GitHub hosted-runner toolset diverges from ours", "author": {"is_bot": true, "login": "app/some-app"}}'
OURS='{"number": 7, "title": "upstream-drift: GitHub hosted-runner toolset diverges from ours", "author": {"is_bot": true, "login": "app/github-actions"}}'

test_an_issue_by_someone_else_is_not_adopted() {
  new_case
  echo "[$FOREIGN, $OTHER_BOT]" >"$CASE/list.json"
  run_script drift-issue.sh "the report" https://example.test/run/1
  assert_status 0
  [[ "$(calls)" == "issue create --title upstream-drift: GitHub hosted-runner toolset diverges from ours --body the report"* ]] || fail "expected a new issue, got: $(calls)"
}

test_our_own_issue_is_updated_with_the_report() {
  new_case
  echo "[$FOREIGN, $OURS]" >"$CASE/list.json"
  run_script drift-issue.sh "the report" https://example.test/run/1
  assert_status 0
  [[ "$(calls)" == "issue edit 7 --body the report"*"https://example.test/run/1"* ]] || fail "expected an edit of issue 7, got: $(calls)"
}

test_a_clean_week_closes_only_our_own_issue() {
  new_case
  echo "[$FOREIGN, $OURS]" >"$CASE/list.json"
  run_script drift-issue.sh "" https://example.test/run/1
  assert_status 0
  [[ "$(calls)" == "issue close 7 --comment No upstream drift detected as of "* ]] || fail "expected issue 7 closed, got: $(calls)"
}

test_a_clean_week_leaves_foreign_issues_alone() {
  new_case
  echo "[$FOREIGN]" >"$CASE/list.json"
  run_script drift-issue.sh "" https://example.test/run/1
  assert_status 0
  assert_eq "$(calls)" "" "gh calls"
}

run_tests
