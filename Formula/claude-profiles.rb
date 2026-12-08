# Homebrew formula. Install with:
#   brew tap shon10/claude-profiles https://github.com/shon10/claude-profiles
#   brew install claude-profiles
class ClaudeProfiles < Formula
  desc "Run more than one Claude desktop account side by side on macOS"
  homepage "https://github.com/shon10/claude-profiles"
  url "https://github.com/shon10/claude-profiles/archive/refs/tags/v0.1.2.tar.gz"
  sha256 "ec7117761ec93a36f243694f47c99314d2267894210481fa2482a227206470b9"
  license "MIT"
  head "https://github.com/shon10/claude-profiles.git", branch: "main"

  depends_on :macos

  def install
    bin.install "bin/claude-profiles"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/claude-profiles --version")
  end
end
