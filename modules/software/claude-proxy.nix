# Points `claude` (terminal and T3 Code) at CLIProxyAPI on the homeserver
# (home-server repo, modules/cliproxyapi.nix), which spreads requests over several subscriptions.
#
#   claude          through the proxy; the API key comes from the vault, so it may ask for the vault password
#   claude-direct   the plain CLI with its own /login
#
# Falls back to the direct login, with a note on stderr, when the proxy is unreachable,
# no key is stored, or the vault dialog is dismissed. Store the key once per PC:
#   ssh -i ~/.ssh/homeserver jesco@homeserver sudo cat /run/secrets/cliproxyapi/api-key \
#     | vault store "Agent token: cliproxyapi" service=agents name=cliproxyapi
{ vars, ... }:
let
  baseUrl = "https://llm.home.jesco.dev";
  vault = "/etc/profiles/per-user/${vars.username}/bin/vault";
in
{
  # An overlay, so T3 Code's bundled `claude` is the same wrapper.
  nixpkgs.overlays = [
    (final: prev:
      let
        real = "${prev.claude-code}/bin/claude";

        claude = final.writeShellApplication {
          name = "claude";
          runtimeInputs = [ final.curl final.coreutils ];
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

            ${vault} has service=agents name=cliproxyapi 2>/dev/null || direct "no proxy key in the vault"

            # T3 Code checks the account in the background with this flag: never open a dialog for it
            for a in "$@"; do
              if [ "$a" = --no-session-persistence ] && [ "$(${vault} status)" != unlocked ]; then
                direct "vault locked"
              fi
            done

            key=$(timeout 120 ${vault} get service=agents name=cliproxyapi) || direct "vault not unlocked"
            [ -n "$key" ] || direct "empty proxy key"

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
