#!/bin/bash
# Checks that the extension options write the App Attest entitlement into an iOS build (simulator build, not run).
#     bash tools/mac/test_entitlement.sh            (on the Mac, after build_native.sh ios)
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; W=/tmp/gmappattest_entitlement
rm -rf "$W"; mkdir -p "$W"; cp -R "$ROOT/source/GMAppAttest_gml" "$W/proj"
Y="$W/proj/extensions/GMAppAttest/GMAppAttest.yy"
perl -0pi -e 's/"defaultValue": "False",(\s*"description": [^\n]*\n(?:[^\n]*\n){6}\s*"name": "IOSWriteEnvironment")/"defaultValue": "True",$1/; s/"defaultValue": "development",(\s*"description": [^\n]*\n(?:[^\n]*\n){9}\s*"name": "IOSEnvironment")/"defaultValue": "production",$1/' "$Y"
grep -A1 '"%Name": "IOS' "$Y" | grep defaultValue
bash "$ROOT/tools/mac/ios_build.sh" sim "$W/work" "$W/proj" Default > "$W/build.log" 2>&1; tail -1 "$W/build.log"
E=$(find "$W/work" -name "*.entitlements" | head -1); echo "entitlements file: ${E#$W/}"; cat "$E"
if grep -q "<string>production</string>" "$E" && grep -q "com.apple.developer.devicecheck.appattest-environment" "$E"; then R=PASS; else R=FAIL; fi
echo "RESULT=$R"; rm -rf "$W"
