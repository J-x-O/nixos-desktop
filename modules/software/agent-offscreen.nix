# `agent-offscreen`: let agents open GUI apps and screenshot them without touching the user's screens.
# Hyprland makes a headless output (AGENTSHOT) far away from the real monitors (the cursor can't
# reach it), apps start on its workspace with `silent` (no focus change), and grim captures it.
# A hidden special workspace doesn't work for this: Hyprland doesn't render it, so grim gets nothing.
# The rule that agents must use this lives in agent-memory.nix.
{ vars, pkgs, ... }: let
  agent-offscreen = pkgs.writeShellApplication {
    name = "agent-offscreen";
    runtimeInputs = with pkgs; [ jq grim coreutils ];
    # hyprctl comes from the running Hyprland on PATH, so it matches the compositor version
    text = ''
      OUT=AGENTSHOT
      WS=name:agentshot

      usage() {
        cat <<'EOF'
      agent-offscreen: run GUI apps on a hidden headless Hyprland monitor and screenshot them.

        agent-offscreen start                 create the hidden monitor (idempotent)
        agent-offscreen run CMD [ARGS...]     start CMD on it, without focus; prints nothing
        agent-offscreen windows               list windows on it (address, class, title)
        agent-offscreen shot FILE.png [MATCH] screenshot the whole monitor, or the first window
                                              whose class or title contains MATCH
        agent-offscreen stop                  close its windows (the monitor stays: removing a
                                              monitor moves the user's focus)

      Never launch an app as a normal window for screenshots; always go through this.
      EOF
      }

      exists() { hyprctl monitors -j | jq -e --arg o "$OUT" 'any(.[]; .name == $o)' >/dev/null; }

      start() {
        # far from the real monitors, so the cursor and new windows never end up there
        hyprctl eval "hl.monitor({ output = \"$OUT\", mode = \"1920x1080@60\", position = \"20000x20000\", scale = 1 })" >/dev/null
        hyprctl eval "hl.workspace_rule({ workspace = \"$WS\", monitor = \"$OUT\", default = true })" >/dev/null
        if ! exists; then
          hyprctl output create headless "$OUT" >/dev/null
          for _ in $(seq 50); do exists && break; sleep 0.1; done
        fi
        exists || { echo "agent-offscreen: could not create $OUT" >&2; exit 1; }
      }

      ws_windows() {
        hyprctl clients -j | jq --arg o "$OUT" --argjson m \
          "$(hyprctl monitors -j | jq --arg o "$OUT" '.[] | select(.name == $o) | .id')" \
          '[.[] | select(.monitor == $m)]'
      }

      cmd=''${1:-}; shift || true
      case "$cmd" in
        start) start ;;
        run)
          [ $# -gt 0 ] || { usage >&2; exit 2; }
          start
          line=$(printf '%q ' "$@")
          # Lua long string: no escaping needed unless the command contains ]==]
          hyprctl eval "hl.exec_cmd([==[$line]==], { workspace = \"$WS silent\", no_initial_focus = true, focus_on_activate = false })" >/dev/null
          ;;
        windows)
          exists || exit 0
          ws_windows | jq -r '.[] | "\(.address)\t\(.class)\t\(.title)"'
          ;;
        shot)
          [ $# -ge 1 ] || { usage >&2; exit 2; }
          exists || { echo "agent-offscreen: not started" >&2; exit 1; }
          file=$1; match=''${2:-}
          if [ -z "$match" ]; then
            grim -o "$OUT" "$file"
          else
            geo=$(ws_windows | jq -r --arg m "$match" \
              'first(.[] | select((.class | contains($m)) or (.title | contains($m)))) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
            [ -n "$geo" ] || { echo "agent-offscreen: no window matching '$match'" >&2; exit 1; }
            grim -g "$geo" "$file"
          fi
          echo "$file"
          ;;
        stop)
          exists || exit 0
          # only close the windows; the output stays for the session, since removing it moves
          # monitor focus (and would push leftover windows onto the user's screens)
          for addr in $(ws_windows | jq -r '.[].address'); do
            hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"address:$addr\" }))" >/dev/null || true
          done
          for _ in $(seq 50); do [ "$(ws_windows | jq length)" = 0 ] && break; sleep 0.1; done
          for pid in $(ws_windows | jq -r '.[].pid'); do kill "$pid" 2>/dev/null || true; done
          ;;
        *) usage; [ -z "$cmd" ] || [ "$cmd" = -h ] || [ "$cmd" = --help ] || exit 2 ;;
      esac
    '';
  };
in {
  home-manager.users.${vars.username}.home.packages = [ agent-offscreen ];
}
