cask "mcp-desk" do
  version "0.1.0"
  sha256 "e61314c1ee6978183fd30bb9b8adc0f30825ed1381ba2e0e9c6748dab128ed5b"

  url "https://github.com/xprwx92k2k-commits/mcp-desk/releases/download/v#{version}/MCPDesk-#{version}.zip"
  name "MCP Desk"
  desc "Native macOS control panel for MCP servers"
  homepage "https://github.com/xprwx92k2k-commits/mcp-desk"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sequoia"
  depends_on arch: :arm64

  app "MCPDesk.app"

  zap trash: "~/.mcp-desk"
end