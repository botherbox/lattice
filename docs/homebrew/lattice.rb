# Homebrew Cask for Lattice.
#
# This file belongs in a separate tap repository named
# `botherbox/homebrew-tap`, at path `Casks/lattice.rb`.
# Users then install with:
#   brew tap botherbox/tap
#   brew install --cask botherbox/tap/lattice
#
# For each new release, update `version` and `sha256`
# (the checksum is published next to the zip on the GitHub Release).
cask "lattice" do
  version "0.1.0"
  sha256 "REPLACE_WITH_SHA256_FROM_RELEASE"

  url "https://github.com/botherbox/lattice/releases/download/v#{version}/Lattice-#{version}.zip"
  name "Lattice"
  desc "Native paged app launcher for macOS 26 and later"
  homepage "https://github.com/botherbox/lattice"

  depends_on macos: ">= :tahoe"
  depends_on arch: :arm64

  app "Lattice.app"

  caveats <<~EOS
    Lattice is not notarized yet. On first launch, if macOS blocks it:
      1. Double-click Lattice.app and click Done.
      2. Open System Settings > Privacy & Security > Security,
         then click "Open Anyway" for Lattice.
    Or run:
      xattr -dr com.apple.quarantine /Applications/Lattice.app
  EOS

  zap trash: [
    "~/Library/Application Support/Lattice",
  ]
end
