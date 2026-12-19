#shared gui apps
{ vars, inputs, pkgs, lib, config, ... }: {
  options.myHome.packages.enable = lib.mkEnableOption "shared packages" // { default = true; };

  config = lib.mkIf config.myHome.packages.enable {
    # nixpkgs (pinned and master) is still on t3code 0.1.8. PR #589125 bumps it to 0.1.15
    # with a packaging rewrite (native capture helpers, pnpm/undici fix, new patching),
    # so take that packaging straight from the PR's pinned nixpkgs commit instead of a
    # version-only override. Remove the overlay + t3code-nixpkgs input in flake.nix once
    # nixpkgs ships >= 0.1.15 (see .agent-memory/t3code-version-pin.md).
    nixpkgs.overlays = [
      (final: _prev: {
        t3code = final.callPackage "${inputs.t3code-nixpkgs}/pkgs/by-name/t3/t3code/package.nix" { };
      })
    ];

    virtualisation.docker.enable = true;
    users.users.${vars.username}.extraGroups = [ "docker" ];

    home-manager.users.${vars.username} = {
      home.packages = with pkgs; [
        # Creative & Media
        bitwig-studio
        blender
        # inkscape
        scribus
        obs-studio
        kicad
        prusa-slicer
        upscayl
        vlc
        # davinci-resolve -> now done by filmcraft

        # IDEs & Dev Tools
        vscode
        zed-editor
        unityhub
        godot-mono
        ttyper
        nodejs   # JS runtime (vite, tsx, npm)
        bun      # package manager for bun.lock projects
        claude-code  # `claude` in the terminal, shares ~/.claude + ~/.claude.json (per-workspace mcp servers, see mcp.nix) with zed's agent
        codex        # OpenAI Codex CLI (`codex`); auth via `codex login` (ChatGPT) or OPENAI_API_KEY
        git-lfs
        gh       # github cli (`gh pr`, `gh issue`, ...)
        # t3 code (https://t3.codes): GUI + `t3` server for driving the agents above
        (t3code.override {
          enableClaude = true;
          enableOpencode = true;
          enableCodex = true;
        })
        
        # Music / Audio Production
        decent-sampler          # might need custom derivation

        # Communication
        discord
        spotify

        # Office & Productivity
        loupe #image viewer
        # kdePackages.kate #quick edit files -> now done by wordcraft
        kdePackages.ark
        unrar #rar backend for ark
        kdePackages.filelight
        kdePackages.kcalc
      ];
    };
  };
}
