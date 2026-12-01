#!/bin/sh

set -eu

package_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repository_dir=$(dirname "$package_dir")
shared_dir="$repository_dir/MoviesShared"
source_framework="$shared_dir/sharedLogic/build/XCFrameworks/release/SharedLogic.xcframework"
destination_dir="$package_dir/Frameworks"

cd "$shared_dir"
./gradlew :sharedLogic:assembleSharedLogicReleaseXCFramework

staging_dir=$(mktemp -d)
trap 'rm -rf "$staging_dir"' EXIT

# Package the Kotlin static archives as libraries so Xcode links them without
# embedding an empty framework bundle in the app.
set --
for slice in "$source_framework"/*; do
    framework="$slice/SharedLogic.framework"
    [ -d "$framework" ] || continue

    staged_slice="$staging_dir/${slice##*/}"
    mkdir -p "$staged_slice"
    cp "$framework/SharedLogic" "$staged_slice/libSharedLogic.a"
    ditto "$framework/Headers/" "$staged_slice/Headers/"
    sed 's/^framework module /module /' "$framework/Modules/module.modulemap" \
        > "$staged_slice/Headers/module.modulemap"
    set -- "$@" -library "$staged_slice/libSharedLogic.a" -headers "$staged_slice/Headers"
done

xcodebuild -create-xcframework "$@" -output "$staging_dir/SharedLogic.xcframework"

mkdir -p "$destination_dir"
rm -rf "$destination_dir/SharedLogic.xcframework"
ditto "$staging_dir/SharedLogic.xcframework" "$destination_dir/SharedLogic.xcframework"

echo "Updated $destination_dir/SharedLogic.xcframework"
