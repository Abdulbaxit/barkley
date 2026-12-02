# Homebrew cask for Barkley. It lives in its own tap repository, Abdulbaxit/homebrew-barkley,
# as Casks/barkley.rb, so people can run: brew install --cask abdulbaxit/barkley/barkley
# For each release, set the version and the sha256 that scripts/release.sh prints.
cask "barkley" do
  version "0.5.1"
  sha256 "1129a5472450a4718a25a517890157a8f390a5627de0f4577908b26553710630"

  url "https://github.com/Abdulbaxit/barkley/releases/download/v#{version}/Barkley-#{version}.zip"
  name "Barkley"
  desc "Tiny robot companion for the MacBook Touch Bar, with Claude Code status"
  homepage "https://github.com/Abdulbaxit/barkley"

  depends_on macos: :monterey

  app "Barkley.app"

  uninstall quit: "io.github.abdulbaxit.barkley"

  zap trash: [
    "~/Library/Application Support/Barkley",
    "~/Library/Preferences/io.github.abdulbaxit.barkley.plist",
  ]

  caveats <<~EOS
    Barkley isn't notarized. If macOS says it can't be opened, open
    System Settings → Privacy & Security and choose Open Anyway.

    Before uninstalling, choose Disconnect in Barkley's Settings > Claude Code, so
    its hooks are taken out of ~/.claude/settings.json.
  EOS
end
