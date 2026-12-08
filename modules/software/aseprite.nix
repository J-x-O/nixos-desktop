# aseprite + diivi/aseprite-mcp (https://github.com/diivi/aseprite-mcp), available to claude code / opencode via `mcp-ws on aseprite`.
# no nixpkgs / mcp-servers-nix package exists for it, so it's packaged here (plain python, run as `python -m aseprite_mcp`).
{ vars, inputs, pkgs, lib, config, ... }:
let
  # mcp 2 (nixpkgs default) dropped mcp.server.fastmcp, which this server imports, so use the 1.x line
  aseprite-mcp = pkgs.stdenv.mkDerivation {
    pname = "aseprite-mcp";
    version = "0.1.0-unstable-${inputs.aseprite-mcp.shortRev}";
    src = inputs.aseprite-mcp; # flake input
    nativeBuildInputs = [ pkgs.makeWrapper ];
    installPhase = ''
      mkdir -p $out/lib $out/bin
      cp -r aseprite_mcp $out/lib/
      makeWrapper ${pkgs.python3.withPackages (ps: [ ps.mcp_1 ps.httpx ps.pillow ps.python-dotenv ])}/bin/python $out/bin/aseprite-mcp \
        --add-flags "-m aseprite_mcp" \
        --prefix PYTHONPATH : $out/lib \
        --set-default ASEPRITE_PATH ${lib.getExe pkgs.aseprite}
    '';
    meta.mainProgram = "aseprite-mcp";
  };
  mcpBin = lib.getExe aseprite-mcp;
in {

  options.myHome.aseprite.enable = lib.mkEnableOption "aseprite" // { default = true; };

  config = lib.mkIf config.myHome.aseprite.enable {
    home-manager.users.${vars.username} = {
      home.packages = [ pkgs.aseprite aseprite-mcp ];
    };
    # off by default, `mcp-ws on aseprite` per workspace (see ../mcp.nix)
    myHome.mcp.servers.aseprite.command = mcpBin;
  };
}
