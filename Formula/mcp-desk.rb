cask "mcp-desk" do
  version "0.1.0"
  sha256 "22a332991443ef0b70d4e3e5c267596cc16a076abc770f0bc53c91b98666fb59"

  url "https://github.com/YOUR_GITHUB_USERNAME/mcp-desk/releases/download/v#{version}/MCPDesk-#{version}.zip"
  name "MCP Desk"
  desc "Native macOS control panel for MCP servers"
  homepage "https://github.com/YOUR_GITHUB_USERNAME/mcp-desk"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sequoia"
  depends_on arch: :arm64

  app "MCPDesk.app"

  zap trash: "~/.mcp-desk"
end