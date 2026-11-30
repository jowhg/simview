#!/bin/zsh
# Prints the Sparkle appcast of a release: one item, the zip signed with SimView's EdDSA key, with the version's
# section of CHANGELOG.md as release notes. The release workflow uploads it as appcast.xml next to the zip, so
# https://github.com/jowhg/simview/releases/latest/download/appcast.xml (SUFeedURL) always points to the newest.
#
#   VERSION=1.2.3 packaging/appcast.sh dist/SimView-1.2.3.zip > dist/appcast.xml
#
# The private key comes from $SPARKLE_PRIVATE_KEY (the GitHub secret), else from the login Keychain (account
# "simview", see app/Info.plist). DOWNLOAD_URL overrides the zip's URL, to try a feed locally.
# Needs build/Sparkle-*/ (run ./build.sh first) and, for the release notes, gh.
set -euo pipefail
cd "$(dirname "$0")/.."
zip=$1
: ${VERSION:?set VERSION}
url=${DOWNLOAD_URL:-https://github.com/jowhg/simview/releases/download/v$VERSION/$(basename "$zip")}
sign_update=(build/Sparkle-*/bin/sign_update)

if [[ -n "${SPARKLE_PRIVATE_KEY:-}" ]]; then
  enclosure=$(print -r -- "$SPARKLE_PRIVATE_KEY" | $sign_update[1] --ed-key-file - "$zip")
else
  enclosure=$($sign_update[1] --account simview "$zip")
fi
[[ $enclosure == *'sparkle:edSignature="'* ]] || { echo "appcast.sh: signing failed" >&2; exit 1; }

# The "## 1.2.3 — date" section of CHANGELOG.md, as HTML.
notes=$(awk -v v="$VERSION" '/^## /{p = ($2 == v); next} p' CHANGELOG.md)
[[ -n $notes ]] || { echo "appcast.sh: no \"## $VERSION\" section in CHANGELOG.md" >&2; exit 1; }
notes=$(print -r -- "$notes" | gh api markdown -F text=@- -f mode=gfm)

cat <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>SimView</title>
    <item>
      <title>SimView $VERSION</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$VERSION</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" app/Info.plist)</sparkle:minimumSystemVersion>
      <description><![CDATA[$notes]]></description>
      <enclosure url="$url" type="application/octet-stream" $enclosure />
    </item>
  </channel>
</rss>
EOF
