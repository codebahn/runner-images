#!/usr/bin/env bash
# Static checks on the workflows: only a manual dispatch of main may log in
# to the registry or push an image (D008).
# shellcheck disable=SC2317,SC2329  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

WORKFLOWS="$SCRIPTS_DIR/../../.github/workflows"
PUBLISH_IF="if: github.event_name == 'workflow_dispatch' && github.ref == 'refs/heads/main'"

publishing_steps_without_the_gate() { # <workflow>: names of steps that log in or push without PUBLISH_IF
  awk -v gate="$PUBLISH_IF" '
    function flush() { if (publishes && !gated) print name; publishes = gated = 0; name = "" }
    /^      - / { flush(); name = $0 }
    /login-action|push: true/ { publishes = 1 }
    index($0, gate) { gated = 1 }
    END { flush() }
  ' "$1"
}

test_build_publishes_only_from_a_dispatch_of_main() {
  local ungated
  ungated=$(publishing_steps_without_the_gate "$WORKFLOWS/build.yml")
  assert_eq "$ungated" "" "publishing steps without the main-only gate"
  grep -q 'push: true' "$WORKFLOWS/build.yml" || fail "build.yml has no push step; the check is looking at nothing"
}

test_no_other_workflow_publishes() {
  local f
  for f in "$WORKFLOWS"/*.yml; do
    [[ "$f" == */build.yml ]] && continue
    if grep -qE 'login-action|push: true' "$f"; then
      fail "$(basename "$f") logs in to a registry or pushes an image"
    fi
  done
}

run_tests
