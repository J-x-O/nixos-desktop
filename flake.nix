{
  description = "Personal PC using Hyprland with Illogical Impulse";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # Pinned so `nix flake update` doesn't force a new Godot version on the team.
    # Bump this rev deliberately when everyone agrees to update.
    nixpkgs-godot.url = "github:nixos/nixpkgs/6258c89d88bc4ca97f955b7b47b8f828d091ecdc";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # illogical-impulse: soymou's home-manager module + end-4's dots, both patched from
    # patches/ (see patches/README.md and modules/software/hyprland.nix). soymou is unmaintained,
    # so it stays pinned; dots-hyprland and nur move with `nix flake update`.
    illogical-flake = {
      url = "github:soymou/illogical-flake/8629ef302b956cf6ab0089338a867dbe844156fd";
      flake = false;
    };
    dots-hyprland = {
      url = "git+https://github.com/end-4/dots-hyprland?submodules=1";
      flake = false;
    };
    nur = {
      url = "github:nix-community/NUR"; # only for the gabarito font
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko.url = "github:nix-community/disko";

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    photogimp = {
      url = "github:Diolinux/PhotoGIMP";
      flake = false;
    };
    # RemoteDesktop portal for KDE Connect remote input; see modules/software/kdeconnect.nix
    hypr-kdeconnect-fix = {
      url = "github:boscovn/hypr-kdeconnect-fix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zed-netcoredbg = {
      url = "github:qwadrox/zed-netcoredbg";
      flake = false;
    };

    # plain source repos used by modules (via `inputs.<name>`), tracked by `nix flake update`
    aseprite-mcp = {
      url = "github:diivi/aseprite-mcp";
      flake = false;
    };
    spicetify-kde-material-you = {
      url = "github:luisbocanegra/spicetify-kde-material-you";
      flake = false;
    };

    # Source tree only (no nixpkgs eval) used to build t3code's packaging from the
    # unmerged bump PR; see modules/software/common.nix. Drop once nixpkgs >= 0.1.15.
    t3code-nixpkgs = {
      url = "github:NixOS/nixpkgs/d5dbc9d8807103bc1d83c841aeb565c49675d7d6";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, disko, home-manager, photogimp, zed-netcoredbg, ... }@inputs:
  let
    vars = import ./vars.nix;
  in {
    nixosConfigurations = {
      framework-13 = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs vars photogimp zed-netcoredbg; };
        modules = [
          home-manager.nixosModules.home-manager {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit inputs vars; };
          }
          disko.nixosModules.disko
          ./hosts/framework-13
        ];
      };
      tower = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs vars photogimp zed-netcoredbg; };
        modules = [
          home-manager.nixosModules.home-manager {
            home-manager.useGlobalPkgs = true; # Use system pkgs -> save system space
            home-manager.useUserPackages = true; # Install to user profile
            home-manager.extraSpecialArgs = { inherit inputs vars; };
          }
          disko.nixosModules.disko
          ./hosts/tower
        ];
      };
    };
  };
}
