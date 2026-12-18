{ vars, pkgs, lib, config, ... }:
let
  # Craft apps (https://getartcraft.com) + SolidCraft, FieldCraft, MergeCraft (git gui) and MailCraft, wrapped from their official AppImages.
  # update: ./update.sh regenerates sources.json from the latest GitHub releases
  sources = lib.importJSON ./sources.json;

  # gui-only apps: no <app>-cli in the AppImage, so no headless cli and no MCP server
  noCli = [ "mergecraft" ];
  hasCli = name: !(lib.elem name noCli);

  mkCraftApp = pname: { version, url, hash }:
    let
      src = pkgs.fetchurl { inherit url hash; };
      extracted = pkgs.appimageTools.extract { inherit pname version src; };
    in {
      # headless <app>-cli (convert/run/batch/mcp/...). plain rust binaries that only need libc/libgcc,
      # so patchelf them instead of a bwrap FHS env (that one can't chdir into e.g. /etc/nixos)
      cli = if !hasCli pname then null else pkgs.stdenv.mkDerivation {
        pname = "${pname}-cli";
        inherit version;
        src = extracted;
        nativeBuildInputs = [ pkgs.autoPatchelfHook ];
        buildInputs = [ pkgs.stdenv.cc.cc.lib ];
        installPhase = ''
          mkdir -p $out/bin $out/share
          cp usr/bin/*-cli $out/bin/
          # solidcraft-cli (>=0.54) is a thin launcher: it realpath()s itself and
          # execvp()s the sibling `solidcraft` binary. Keep them together.
          ${lib.optionalString (pname == "solidcraft") "cp usr/bin/${pname} $out/bin/"}
          for dir in man fish zsh bash-completion; do
            if [ -d usr/share/$dir ]; then cp -r usr/share/$dir $out/share/; fi
          done
        '';
        meta.mainProgram = "${pname}-cli";
      };
      # wrapAppImage on the already extracted tree, so each AppImage is only unpacked once
      gui = pkgs.appimageTools.wrapAppImage {
        inherit pname version;
        src = extracted;
        # ship the bundled desktop entries, icons and mime types so they show up in the launcher
        # (AppRun only self-integrates when started as a real AppImage, which we never do)
        extraInstallCommands = ''
          for dir in applications icons mime metainfo; do
            if [ -d ${extracted}/usr/share/$dir ]; then
              mkdir -p $out/share
              cp -r ${extracted}/usr/share/$dir $out/share/
            fi
          done
          chmod -R u+w $out/share
          for f in $out/share/applications/*.desktop; do
            sed -i -e 's|^Exec=AppRun|Exec=${pname}|' -e '/^TryExec=/d' "$f"
          done
        '';
        meta.mainProgram = pname;
      };
    };

  apps = lib.mapAttrs mkCraftApp sources;
  cfg = config.myHome.craft;

  home = config.home-manager.users.${vars.username}.home.homeDirectory;
  # the apps don't agree on flags: most confine file access to automation roots (none granted
  # without them), solidcraft has --allow-path, the rest have no file confinement at all
  roots = [ "--automation-read-root" home "--automation-write-root" home ];
  mcpArgs = {
    solidcraft = [ "--headless" "--allow-path" home ];
    filmcraft = [ ];
    lightcraft = [ ];
    gridcraft = [ ];
    cadcraft = [ ];
    # headless on its own (empty) mailbox; files only under ~, and sending, deleting, accounts and
    # settings stay refused (no --allow). `mailcraft-cli mcp --connect` bridges to the running app
    mailcraft = [ "--files" home ];
  };
in {
  options.myHome.craft.apps = lib.mkOption {
    type = lib.types.listOf (lib.types.enum (lib.attrNames sources));
    default = [ ];
    example = [ "photocraft" "vectorcraft" "solidcraft" ];
    description = "Craft apps to install. Available: ${lib.concatStringsSep ", " (lib.attrNames sources)}";
  };

  config = lib.mkIf (cfg.apps != [ ]) {
    home-manager.users.${vars.username} = {
      # the gui's bwrap wrapper wins bin/<app> (desktop Exec=<app> stays unchanged);
      # solidcraft-cli finds the plain `solidcraft` binary via its own store path,
      # so profile priority doesn't affect it. (same idiom as software/spicetify.nix)
      home.packages = lib.concatMap (name: [ (lib.hiPrio apps.${name}.gui) ] ++ lib.optional (hasCli name) apps.${name}.cli) cfg.apps;

      # `git mc` / `git mergecraft`: open the current repo in MergeCraft. Shell aliases run in the
      # repo root; cd ~ first because the bwrap wrapper can't chdir into paths outside its FHS (e.g. /etc/nixos).
      programs.git.settings.alias = lib.mkIf (lib.elem "mergecraft" cfg.apps) (let
        open = ''!f() { repo=$(pwd); cd ~ && setsid -f mergecraft "$repo" >/dev/null 2>&1; }; f'';
      in { mc = open; mergecraft = open; });
    };

    # `<app>-cli mcp` (headless engine) for every installed app with a cli; off by default,
    # enabled per workspace with `mcp-ws on <app>` (see ../mcp.nix)
    myHome.mcp.servers = lib.genAttrs (lib.filter hasCli cfg.apps) (name: {
      command = lib.getExe apps.${name}.cli;
      args = [ "mcp" ] ++ (mcpArgs.${name} or roots);
    });
  };
}
