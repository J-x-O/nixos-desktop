# opencode (https://opencode.ai): agent CLI on deepseek for when claude's limits kick in.
# api keys live in ~/.local/share/opencode/auth.json (written by `/connect`), never in the store.
# MCP servers are enabled per project via `mcp-ws` (see mcp.nix), not here.
{ vars, ... }: {
  home-manager.users.${vars.username}.programs.opencode = {
    enable = true;
    settings = {
      model = "deepseek/deepseek-v4-pro";
      small_model = "deepseek/deepseek-flash";
    };
  };
}
