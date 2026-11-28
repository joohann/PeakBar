#!/usr/bin/env bash
# Shared helpers for the scripts. All values come from config.json.

cfg() { plutil -extract "$1" raw -o - config.json; }

# Fills {appName}, {repository} and {version} in a config template.
expand() {
  local s=$1 version=${2:-$(cfg version)}
  s=${s//\{appName\}/$(cfg appName)}
  s=${s//\{repository\}/$(cfg repository)}
  s=${s//\{version\}/$version}
  printf '%s' "$s"
}

# Downloads the pinned Sparkle release once, checks its SHA-256 and prints the folder.
sparkle_dir() {
  local version sha dir archive
  version=$(cfg update.sparkleVersion)
  sha=$(cfg update.sparkleSha256)
  dir="build/vendor/Sparkle-$version"
  if [[ ! -d "$dir/Sparkle.framework" ]]; then
    mkdir -p "$dir"
    archive="$dir.tar.xz"
    curl -sSfL -o "$archive" \
      "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz"
    if [[ $(shasum -a 256 "$archive" | cut -d' ' -f1) != "$sha" ]]; then
      rm -rf "$dir" "$archive"
      echo "Sparkle $version: checksum klopt niet, gestopt." >&2
      return 1
    fi
    tar -xJf "$archive" -C "$dir"
    rm -f "$archive"
  fi
  printf '%s' "$dir"
}

# Some Command Line Tools ship a macOS SDK whose SwiftUI needs a macro plugin they lack
# ("plugin for module 'SwiftUIMacros' not found"). Then build against the newest SDK that works.
pick_sdk() {
  [[ -n "${SDKROOT:-}" ]] && return
  local probe dir sdk
  dir=$(mktemp -d)
  probe="$dir/probe.swift"
  printf 'import SwiftUI\nstruct P: View { @State var x = 0; var body: some View { Text("") } }\n' > "$probe"
  if swiftc -typecheck "$probe" 2>/dev/null; then rm -rf "$dir"; return; fi
  for sdk in $(ls -d "$(xcode-select -p)"/SDKs/MacOSX[0-9]*.sdk 2>/dev/null | sort -rV); do
    if SDKROOT=$sdk swiftc -typecheck "$probe" 2>/dev/null; then
      export SDKROOT=$sdk
      echo "SDK: $(basename "$sdk") (de standaard-SDK mist SwiftUIMacros)." >&2
      break
    fi
  done
  rm -rf "$dir"
}
