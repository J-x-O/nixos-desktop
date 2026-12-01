{ vars, pkgs, ... }: {

  system.stateVersion = "25.11";
  nixpkgs.config.allowUnfree = true;

  nix.extraOptions = ''
    experimental-features = nix-command flakes
  '';

  # keep the store from filling the disk: weekly gc of generations older than 14 days
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.settings.auto-optimise-store = true;

  # Don't let local builds saturate the machine. Builds run inside nix-daemon, so a
  # `systemd-run`/`nice` wrapper on the client wouldn't reach them; cap parallelism
  # deterministically and put a hard cgroup ceiling on the daemon itself.
  nix.settings.max-jobs = 2;
  nix.settings.cores = 4;
  systemd.services.nix-daemon.serviceConfig.CPUQuota = "60%";

  boot.tmp.cleanOnBoot = true;

  users.users.${vars.username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" "audio" "dialout" "input"];
    hashedPassword = "$6$A8/25/b1pmRdkXMi$JcVQT.AV9hUO4qI593qP6PihBQczowmk12.9XQHo/O39lvx/1peXzjmsmaMtAU7tQXb4juLKf1ureC.9Vs1Zw1";
    shell = pkgs.fish;
  };
  programs.fish.enable = true;
  services.envfs.enable = true; # fix for some platformio stuff

  networking.networkmanager.enable = true;

  services.tailscale.enable = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
  networking.firewall.checkReversePath = "loose";

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        FastConnectable = true;
      };
      Policy.AutoEnable = true;
    };
  };
  services.blueman.enable = true;

  services.pipewire = {
    enable = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;

  # XDG Portal for screen sharing, file pickers, etc.
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-hyprland pkgs.xdg-desktop-portal-gtk ];
    config.hyprland.default = [ "hyprland" "gtk" ];
  };
  programs.dconf.enable = true;

  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      zlib
      fuse3
      icu
      nss
      openssl
      curl
      expat
      libGL
      udev
      alsa-lib
      libx11
      libxcursor
      libxrandr
      libxi
      libxext
      libxinerama
      libxrender
      libxkbcommon
      wayland
      libdecor
      vulkan-loader
      fontconfig
      dbus
      libpulseaudio
    ];
  };

  programs.git = {
      enable = true;
  };

  environment.systemPackages = with pkgs; [
    wget
    curl
    git
    fastfetch
    ghostscript
    cmatrix
    rclone
  ];

  programs.fuse.enable = true;
  programs.fuse.userAllowOther = true;

  # germansky
  console.keyMap = "de";
  time.timeZone = "Europe/Berlin";

  services.xserver = {
    xkb.layout = "de";
    xkb.variant = "nodeadkeys";
  };
}
