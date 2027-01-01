#!/bin/bash
# Packages a release build and (with --publish) uploads it to the public releases repo
# and updates the Homebrew cask in the public tap.
#
# Usage (from macos/):
#   ./release.sh                 run tests, build, zip, write build/deepseek-balance.rb
#   ./release.sh --publish       also create/update the GitHub release and cask
#   VERSION=1.1.0 ./release.sh   override the version (default: Info.plist)
#
# Kept separate from install.sh: install.sh is for local development, release.sh for tap users.
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)}"
RELEASES_REPO="kmaryanski/deepseek-balance-releases"
TAP_REPO="kmaryanski/homebrew-tap"
ZIP_NAME="DeepSeekBalance-$VERSION.zip"
ZIP="build/$ZIP_NAME"
PUBLISH=0
for arg in "$@"; do
    case "$arg" in
        --publish) PUBLISH=1 ;;
        *) echo "usage: ./release.sh [--publish]" >&2; exit 2 ;;
    esac
done

echo "==> Tests"
swift test

echo "==> Building $VERSION"
./build.sh

echo "==> Packaging $ZIP_NAME"
rm -f "$ZIP" "$ZIP.sha256"
# --norsrc/--noextattr keep AppleDouble (._*) files out of the archive.
ditto -c -k --norsrc --noextattr --keepParent "build/DeepSeekBalance.app" "$ZIP"
SHA=$(shasum -a 256 "$ZIP" | awk '{print $1}')
printf '%s  %s\n' "$SHA" "$ZIP_NAME" > "$ZIP.sha256"
echo "sha256: $SHA"

CASK_PATH="build/deepseek-balance.rb"
cat > "$CASK_PATH" <<EOF
cask "deepseek-balance" do
  version "$VERSION"
  sha256 "$SHA"

  url "https://github.com/$RELEASES_REPO/releases/download/v#{version}/DeepSeekBalance-#{version}.zip"
  name "DeepSeek API Balance"
  desc "Menu bar app that monitors your DeepSeek API balance"
  homepage "https://github.com/$RELEASES_REPO"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :ventura
  depends_on arch: :arm64

  app "DeepSeekBalance.app"

  uninstall quit: "com.kmaryanski.deepseekapibalance2"

  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/DeepSeekBalance.app"]
  end

  caveats <<~EOS
    DeepSeek API Balance is ad-hoc signed and not notarized. This cask clears the
    quarantine flag so it launches without a Gatekeeper prompt. If macOS still blocks
    it, allow DeepSeekBalance in System Settings -> Privacy & Security -> Open Anyway.
    Homebrew 7 also needs this tap trusted once: brew trust kmaryanski/tap
  EOS

  zap trash: [
    "~/Library/Application Support/DeepSeekBalance",
    "~/Library/Caches/com.kmaryanski.deepseekapibalance2",
    "~/Library/HTTPStorages/com.kmaryanski.deepseekapibalance2",
    "~/Library/Preferences/com.kmaryanski.deepseekapibalance2.plist",
    "~/Library/Saved Application State/com.kmaryanski.deepseekapibalance2.savedState",
    "~/Library/Caches/com.kmaryanski.deepseekapibalance",
    "~/Library/HTTPStorages/com.kmaryanski.deepseekapibalance",
    "~/Library/Preferences/com.kmaryanski.deepseekapibalance.plist",
    "~/Library/Saved Application State/com.kmaryanski.deepseekapibalance.savedState",
  ]
end
EOF
echo "==> Wrote $CASK_PATH"

if [ "$PUBLISH" -ne 1 ]; then
    echo "(local only; pass --publish to upload the release and update the cask)"
    exit 0
fi

command -v gh >/dev/null || { echo "error: gh is required for --publish" >&2; exit 1; }
gh auth status >/dev/null

echo "==> Publishing GitHub release v$VERSION to $RELEASES_REPO"
if gh release view "v$VERSION" --repo "$RELEASES_REPO" >/dev/null 2>&1; then
    echo "error: release v$VERSION already exists in $RELEASES_REPO." >&2
    echo "       Bump CFBundleShortVersionString in Resources/Info.plist for a new release;" >&2
    echo "       replacing assets under the same tag can serve stale cached downloads." >&2
    exit 1
fi
gh release create "v$VERSION" "$ZIP" "$ZIP.sha256" --repo "$RELEASES_REPO" \
    --title "DeepSeek API Balance $VERSION" \
    --notes "macOS build of DeepSeek API Balance $VERSION (Apple Silicon, macOS 13+)."

echo "==> Updating Casks/deepseek-balance.rb in $TAP_REPO"
B64=$(base64 < "$CASK_PATH" | tr -d '\n')
CASK_REMOTE="repos/$TAP_REPO/contents/Casks/deepseek-balance.rb"
EXISTING_SHA=$(gh api "$CASK_REMOTE" --jq .sha 2>/dev/null || true)
if [ -n "$EXISTING_SHA" ]; then
    gh api -X PUT "$CASK_REMOTE" \
        -f message="Update deepseek-balance to $VERSION" \
        -f content="$B64" -f sha="$EXISTING_SHA" --jq .commit.html_url
else
    gh api -X PUT "$CASK_REMOTE" \
        -f message="Add deepseek-balance $VERSION" \
        -f content="$B64" --jq .commit.html_url
fi

echo "Published. Install with:"
echo "  brew tap kmaryanski/tap && brew install --cask deepseek-balance"
