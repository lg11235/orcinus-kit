#!/bin/bash
# Builds OrcinusKit.xcframework from a prepared checkout: package.sh <checkout> <simulator|device> ...
# slicing/Frameworks/OrcaEngine.xcframework must be there. The result lies in <checkout>/Kit/Frameworks beside a copy of the engine.
set -euo pipefail
cd "$1"; shift
xcodegen generate
out=Kit/Frameworks; rm -rf $out; mkdir -p $out
args=()
for platform in "$@"; do
  case $platform in simulator) sdk=iphonesimulator;; device) sdk=iphoneos;; esac
  xcodebuild -project OrcinusKit.xcodeproj -scheme OrcinusKit -configuration Release -sdk $sdk -destination "generic/platform=iOS$([ $platform = simulator ] && echo ' Simulator' || true)" \
    -derivedDataPath build -skipMacroValidation ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO -IDEBuildingContinueBuildingAfterErrors=YES build > build-$platform.log 2>&1 \
    || { grep -E "error:|fatal|Undefined|ld:" build-$platform.log | sort -u | head -60; tail -30 build-$platform.log; exit 1; }
  k=stage/$platform/OrcinusKit.framework; rm -rf stage/$platform; mkdir -p stage/$platform
  cp -R "build/Build/Products/Release-$sdk/OrcinusKit.framework" $k
  # Xcode leaves the packages' resources to the app; they look for them beside their code, which is here.
  cp -R build/Build/Products/Release-$sdk/*.bundle $k/; ls -d $k/*.bundle
  # Objective-C is the whole interface; English is the only language of the app around it.
  rm -rf $k/Modules $k/Frameworks $k/_CodeSignature; mkdir $k/Modules
  rm $k/Headers/*; cp Kit/OrcinusKit.h $k/Headers/
  printf 'framework module OrcinusKit {\n  header "OrcinusKit.h"\n  export *\n}\n' > $k/Modules/module.modulemap
  find $k -name '*.lproj' ! -name 'en.lproj' ! -name 'Base.lproj' -prune -exec rm -rf {} +
  strip -x -S $k/OrcinusKit
  args+=(-framework "$PWD/$k")
done
xcodebuild -create-xcframework "${args[@]}" -output $out/OrcinusKit.xcframework
cp -R slicing/Frameworks/OrcaEngine.xcframework $out/
for f in $out/OrcinusKit.xcframework/*/OrcinusKit.framework; do
  echo "== $f"; du -sh "$f"; ls "$f"; du -sh "$f"/* | sort -h | tail -8; find "$f" -name '*.bundle' -maxdepth 2; xcrun otool -L "$f/OrcinusKit" | grep -v /System/ | head; xcrun nm -gU "$f/OrcinusKit" | grep "_OBJC_CLASS_\$_OK"
done
