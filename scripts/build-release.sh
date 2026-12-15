#!/usr/bin/env bash
# Compila Redmine Time Widget para distribuir y deja un .zip listo para GitHub Releases.
#
#   scripts/build-release.sh [versión]          # p. ej. scripts/build-release.sh 1.0.0
#
# Modo (variable SIGNING, por defecto "auto"):
#   developer-id  Firma con Developer ID y notariza. Necesita cuenta de Apple Developer de pago.
#                 La app y el widget funcionan en cualquier Mac sin avisos de Gatekeeper.
#   adhoc         Firma ad-hoc, sin cuenta. Solo sirve la app (dashboard): macOS no muestra
#                 widgets de apps sin firma de Apple, y Gatekeeper pedirá "Abrir igualmente".
#   auto          developer-id si hay credenciales (APPLE_TEAM_ID + clave de App Store Connect
#                 o perfil de notarytool), si no adhoc.
#
# Variables para developer-id:
#   APPLE_TEAM_ID                  Team ID (10 caracteres)
#   ASC_KEY_ID, ASC_ISSUER_ID,     Clave API de App Store Connect (rol Admin) para que Xcode
#   ASC_KEY_PATH                   cree certificados/perfiles y para notarizar. En tu Mac puedes
#                                  omitirlas si Xcode ya tiene tu cuenta y usas NOTARY_PROFILE.
#   NOTARY_PROFILE                 Perfil de `xcrun notarytool store-credentials` (alternativa
#                                  a la clave API para notarizar).
#
# Resultado: build/release/RedmineTimeWidget-<versión>[-adhoc].zip
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="${1:-}"
VERSION="${VERSION#v}"
SIGNING="${SIGNING:-auto}"
OUT="build/release"
APP_NAME="Redmine Time Widget"
PROJECT="RedmineTimeWidget.xcodeproj"
SCHEME="RedmineTimeWidget"

if [[ "$SIGNING" == auto ]]; then
  if [[ -n "${APPLE_TEAM_ID:-}" && ( -n "${ASC_KEY_ID:-}" || -n "${NOTARY_PROFILE:-}" ) ]]; then
    SIGNING=developer-id
  else
    SIGNING=adhoc
  fi
fi
echo "▸ Modo de firma: $SIGNING"

command -v xcodegen >/dev/null || { echo "Falta XcodeGen: brew install xcodegen" >&2; exit 1; }
xcodegen generate --quiet

rm -rf "$OUT"
mkdir -p "$OUT"

VERSION_ARGS=()
[[ -n "$VERSION" ]] && VERSION_ARGS+=("MARKETING_VERSION=$VERSION")

AUTH_ARGS=()
if [[ -n "${ASC_KEY_ID:-}" ]]; then
  AUTH_ARGS+=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID"
              -authenticationKeyIssuerID "$ASC_ISSUER_ID")
fi

case "$SIGNING" in
  adhoc)
    xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
      -derivedDataPath "$OUT/DerivedData" \
      CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= \
      CODE_SIGN_ENTITLEMENTS=Config/AdHoc.entitlements \
      RTW_APP_GROUP= RTW_KEYCHAIN_GROUP= \
      "${VERSION_ARGS[@]+"${VERSION_ARGS[@]}"}" \
      build | grep -E "error:|warning: .*sign|BUILD" || true
    APP="$OUT/DerivedData/Build/Products/Release/$APP_NAME.app"
    [[ -d "$APP" ]] || { echo "No se generó la app" >&2; exit 1; }
    ZIP_SUFFIX="-adhoc"
    ;;

  developer-id)
    : "${APPLE_TEAM_ID:?Falta APPLE_TEAM_ID}"
    xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
      -archivePath "$OUT/RedmineTimeWidget.xcarchive" \
      -allowProvisioningUpdates "${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"}" \
      DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CODE_SIGN_STYLE=Automatic \
      "${VERSION_ARGS[@]+"${VERSION_ARGS[@]}"}" \
      archive | grep -E "error:|BUILD|ARCHIVE" || true
    [[ -d "$OUT/RedmineTimeWidget.xcarchive" ]] || { echo "Falló el archive" >&2; exit 1; }

    cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>developer-id</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$APPLE_TEAM_ID</string>
</dict>
</plist>
PLIST
    xcodebuild -exportArchive -archivePath "$OUT/RedmineTimeWidget.xcarchive" \
      -exportPath "$OUT/export" -exportOptionsPlist "$OUT/ExportOptions.plist" \
      -allowProvisioningUpdates "${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"}"
    APP="$OUT/export/$APP_NAME.app"

    echo "▸ Notarizando (tarda unos minutos)…"
    ditto -c -k --keepParent "$APP" "$OUT/notarize.zip"
    if [[ -n "${NOTARY_PROFILE:-}" ]]; then
      xcrun notarytool submit "$OUT/notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait
    else
      xcrun notarytool submit "$OUT/notarize.zip" --key "$ASC_KEY_PATH" \
        --key-id "$ASC_KEY_ID" --issuer "$ASC_ISSUER_ID" --wait
    fi
    xcrun stapler staple "$APP"
    rm "$OUT/notarize.zip"
    ZIP_SUFFIX=""
    ;;

  *) echo "SIGNING desconocido: $SIGNING" >&2; exit 1 ;;
esac

echo "▸ Firma:"
codesign --verify --deep --strict --verbose=2 "$APP"
codesign -dv "$APP" 2>&1 | grep -E "Identifier|Authority|Signature|TeamIdentifier" || true

if [[ -z "$VERSION" ]]; then
  VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
fi
ZIP="$OUT/RedmineTimeWidget-$VERSION$ZIP_SUFFIX.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
echo "▸ Listo: $ZIP"
[[ -n "${GITHUB_OUTPUT:-}" ]] && { echo "zip=$ZIP"; echo "signing=$SIGNING"; } >> "$GITHUB_OUTPUT"
exit 0
