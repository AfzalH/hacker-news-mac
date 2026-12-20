# Hacker News for Mac

[Download the notarized DMG for Apple Silicon](https://www.srizon.com/hacker-news) · [MIT license](LICENSE)

An independent open-source project by Srizon, unaffiliated with Y Combinator.

A native, read-only SwiftUI reader for macOS 14 and later. With the Xcode command line tools installed, run `./build.sh` and then `open "Hacker News.app"`. The build targets the current Mac architecture and signs the bundle locally.

Top uses Algolia’s front page with ranking from the Hacker News Firebase API when available. New, Ask and Show use Algolia’s latest submissions. Search filters Ask and Show by category and Saved locally. Each feed shows one batch of up to 60 stories. Feed snapshots and bookmarks are stored in UserDefaults. The last 15 discussions stay in memory while the app runs.

- ⌘F focuses search. Escape clears it.
- ⌘↑ and ⌘↓ move between stories.
- ⌘D toggles a bookmark.
- ⌘O opens the source in your browser.
- ⌘R refreshes the feed and discussion.
- Click a comment header to fold its thread.

Run the live network smoke test with `swiftc Sources/Data.swift Tests/Smoke.swift -o /tmp/hn-smoke && /tmp/hn-smoke`.

## Developer ID release

Run `./build.sh`, then copy the fresh app into an empty release directory with `mkdir -p dist && ditto "Hacker News.app" "dist/Hacker News.app"`. Run `./scripts/sign.sh` with a Developer ID Application identity available. Set `SIGNING_IDENTITY` and `SIGNING_KEYCHAIN` to select a specific certificate and keychain.

Run `./scripts/notarize.sh` to submit to Apple using the saved `vBoard-Notary` profile (override with `NOTARY_PROFILE`). Pass an existing submission ID to resume with the same signed build. After acceptance, the script staples the app, creates a ZIP and SHA-256 checksum in `dist`, and verifies the extracted archive with Gatekeeper.

## Srizon disk image

The public download is [Hacker News for Mac](https://www.srizon.com/hacker-news). Build the disk image from the stapled app above. Use a new version for each release to keep published downloads immutable.

```bash
set -e
version=$(plutil -extract CFBundleShortVersionString raw -o - "dist/Hacker News.app/Contents/Info.plist")
dmg="dist/Hacker-News-$version.dmg"
test ! -e "$dmg"
xcrun stapler validate "dist/Hacker News.app"
uvx dmgbuild -s scripts/dmg.py "Hacker News" "$dmg"
codesign --timestamp --sign "${SIGNING_IDENTITY:-Developer ID Application}" "$dmg"
xcrun notarytool submit "$dmg" -p "${NOTARY_PROFILE:-vBoard-Notary}" --wait
xcrun stapler staple "$dmg"
xcrun stapler validate "$dmg"
spctl -a -t open --context context:primary-signature -vv "$dmg"
(cd dist && shasum -a 256 "Hacker-News-$version.dmg" > "Hacker-News-$version.dmg.sha256")
```

Mount the image and verify the app and Applications shortcut. Publish the DMG and its matching checksum together in Srizon’s public hacker-news directory, and update both landing page links.
