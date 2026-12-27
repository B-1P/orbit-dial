#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="Orbit Dial.app"
identity="${ORBIT_SIGN_IDENTITY:-}"
if [[ -f .signing-identity ]]; then
    identity=$(cat .signing-identity)
fi
if [[ "$identity" == "-" ]]; then
    echo "Ad hoc build. Updates can require fresh Accessibility approval." >&2
elif [[ ! "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] ||
     ! /usr/bin/security find-identity -p codesigning | grep -Fiq "$identity"; then
    echo "Set a signing certificate fingerprint or explicitly request an ad hoc build. See SIGNING.md." >&2
    exit 1
fi
mkdir -p .cache "$app/Contents/"{MacOS,Resources}
for arch in x86_64 arm64; do
    xcrun swiftc -target "$arch-apple-macosx14.0" -module-cache-path .cache -O Sources/*.swift -o ".cache/OrbitDial-$arch"
done
xcrun lipo -create .cache/OrbitDial-{arm64,x86_64} -output "$app/Contents/MacOS/OrbitDial"
cp Info.plist "$app/Contents/"
cp Guide.txt "$app/Contents/Resources/"
/usr/bin/codesign --force --sign "$identity" "$app"
requirement='identifier "local.b1p.OrbitDial"'
if [[ "$identity" != "-" ]]; then
    requirement="$requirement and certificate leaf = H\"$identity\""
fi
/usr/bin/codesign --verify --all-architectures --strict -R="$requirement" "$app"
