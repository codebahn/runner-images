#!/usr/bin/env bash
# Tests for the two installer checks that guard what goes into the image: a
# download must match its pinned checksum, and pinned SSH keys must match the
# live API (D004, D007).
# shellcheck disable=SC2317,SC2329  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

INSTALLERS_DIR="$SCRIPTS_DIR/../installers"
VERIFY_URL=https://api.example.test/meta

wget() { # stands in for the download: writes a fixed body to the -O target
  local dest=""
  while (($#)); do
    if [[ "$1" == -O ]]; then dest="$2"; fi
    shift
  done
  printf 'tarball bytes\n' >"$dest"
}
export -f wget

fetch() { # <sha256>: runs fetch_verified the way an installer does, under set -e
  STATUS=0
  bash -c 'set -euo pipefail; source "$1/lib.sh"; fetch_verified https://example.test/t.tgz "$2" "$3"; echo unpacked' \
    _ "$INSTALLERS_DIR" "$1" "$CASE/t.tgz" >"$CASE/stdout" 2>/dev/null || STATUS=$?
  STDOUT=$(<"$CASE/stdout")
}

test_fetch_verified_accepts_the_pinned_checksum() {
  new_case
  fetch "$(printf 'tarball bytes\n' | sha256sum | cut -d' ' -f1)"
  assert_status 0
  [[ "$STDOUT" == *unpacked ]] || fail "the installer did not continue after a good checksum"
}

test_fetch_verified_stops_the_installer_on_a_wrong_checksum() {
  new_case
  fetch "$(printf 'other bytes\n' | sha256sum | cut -d' ' -f1)"
  assert_status 1
  [[ "$STDOUT" != *unpacked* ]] || fail "the installer went on to unpack an unverified file"
}

install_keys() { # <live keys as a JSON array>: runs install-ssh-keys.sh against a two-host toolset
  cat >"$CASE/toolset.json" <<JSON
{"ssh_known_hosts": [
  {"host": "git.example.test", "verify_url": "$VERIFY_URL", "keys": ["ssh-ed25519 AAAA1", "ssh-rsa AAAA2"]},
  {"host": "plain.example.test", "keys": ["ssh-ed25519 AAAA3"]}
]}
JSON
  jq -n --argjson keys "$1" '{ssh_keys: $keys}' >"$CASE/meta.json"
  stub_url "$VERIFY_URL" "$CASE/meta.json"
  STATUS=0
  KNOWN_HOSTS_FILE="$CASE/known_hosts" bash "$INSTALLERS_DIR/install-ssh-keys.sh" "$CASE/toolset.json" >/dev/null 2>"$CASE/stderr" || STATUS=$?
  STDERR=$(<"$CASE/stderr")
}

test_ssh_keys_are_written_when_the_live_keys_match() {
  new_case
  install_keys '["ssh-rsa AAAA2", "ssh-ed25519 AAAA1"]'
  assert_status 0
  assert_eq "$(<"$CASE/known_hosts")" "git.example.test ssh-ed25519 AAAA1
git.example.test ssh-rsa AAAA2
plain.example.test ssh-ed25519 AAAA3" "known_hosts"
}

test_a_live_key_mismatch_fails_the_build() {
  local live
  for live in '["ssh-ed25519 AAAA1"]' '["ssh-ed25519 AAAA1", "ssh-rsa EVIL"]' '["ssh-ed25519 AAAA1", "ssh-rsa AAAA2", "ssh-rsa EXTRA"]'; do
    new_case
    install_keys "$live"
    assert_status 1
    assert_stderr_has "pinned ssh keys for git.example.test do not match $VERIFY_URL"
  done
}

test_a_failed_live_fetch_fails_the_build() {
  new_case
  install_keys '[]'
  stub_url "$VERIFY_URL" /dev/null fail
  STATUS=0
  KNOWN_HOSTS_FILE="$CASE/known_hosts" bash "$INSTALLERS_DIR/install-ssh-keys.sh" "$CASE/toolset.json" >/dev/null 2>&1 || STATUS=$?
  [[ "$STATUS" != 0 ]] || fail "a failed fetch of the live keys did not fail the build"
}

run_tests
