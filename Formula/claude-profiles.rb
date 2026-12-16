# Homebrew formula. Install with:
#   brew tap shon10/claude-profiles https://github.com/shon10/claude-profiles
#   brew install claude-profiles
class ClaudeProfiles < Formula
  desc "Run more than one Claude desktop account side by side on macOS"
  homepage "https://github.com/shon10/claude-profiles"
  url "https://github.com/shon10/claude-profiles/archive/refs/tags/v0.1.4.tar.gz"
  sha256 "e6ccba7e1936c5281c4a2c9057ce57820ad6a0a0223130cfb4b03aa65747ecac"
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
