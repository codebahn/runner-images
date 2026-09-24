#!/usr/bin/env bash
# Shared helpers for runner-image installers.

detect_arch() {
  case "$(uname -m)" in
    x86_64)  ARCH=x64; GOARCH=amd64 ;;
    aarch64) ARCH=arm64; GOARCH=arm64 ;;
    *) echo "unsupported architecture: $(uname -m)" >&2; exit 1 ;;
  esac
}

apt_install() {
  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  apt-get install -y --no-install-recommends "$@"
  rm -rf /var/lib/apt/lists/*
}

install_toolcache_tarball() {
  local name="$1" version="$2" url="$3" sha256="$4"
  local dest="/opt/hostedtoolcache/$name/$version/$ARCH"
  local tarball="/tmp/${name}-${version}.tar.gz"

  wget -q -O "$tarball" "$url"
  echo "$sha256  $tarball" | sha256sum -c -

  mkdir -p "$dest"
  tar -xzf "$tarball" --strip-components=1 -C "$dest"
  rm -f "$tarball"

  touch "${dest}.complete"
}
