cask "mcp-desk" do
  version "0.1.1"
  sha256 "654938d879ee8845e33ef74ff554c9939062966cf124c33a54670fc40b70767a"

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