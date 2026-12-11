#!/bin/sh
# Builds the Linux ad-blocker self-check. Usage: Tools/BlockerChecks/build.sh [out-dir]
set -e
here=$(cd "$(dirname "$0")" && pwd); root="$here/../.."; out=${1:-/tmp/blockerchecks}
mkdir -p "$out"
swiftc -parse-as-library -emit-module -emit-library -module-name Combine "$here/CombineStub.swift" -o "$out/libCombine.so" -emit-module-path "$out/Combine.swiftmodule"
swiftc -parse-as-library -emit-module -emit-library -module-name WebKit "$here/WebKitStub.swift" -o "$out/libWebKit.so" -emit-module-path "$out/WebKit.swiftmodule"
swiftc -swift-version 5 -I "$out" -L "$out" -lCombine -lWebKit -Xlinker -rpath -Xlinker "$out" \
  "$root/STARZ/Browser/FilterConverter.swift" "$root/STARZ/Browser/BlockLists.swift" "$root/STARZ/Browser/ContentBlocker.swift" \
  "$root/STARZ/Models/Models.swift" "$root/STARZ/Support/URLHelpers.swift" "$root/STARZ/Support/Storage.swift" \
  "$here/main.swift" -o "$out/blockerchecks"
cp "$root"/STARZ/Resources/FilterLists/*.txt "$out/"
echo "built $out/blockerchecks"
