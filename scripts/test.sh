#!/bin/zsh
# Runs the tests. With only the Command Line Tools installed (no Xcode),
# Swift has to be told where the Testing macros live.
set -euo pipefail
cd "${0:A:h}/.."
flags=()
plugins="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
[[ -d "$plugins" ]] && flags=(-Xswiftc -plugin-path -Xswiftc "$plugins")
swift test "${flags[@]}" "$@"
