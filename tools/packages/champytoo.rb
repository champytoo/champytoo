# For Homebrew: this belongs in the folder `Casks` of a repository `champytoo/homebrew-tap`, with the
# version and the checksum of each release. `docs/CONTRIBUTING.md` says more.
cask "champytoo" do
  version "0.9.0"
  sha256 "THE CHECKSUM OF THE .DMG, FROM SHA256SUMS.TXT OF THE RELEASE"

  url "https://github.com/champytoo/champytoo/releases/download/v#{version}/ChampyToo-#{version}-macos.dmg"
  name "ChampyToo"
  desc "Port of the football management game Championship Manager 97/98"
  homepage "https://github.com/champytoo/champytoo"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on :macos

  app "ChampyToo.app"

  zap trash: "~/Library/Application Support/champytoo"

  caveats <<~EOS
    You need your own copy of Championship Manager 97/98, with its patch v2.93.
    Choose "Import Game Data" on the first menu, and then its folder.
  EOS
end
