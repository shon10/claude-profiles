# Homebrew formula. Install with:
#   brew tap shon10/claude-profiles https://github.com/shon10/claude-profiles
#   brew install claude-profiles
class ClaudeProfiles < Formula
  desc "Run more than one Claude desktop account side by side on macOS"
  homepage "https://github.com/shon10/claude-profiles"
  url "https://github.com/shon10/claude-profiles/archive/refs/tags/v0.1.1.tar.gz"
  sha256 "2dc1def2a871a398ddbeefe6dfce63b50aa5158bca48b2e8f3274f531d0e685b"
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
