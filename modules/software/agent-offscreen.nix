# `agent-offscreen`: let agents open GUI apps and screenshot them without touching the user's screens.
# Hyprland makes a headless output (AGENTSHOT) far away from the real monitors (the cursor can't
# reach it), apps start on its workspace with `silent` (no focus change), and grim captures it.
# A hidden special workspace doesn't work for this: Hyprland doesn't render it, so grim gets nothing.
# The rule that agents must use this lives in agent-memory.nix.
{ vars, pkgs, ... }: let
  agent-offscreen = pkgs.writeShellApplication {
    name = "agent-offscreen";
    runtimeInputs = with pkgs; [ jq grim coreutils util-linux ];
    # hyprctl comes from the running Hyprland on PATH, so it matches the compositor version
    text = ''
      OUT=AGENTSHOT
      WS=name:agentshot
      IDLE=''${AGENT_OFFSCREEN_IDLE:-120}   # seconds without windows or use before the monitor goes away
      STATE=''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/agent-offscreen

      usage() {
        cat <<'EOF'
      agent-offscreen: run GUI apps on a hidden headless Hyprland monitor and screenshot them.

        agent-offscreen start                 create the hidden monitor (idempotent)
        agent-offscreen run [--for TIME] CMD [ARGS...]
                                              start CMD on it, without focus. CMD is killed after
                                              TIME (90, 90s, 10m, 1h; default 60s), so ask for
                                              more if startup plus screenshots take longer
        agent-offscreen windows               list windows on it (address, class, title)
        agent-offscreen shot FILE.png [MATCH] screenshot the whole monitor, or the first window
                                              whose class or title contains MATCH
        agent-offscreen stop                  close its windows; use this when done. The monitor
                                              removes itself after 2 minutes without use
        agent-offscreen remove                close all windows and remove the monitor right now.
                                              Agents never need it: the monitor is shared, so it
                                              breaks other agents' work

      Never launch an app as a normal window for screenshots; always go through this.
      EOF
      }

      exists() { hyprctl monitors -j | jq -e --arg o "$OUT" 'any(.[]; .name == $o)' >/dev/null; }

      # Serializes creating and removing the monitor; released when the subshell/fd closes
      lock() { mkdir -p "$STATE"; exec 9>"$STATE/lock"; flock 9; }
      unlock() { exec 9>&-; }
      touch_used() { mkdir -p "$STATE"; touch "$STATE/used"; }

      start() {
        touch_used
        lock
        # far from the real monitors, so the cursor and new windows never end up there
        hyprctl eval "hl.monitor({ output = \"$OUT\", mode = \"1920x1080@60\", position = \"20000x20000\", scale = 1 })" >/dev/null
        hyprctl eval "hl.workspace_rule({ workspace = \"$WS\", monitor = \"$OUT\", default = true })" >/dev/null
        if ! exists; then
          hyprctl output create headless "$OUT" >/dev/null
          for _ in $(seq 50); do exists && break; sleep 0.1; done
        fi
        exists || { echo "agent-offscreen: could not create $OUT" >&2; exit 1; }
        catch_windows
        unlock
        # started by Hyprland, so it outlives the agent's shell; a second one exits by itself
        hyprctl eval "hl.exec_cmd([==[$(realpath "$0") _reap]==])" >/dev/null
      }

      # The workspace rule of `run` only holds for the first window a command opens. A script that
      # opens an app twice would put the second one on the user's screens, so every window of a
      # process started by `run` (it inherits AGENT_OFFSCREEN=1) is sent over as it opens.
      # Installed once per Hyprland config load, which clears it.
      catch_windows() {
        hyprctl eval "
          if not _G.agent_offscreen_hook then
            _G.agent_offscreen_hook = hl.on(\"window.open\", function(w)
              local f = w and w.pid and io.open(\"/proc/\" .. w.pid .. \"/environ\", \"rb\")
              if not f then return end
              local env = \"\\0\" .. (f:read(\"a\") or \"\")
              f:close()
              if env:find(\"\\0AGENT_OFFSCREEN=1\\0\", 1, true) and not (w.workspace and w.workspace.name == \"agentshot\") then
                hl.dispatch(hl.dsp.window.move({ window = \"address:\" .. w.address, workspace = \"$WS\", follow = false }))
              end
            end)
          end" >/dev/null
      }

      # Hyprland warps the cursor to the center of another monitor whenever an output goes
      # away, so put it back, unless it was stranded on the hidden monitor
      remove_output() {
        local pos move
        pos=$(hyprctl cursorpos -j)
        hyprctl output remove "$OUT" >/dev/null
        for _ in $(seq 50); do exists || break; sleep 0.02; done
        move=$(jq -r 'select(.x < 20000 or .y < 20000) | "hl.dispatch(hl.dsp.cursor.move({ x = \(.x), y = \(.y) }))"' <<<"$pos")
        [ -z "$move" ] || hyprctl eval "$move" >/dev/null
      }

      to_seconds() {
        [[ $1 =~ ^([1-9][0-9]{0,5})([smh]?)$ ]] || { echo "agent-offscreen: bad time '$1' (use 90, 90s, 10m, 1h)" >&2; exit 2; }
        case "''${BASH_REMATCH[2]}" in
          m) echo $(( BASH_REMATCH[1] * 60 )) ;;
          h) echo $(( BASH_REMATCH[1] * 3600 )) ;;
          *) echo "''${BASH_REMATCH[1]}" ;;
        esac
      }

      # Latest time any started command may run until (epoch seconds)
      deadline() { cat "$STATE/until" 2>/dev/null || echo 0; }

      # Remove the monitor once it had no windows and no use for $IDLE seconds. `timeout` ends the
      # commands; windows of apps that detached from it are closed here once every limit has passed.
      reap() {
        mkdir -p "$STATE"
        exec 8>"$STATE/reaper"
        flock -n 8 || exit 0
        while sleep 5; do
          lock
          exists || exit 0
          if [ "$(ws_windows | jq length)" != 0 ]; then
            touch_used
            [ "$(date +%s)" -le $(( $(deadline) + 10 )) ] || close_windows
          elif [ $(( $(date +%s) - $(stat -c %Y "$STATE/used") )) -ge "$IDLE" ]; then
            remove_output
            exit 0
          fi
          unlock
        done
      }

      ws_windows() {
        hyprctl clients -j | jq --arg o "$OUT" --argjson m \
          "$(hyprctl monitors -j | jq --arg o "$OUT" '.[] | select(.name == $o) | .id')" \
          '[.[] | select(.monitor == $m)]'
      }

      close_windows() {
        for addr in $(ws_windows | jq -r '.[].address'); do
          hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"address:$addr\" }))" >/dev/null || true
        done
        for _ in $(seq 50); do [ "$(ws_windows | jq length)" = 0 ] && break; sleep 0.1; done
        for pid in $(ws_windows | jq -r '.[].pid'); do kill "$pid" 2>/dev/null || true; done
      }

      cmd=''${1:-}; shift || true
      case "$cmd" in
        start) start ;;
        run)
          secs=60
          if [ "''${1:-}" = --for ]; then
            [ $# -ge 2 ] || { usage >&2; exit 2; }
            secs=$(to_seconds "$2"); shift 2
          fi
          [ $# -gt 0 ] || { usage >&2; exit 2; }
          start
          lock
          until=$(( $(date +%s) + secs ))
          [ "$until" -le "$(deadline)" ] || echo "$until" > "$STATE/until"
          unlock
          line=$(printf '%q ' ${pkgs.coreutils}/bin/env AGENT_OFFSCREEN=1 ${pkgs.coreutils}/bin/timeout -k 5 "$secs" "$@")
          echo "agent-offscreen: will be killed after ''${secs}s (change with: run --for TIME)" >&2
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
          touch_used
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
          # the output stays for other agents and quick reruns; reap removes it when idle
          exists || exit 0
          touch_used
          close_windows
          ;;
        remove)
          # tear the output down (for before suspend): while it exists, DPMS-off and suspend
          # can leave the cursor and focus stranded on it
          lock
          exists || exit 0
          close_windows   # leftover windows would land on the user's screens
          remove_output
          ;;
        _reap) reap ;;
        *) usage; [ -z "$cmd" ] || [ "$cmd" = -h ] || [ "$cmd" = --help ] || exit 2 ;;
      esac
    '';
  };
in {
  home-manager.users.${vars.username}.home.packages = [ agent-offscreen ];
}
