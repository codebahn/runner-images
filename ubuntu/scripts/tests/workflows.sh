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

build_steps_without() { # <workflow> <text>: names of image build steps that lack the text
  awk -v want="$2" '
    function flush() { if (builds && !has) print name; builds = has = 0; name = "" }
    /^      - / { flush(); name = $0 }
    /build-push-action/ { builds = 1 }
    index($0, want) { has = 1 }
    END { flush() }
  ' "$1"
}

# The tested image and the pushed image must be the same build, so every
# build step gets the same version and commit (D014).
# shellcheck disable=SC2016  # the workflow expressions are matched literally
test_every_build_step_carries_the_version_and_the_commit() {
  local arg
  for arg in 'IMAGE_VERSION=${{ steps.version.outputs.version }}' 'REVISION=${{ github.sha }}'; do
    assert_eq "$(build_steps_without "$WORKFLOWS/build.yml" "$arg")" "" "build steps without $arg"
  done
}

# shellcheck disable=SC2016  # the workflow expressions are matched literally
test_the_version_is_the_date_and_the_run_number() {
  grep -qF 'echo "version=$(date -u +%Y%m%d).${{ github.run_number }}"' "$WORKFLOWS/build.yml" ||
    fail "build.yml does not derive the version from the date and the run number"
}

# shellcheck disable=SC2016  # the workflow expressions are matched literally
test_the_fixed_tag_carries_the_version() {
  grep -qF '${{ env.GHCR_IMAGE }}:${{ matrix.ubuntu }}-${{ steps.version.outputs.version }}' "$WORKFLOWS/build.yml" ||
    fail "no pushed tag is <ubuntu version>-<image version>"
  grep -qxF '            ${{ env.GHCR_IMAGE }}:${{ matrix.ubuntu }}' "$WORKFLOWS/build.yml" ||
    fail "no pushed tag is the plain <ubuntu version>"
  if grep -qiE 'beta|TAG_SUFFIX' "$WORKFLOWS/build.yml"; then
    fail "build.yml still suffixes its tags; the beta ended (D008)"
  fi
  if grep -q 'steps.meta.outputs.date' "$WORKFLOWS/build.yml"; then
    fail "a tag is still built from the bare date, which a second publish on the same day overwrites"
  fi
}

run_tests
