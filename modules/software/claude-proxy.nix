# Points `claude` (terminal and T3 Code) at CLIProxyAPI on the homeserver
# (home-server repo, modules/cliproxyapi.nix), which spreads requests over several subscriptions.
#
#   claude          through the proxy; the API key comes from the login keyring
#   claude-direct   the plain CLI with its own /login
#
# Falls back to the direct login, with a note on stderr, when the proxy is unreachable or
# no key is stored. The key is in the login keyring, not the vault (operator's choice): it only
# opens our own proxy, and T3 Code starts `claude` in the background, where a vault dialog
# would keep popping up. Store it once per PC:
#   ssh -i ~/.ssh/homeserver jesco@homeserver sudo cat /run/secrets/cliproxyapi/api-key \
#     | secret-tool store --collection=/org/freedesktop/secrets/collection/login --label="CLIProxyAPI key" service cliproxyapi name api-key
{ pkgs, vars, ... }:
let
  baseUrl = "https://llm.home.jesco.dev";
in
{
  home-manager.users.${vars.username}.home.packages = [ pkgs.libsecret ];  # secret-tool

  # An overlay, so T3 Code's bundled `claude` is the same wrapper.
  nixpkgs.overlays = [
    (final: prev:
      let
        real = "${prev.claude-code}/bin/claude";

        claude = final.writeShellApplication {
          name = "claude";
          runtimeInputs = [ final.curl final.coreutils final.libsecret ];
          text = ''
            direct() {
              [ $# -eq 0 ] || echo "claude: $1, using the direct login" >&2
              exec ${real} "''${args[@]}"
            }
            args=("$@")

            # already configured, e.g. a claude started by claude
            [ -z "''${ANTHROPIC_BASE_URL:-}" ] || direct

            # commands that never talk to a model
            case "''${1:-}" in
              -v|--version|-h|--help|auth|doctor|install|mcp|plugin|plugins|setup-token|update|upgrade) direct ;;
            esac

            # any answer from the proxy itself counts; without a key that is a 401
            code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 4 ${baseUrl}/v1/models || true)
            [ "$code" = 401 ] || direct "proxy not reachable"

            key=$(timeout 10 secret-tool lookup service cliproxyapi name api-key) || true
            [ -n "$key" ] || direct "no proxy key in the login keyring"

            export ANTHROPIC_BASE_URL=${baseUrl}
            export ANTHROPIC_AUTH_TOKEN=$key
            # off by default behind a custom base URL; without it every MCP tool schema is sent up front
            export ENABLE_TOOL_SEARCH=''${ENABLE_TOOL_SEARCH:-true}
            exec ${real} "$@"
          '';
        };

        claude-direct = final.writeShellScriptBin "claude-direct" ''
          unset ANTHROPIC_BASE_URL ANTHROPIC_AUTH_TOKEN
          exec ${real} "$@"
        '';
      in
      {
        claude-code = final.symlinkJoin {
          name = "claude-code-proxy-${prev.claude-code.version}";
          inherit (prev.claude-code) version meta;
          paths = [ claude claude-direct ];
        };
      })
  ];
}
