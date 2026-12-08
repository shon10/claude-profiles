# Homebrew formula. Install with:
#   brew tap shon10/claude-profiles https://github.com/shon10/claude-profiles
#   brew install claude-profiles
class ClaudeProfiles < Formula
  desc "Run more than one Claude desktop account side by side on macOS"
  homepage "https://github.com/shon10/claude-profiles"
  url "https://github.com/shon10/claude-profiles/archive/refs/tags/v0.1.2.tar.gz"
  sha256 "e54f931d73d323e2c96ad2c62858c5a4632e5721276d59ea50d31f96edeacd03"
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
