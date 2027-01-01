#!/bin/bash
# Runs the test app in a simulator against Frameworks/*.xcframework; pictures, printed files and crash reports go to shots and crashes.
#   try.sh [the start of a simulator's name] [a test, such as testTablet]
cd "$(dirname "$0")"; set -o pipefail
which xcodegen > /dev/null || brew install -q xcodegen
xcodegen generate -s host.yml
D=$(xcrun simctl list devices available -j | python3 -c "import json,sys; d=json.load(sys.stdin)['devices']; n=sys.argv[1]; print(next(x['udid'] for k in sorted(d, reverse=True) if 'iOS' in k for x in d[k] if (x['name'].startswith(n) if n else x['name'].startswith('iPhone') and 'Pro' in x['name'] and 'Max' not in x['name'])))" "${1:-}")
only=(); [ -n "${2:-}" ] && only=(-only-testing:HostUITests/HostUITests/$2)
xcrun simctl boot $D; xcrun simctl bootstatus $D -b | tail -1
F=0
xcodebuild -project Host.xcodeproj -scheme Host -destination "id=$D" ${only[@]+"${only[@]}"} -derivedDataPath build-host -resultBundlePath host.xcresult CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- test 2>&1 | tee test.log | grep -E "error|HOST SAYS|Test |failed|passed|Fatal|crash" | tail -60 || F=1
ls build-host/Build/Products/*/Host.app/Frameworks
mkdir -p crashes; cp ~/Library/Logs/DiagnosticReports/Host* crashes/ 2>/dev/null; cp test.log crashes/
xcrun xcresulttool export attachments --path host.xcresult --output-path shots
C=$(xcrun simctl get_app_container $D io.github.lg11235.OrcinusHost data) && cp "$C"/Documents/*.3mf shots/
exit $F
