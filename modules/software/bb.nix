# bb (https://getbb.app, https://github.com/get-bb/bb): agentic IDE that orchestrates coding agents
# (claude code, opencode, ...). Electron, wrapped from the official AppImage; its self-updater
# can't replace a store path, so the release is pinned in bb.json (scripts/update.sh bumps it).
{ vars, pkgs, lib, config, ... }:
let
  pname = "bb";
  pin = lib.importJSON ./bb.json;
  inherit (pin) version;
  src = pkgs.fetchurl { inherit (pin) url hash; };
  extracted = pkgs.appimageTools.extract { inherit pname version src; };

  bb = pkgs.appimageTools.wrapAppImage {
    inherit pname version;
    src = extracted;
    extraInstallCommands = ''
      install -Dm644 ${extracted}/bb.desktop $out/share/applications/bb.desktop
      sed -i 's|^Exec=AppRun|Exec=bb|' $out/share/applications/bb.desktop
      cp -r ${extracted}/usr/share/icons $out/share/
    '';
    meta.mainProgram = "bb";
  };
in {
  options.myHome.bb.enable = lib.mkEnableOption "bb agentic IDE" // { default = true; };

  config = lib.mkIf config.myHome.bb.enable {
    home-manager.users.${vars.username}.home.packages = [ bb ];
  };
}
