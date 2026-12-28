#!/bin/bash
# Run from the project root. Builds for the current Mac, without an Apple account.
set -euo pipefail
[[ -f extension/manifest.json && -f native/Tube2015.swift && -f native/YouTubeWindow.swift && -f native/ProxyProfile.swift ]] || {
    echo 'Run from the Tube2015 project directory.' >&2
    exit 1
}
# Regenerate the local userscript so the private WebKit window always uses
# exactly the same theme, artwork and scripts as the embedded Safari extension.
node tools/build-script.mjs
version="$(plutil -extract version raw -o - extension/manifest.json)"
[[ "$version" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] || { echo 'Invalid bundle version.' >&2; exit 1; }
bundle=local.tube2015.Safari
output="$PWD/dist/Tube2015.app"
mkdir -p dist
tmp="$(mktemp -d "$PWD/dist/.tube2015.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Tube2015.app"
ext="$app/Contents/PlugIns/Tube2015Extension.appex"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$ext/Contents/MacOS" "$ext/Contents/Resources"
ditto --norsrc --noextattr extension "$ext/Contents/Resources"
cp Tube2015/Tube2015.user.js "$app/Contents/Resources/"
if [[ -f native/Tube2015.icns ]]; then
    cp native/Tube2015.icns "$app/Contents/Resources/"
    cp native/Tube2015.icns "$ext/Contents/Resources/"
fi

cat > "$tmp/Handler.swift" <<'SWIFT'
import SafariServices

@objc(SafariWebExtensionHandler)
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        context.completeRequest(returningItems: [], completionHandler: nil)
    }
}
SWIFT

compile=(xcrun swiftc -O -parse-as-library -swift-version 5 -target "$(uname -m)-apple-macosx14.0"
         -module-cache-path "$tmp/modules" -framework SafariServices)
"${compile[@]}" -application-extension -Xlinker -e -Xlinker _NSExtensionMain \
    -module-name Tube2015Extension "$tmp/Handler.swift" -o "$ext/Contents/MacOS/Tube2015Extension"
"${compile[@]}" -framework SwiftUI -framework WebKit -framework Network -module-name Tube2015 \
    native/Tube2015.swift native/YouTubeWindow.swift native/ProxyProfile.swift -o "$app/Contents/MacOS/Tube2015"

write_info() {
    local base="$1/Contents" executable="$2" identifier="$3" kind="$4"
    cat > "$base/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>CFBundleDevelopmentRegion</key><string>ru</string>
    <key>CFBundleDisplayName</key><string>Tube2015</string>
    <key>CFBundleName</key><string>Tube2015</string>
    <key>CFBundleExecutable</key><string>$executable</string>
    <key>CFBundleIdentifier</key><string>$identifier</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundlePackageType</key><string>$kind</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
    if [[ -f "$base/Resources/Tube2015.icns" ]]; then
        plutil -insert CFBundleIconFile -string Tube2015.icns "$base/Info.plist"
    fi
    if [[ "$kind" = XPC! ]]; then
        plutil -insert NSExtension -json '{"NSExtensionPointIdentifier":"com.apple.Safari.web-extension","NSExtensionPrincipalClass":"SafariWebExtensionHandler"}' "$base/Info.plist"
    else
        plutil -insert NSPrincipalClass -string NSApplication "$base/Info.plist"
    fi
    plutil -lint "$base/Info.plist"
}
write_info "$app" Tube2015 "$bundle" APPL
write_info "$ext" Tube2015Extension "$bundle.Extension" 'XPC!'

cat > "$tmp/sandbox.entitlements" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>com.apple.security.app-sandbox</key><true/></dict></plist>
PLIST
# Only the host window can make outgoing connections and read selected TOML
# files. The Safari extension keeps its original sandbox.
codesign --force --sign - --timestamp=none --entitlements "$tmp/sandbox.entitlements" "$ext"
cat > "$tmp/host.entitlements" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>com.apple.security.app-sandbox</key><true/>
    <key>com.apple.security.network.client</key><true/>
    <key>com.apple.security.files.user-selected.read-only</key><true/>
</dict></plist>
PLIST
codesign --force --sign - --timestamp=none --entitlements "$tmp/host.entitlements" "$app"
codesign --verify --deep --strict --verbose=2 "$app"
diff -qr extension "$ext/Contents/Resources" -x Tube2015.icns
cmp Tube2015/Tube2015.user.js "$app/Contents/Resources/Tube2015.user.js"
if [[ -e "$output" || -L "$output" ]]; then
    [[ ! -L "$output" && "$(plutil -extract CFBundleIdentifier raw -o - "$output/Contents/Info.plist")" = "$bundle" ]] || {
        echo "Cannot replace unrelated file at $output" >&2
        exit 1
    }
    mv "$output" "$tmp/prior.app"
fi
if ! mv "$app" "$output"; then
    if [[ -d "$tmp/prior.app" ]]; then mv "$tmp/prior.app" "$output"; fi
    exit 1
fi
echo "$output"
