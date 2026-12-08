# MCP servers are off by default and switched on per workspace.
#
# Every server's tool list and instructions go into the prompt of every session *and* every
# subagent (~10k tokens for all craft apps + aseprite), so nothing is registered globally.
# Modules add servers to `myHome.mcp.servers`; each gets a launcher at a stable path
# (~/.local/share/mcp-servers/<name>, re-pointed on every switch), and `mcp-ws` turns them on
# for the current workspace (git root, else cwd):
#
#   mcp-ws                      # status: available servers, which are on here
#   mcp-ws on photocraft solidcraft
#   mcp-ws off photocraft       # or: mcp-ws off all
#
# Claude Code: local scope (~/.claude.json projects.<root>.mcpServers; private, not in the repo).
#   Claude keys that by the directory `claude` was started in, so start it at the workspace root.
# opencode: <root>/opencode.json `mcp` entries (gitignore it if the repo is shared).
{ vars, pkgs, lib, config, ... }:
let
  cfg = config.myHome.mcp;
  dir = ".local/share/mcp-servers";

  launchers = lib.mapAttrs (name: s:
    pkgs.writeShellScript "mcp-${name}" ''exec ${lib.escapeShellArgs ([ s.command ] ++ s.args)} "$@"''
  ) cfg.servers;

  mcp-ws = pkgs.writeShellApplication {
    name = "mcp-ws";
    runtimeInputs = [ pkgs.jq pkgs.git pkgs.coreutils pkgs.findutils pkgs.gnugrep ];
    # SC2016: jq programs are single-quoted on purpose; SC2094: put() buffers stdin to a tmp file before writing
    excludeShellChecks = [ "SC2016" "SC2094" ];
    text = ''
      dir="$HOME/${dir}"
      root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
      claude="$HOME/.claude.json"
      oc="$root/opencode.json"

      available() { find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | sort; }

      # writes stdin to $1 in place (same inode; claude keeps ~/.claude.json open)
      put() { local tmp; tmp=$(mktemp); cat > "$tmp" && cat "$tmp" > "$1"; rm -f "$tmp"; }

      status() {
        echo "workspace: $root"
        local on_c="" on_o=""
        [ -s "$claude" ] && on_c=$(jq -r --arg p "$root" '.projects[$p].mcpServers // {} | keys[]' "$claude")
        [ -s "$oc" ] && on_o=$(jq -r '.mcp // {} | keys[]' "$oc")
        printf '%-14s %-8s %s\n' server claude opencode
        for n in $(available); do
          printf '%-14s %-8s %s\n' "$n" \
            "$(grep -qx "$n" <<<"$on_c" && echo on || echo -)" \
            "$(grep -qx "$n" <<<"$on_o" && echo on || echo -)"
        done
      }

      cmd=''${1:-status}
      [ $# -gt 0 ] && shift
      case "$cmd" in
        status|ls|list) status; exit 0 ;;
        on|enable|off|disable) ;;
        *) echo "usage: mcp-ws [status | on <name...|all> | off <name...|all>]" >&2; exit 1 ;;
      esac
      [ $# -gt 0 ] || { echo "mcp-ws $cmd: name servers or 'all' (see: mcp-ws)" >&2; exit 1; }

      names=()
      for n in "$@"; do
        if [ "$n" = all ]; then
          mapfile -t -O "''${#names[@]}" names < <(available)
        elif [ -e "$dir/$n" ] || [[ "$cmd" = off || "$cmd" = disable ]]; then
          names+=("$n")
        else
          echo "unknown server: $n (available: $(available | tr '\n' ' '))" >&2; exit 1
        fi
      done

      [ -s "$claude" ] || echo '{}' > "$claude"
      if [ -f "$root/opencode.jsonc" ] && [ ! -f "$oc" ]; then
        echo "note: $root/opencode.jsonc exists, leaving opencode alone (jq can't edit jsonc)" >&2
        oc=""
      fi

      case "$cmd" in
        on|enable)
          jq --arg p "$root" --arg d "$dir" --args '
            .projects[$p].mcpServers += (reduce $ARGS.positional[] as $n ({};
              .[$n] = {type: "stdio", command: "\($d)/\($n)", args: []}))
          ' "''${names[@]}" < "$claude" | put "$claude"
          if [ -n "$oc" ]; then
            [ -s "$oc" ] || echo '{"$schema": "https://opencode.ai/config.json"}' > "$oc"
            jq --arg d "$dir" --args '
              .mcp += (reduce $ARGS.positional[] as $n ({};
                .[$n] = {type: "local", command: ["\($d)/\($n)"], enabled: true}))
            ' "''${names[@]}" < "$oc" | put "$oc"
          fi
          ;;
        off|disable)
          jq --arg p "$root" --args '
            if .projects[$p].mcpServers then
              .projects[$p].mcpServers |= with_entries(select(.key as $k | $ARGS.positional | index($k) | not))
            else . end
          ' "''${names[@]}" < "$claude" | put "$claude"
          if [ -n "$oc" ] && [ -s "$oc" ]; then
            jq --args '
              if .mcp then .mcp |= with_entries(select(.key as $k | $ARGS.positional | index($k) | not)) else . end
              | if .mcp == {} then del(.mcp) else . end
            ' "''${names[@]}" < "$oc" | put "$oc"
            # drop the file again if mcp-ws was all that was in it
            if [ "$(jq -c 'del(."$schema")' "$oc")" = "{}" ]; then rm "$oc"; fi
          fi
          ;;
      esac
      status
      echo "(restart claude / opencode in this workspace to pick it up)"
    '';
  };
in {
  options.myHome.mcp.servers = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        command = lib.mkOption { type = lib.types.str; };
        args = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
      };
    });
    default = { };
    description = "MCP servers that `mcp-ws on <name>` can enable per workspace. None are enabled globally.";
  };

  config.home-manager.users.${vars.username} = {
    home.packages = [ mcp-ws ];
    home.file = lib.mapAttrs' (name: l: lib.nameValuePair "${dir}/${name}" { source = l; }) launchers;

    # earlier generations registered the servers globally (user scope); drop every user-scope
    # server that points into the store, so only per-workspace ones remain
    home.activation.claudeMcpUserScopeCleanup = {
      after = [ "writeBoundary" ];
      before = [ ];
      data = ''
        f="$HOME/.claude.json"
        if [ -s "$f" ]; then
          tmp=$(mktemp)
          ${lib.getExe pkgs.jq} '
            if .mcpServers then .mcpServers |= with_entries(select((.value.command // "") | startswith("/nix/store/") | not)) else . end
          ' "$f" > "$tmp" && cat "$tmp" > "$f"
          rm -f "$tmp"
        fi
      '';
    };
  };
}
