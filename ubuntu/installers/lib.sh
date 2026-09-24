#!/usr/bin/env bash
# Shared helpers for runner-image installers.

detect_arch() {
  # ARCH is the toolcache directory name and the sha256 key in the toolset;
  # GOARCH is what go.dev and yq name their release assets.
  # shellcheck disable=SC2034  # read by the installers that source this
  case "$(uname -m)" in
    x86_64)
      ARCH=x64
      GOARCH=amd64
      ;;
    aarch64)
      ARCH=arm64
      GOARCH=arm64
      ;;
    *)
      echo "unsupported architecture: $(uname -m)" >&2
      exit 1
      ;;
  esac
}

apt_install() {
  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  apt-get install -y --no-install-recommends "$@"
  rm -rf /var/lib/apt/lists/*
}

# toolcache_entries <toolset> <tool>: one "<version> <sha256>" line per
# version of the tool, with the checksum for this architecture.
toolcache_entries() {
  jq -r --arg tool "$2" --arg arch "$ARCH" \
    '.toolcache[] | select(.name==$tool) | .versions[] | "\(.version) \(.sha256[$arch])"' "$1"
}

# fetch_verified <url> <sha256> <dest>: downloads and fails unless the
# checksum matches; nothing is unpacked from an unverified file.
fetch_verified() {
  local url="$1" sha256="$2" dest="$3"
  wget -q --timeout=120 -O "$dest" "$url"
  echo "$sha256  $dest" | sha256sum -c -
}

# install_toolcache_tarball <name> <version> <tarball>: unpacks into the
# layout actions/toolkit expects and writes the sibling .complete marker.
install_toolcache_tarball() {
  local name="$1" version="$2" tarball="$3"
  local dest="/opt/hostedtoolcache/$name/$version/$ARCH"

  mkdir -p "$dest"
  tar -xzf "$tarball" --strip-components=1 --no-same-owner -C "$dest"
  touch "${dest}.complete"
}
