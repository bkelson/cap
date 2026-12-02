#!/bin/bash
# Writes the update list (appcast.xml) that Cap reads to find new versions.
#
#   scripts/make-appcast.sh dist/Cap-1.2.0.dmg [notes.html]
#
# What it does: reads the version and build number from inside the installer, signs the installer with the update key
# (the private key lives in the login Keychain: see generate_keys in Sparkle's bin folder), checks the signature, and
# writes dist/appcast.xml. The installer itself is served from the GitHub release, so the list points there.
# Publishing: copy dist/appcast.xml to the root of the website repo as appcast.xml (it is served at
# https://cap.kelson.ai/appcast.xml). Do this AFTER the GitHub release exists, never before.
# ALLOW_TEST_FEED=1 skips the real-feed-address check (only for trying the script on a test build).
# notes.html (optional): a small HTML fragment shown in the update window. Without it the window links to the release page.
set -euo pipefail
cd "$(dirname "$0")/.."

DMG="${1:?usage: scripts/make-appcast.sh dist/Cap-<version>.dmg [notes.html]}"
NOTES="${2:-}"
SIGN=".build/artifacts/sparkle/Sparkle/bin/sign_update"
[ -x "$SIGN" ] || { echo "ERROR: $SIGN not found (run swift build first)"; exit 1; }
[ -f "$DMG" ] || { echo "ERROR: $DMG not found"; exit 1; }

MOUNT=$(mktemp -d)
hdiutil attach -nobrowse -readonly -mountpoint "$MOUNT" "$DMG" >/dev/null
trap 'hdiutil detach "$MOUNT" >/dev/null 2>&1 || true' EXIT
PLIST="$MOUNT/Cap.app/Contents/Info.plist"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
MINOS=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$PLIST" 2>/dev/null || echo "13.0")
FEED=$(/usr/libexec/PlistBuddy -c "Print :SUFeedURL" "$PLIST")
hdiutil detach "$MOUNT" >/dev/null; trap - EXIT

[ "$FEED" = "https://cap.kelson.ai/appcast.xml" ] || [ -n "${ALLOW_TEST_FEED:-}" ] || { echo "ERROR: this installer's feed address is $FEED, not the real one. Build the release without the CAP_FEED_URL test setting."; exit 1; }

SIG_LINE=$("$SIGN" "$DMG")
ED=$(echo "$SIG_LINE" | sed -E 's/.*edSignature="([^"]+)".*/\1/')
LEN=$(stat -f %z "$DMG")
"$SIGN" --verify "$DMG" "$ED" >/dev/null || { echo "ERROR: the signature does not verify"; exit 1; }

FILE=$(basename "$DMG")
URL="https://github.com/bkelson/cap/releases/download/v$VERSION/$FILE"
DATE=$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")
if [ -n "$NOTES" ]; then BODY=$(cat "$NOTES"); else BODY="<p>Cap $VERSION. See the <a href=\"https://github.com/bkelson/cap/releases/tag/v$VERSION\">release notes</a>.</p>"; fi

cat > dist/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Cap</title>
    <link>https://cap.kelson.ai/</link>
    <description>Updates for Cap, a usage tracker thingy for Claude.</description>
    <language>en</language>
    <item>
      <title>Cap $VERSION</title>
      <pubDate>$DATE</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$MINOS</sparkle:minimumSystemVersion>
      <description><![CDATA[$BODY]]></description>
      <enclosure url="$URL" length="$LEN" type="application/octet-stream" sparkle:edSignature="$ED"/>
    </item>
  </channel>
</rss>
XML
xmllint --noout dist/appcast.xml
echo "wrote dist/appcast.xml for Cap $VERSION (build $BUILD), $LEN bytes"
echo "installer URL in the list: $URL"
echo "SHA-256: $(shasum -a 256 "$DMG" | cut -d' ' -f1)"
