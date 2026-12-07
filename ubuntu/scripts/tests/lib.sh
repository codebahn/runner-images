#!/usr/bin/env bash
# Shared helpers for the script tests: a scratch tree per test, a curl stub
# that serves registered fixtures, and assertions on one script run. Test
# files source this, define test_* functions and end with run_tests (D012).

SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Exported so stubs running inside the script under test can serve fixtures (D012).
export FIXTURES="$SCRIPTS_DIR/tests/fixtures"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

FAILED=0
CURRENT_TEST=""
TEST_FAILED=0

fail() {
  printf 'FAIL: %s: %s\n' "$CURRENT_TEST" "$1"
  FAILED=1
  TEST_FAILED=1
}

# Fresh scratch tree mirroring the repo layout, so a script copied into
# ubuntu/scripts resolves ../../inventory inside the case, never in the repo (D012).
new_case() {
  CASE=$(mktemp -d -p "$TMP")
  mkdir -p "$CASE/ubuntu/scripts" "$CASE/ubuntu/toolsets" "$CASE/inventory"
  : >"$CASE/urls"
  export CASE
}

# Registers the curl stub's answer for a URL: a body file and an HTTP status
# (default 200). Later registrations win. The status "fail" simulates a
# transport error (D012).
stub_url() {
  printf '%s\t%s\t%s\n' "$1" "${2:-/dev/null}" "${3:-200}" >>"$CASE/urls"
}

# Stand-in for curl inside the script under test (exported below). It covers
# the two call shapes the scripts use: "-fsSL URL" streams the body and fails
# on HTTP errors, "-o /dev/null -w %{http_code} URL" prints the status.
# Unregistered URLs fail loudly so no test can reach the network (D012).
curl() {
  local url="${*: -1}" u f s file="" status=""
  while IFS=$'\t' read -r u f s; do
    if [[ "$u" == "$url" ]]; then
      file=$f
      status=$s
    fi
  done <"$CASE/urls"
  if [[ -z "$status" ]]; then
    echo "curl stub: no response registered for $url" >&2
    return 99
  fi
  if [[ "$status" == fail ]]; then
    return 7
  fi
  if [[ " $* " == *" -w "* ]]; then
    printf '%s' "$status"
    return 0
  fi
  if ((status >= 400)); then
    return 22
  fi
  cat "$file"
}
export -f curl

patch_json() { # <file> <jq filter>: rewrites a JSON file in place
  local tmp
  tmp=$(mktemp -p "$CASE")
  jq "$2" "$1" >"$tmp"
  mv "$tmp" "$1"
}

# Runs a script from a copy inside the case tree, capturing STATUS, STDOUT
# and STDERR without tripping set -e in the test file (D012).
run_script() {
  local script="$1"
  shift
  cp "$SCRIPTS_DIR/$script" "$CASE/ubuntu/scripts/$script"
  STATUS=0
  STDOUT=$(bash "$CASE/ubuntu/scripts/$script" "$@" 2>"$CASE/stderr") || STATUS=$?
  STDERR=$(<"$CASE/stderr")
}

assert_eq() {
  local actual="$1" expected="$2" what="$3"
  if [[ "$actual" != "$expected" ]]; then
    fail "$what"$'\n'"  expected: $expected"$'\n'"  actual:   $actual"
  fi
}

assert_status() { assert_eq "$STATUS" "$1" "exit status"; }
assert_stdout() { assert_eq "$STDOUT" "$1" "stdout"; }

assert_stderr_has() {
  if [[ "$STDERR" != *"$1"* ]]; then
    fail "stderr lacks '$1'"$'\n'"  stderr: $STDERR"
  fi
}

run_tests() { # runs every test_* function in the sourcing file, exits with the overall result
  local t
  for t in $(compgen -A function test_); do
    CURRENT_TEST=$t
    TEST_FAILED=0
    "$t"
    if ((TEST_FAILED == 0)); then
      echo "PASS: $t"
    fi
  done
  exit "$FAILED"
}
