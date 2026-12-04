{ vars, ... }: {
  home-manager.users.${vars.username} = {
    home.file.".ssh/config".text = ''
      # Per-host identities live in ~/.ssh/config.d/*.conf (not managed by
      # home-manager), so adding a key/host never requires editing this file.
      # Each host block uses IdentitiesOnly, so a connection only ever offers
      # the intended key: no wrong-key attempts in server logs and no agent
      # unlock prompts for unrelated keys.
      Include ~/.ssh/config.d/*.conf

      Host *
        AddKeysToAgent yes
    '';

    programs.git = {
      enable = true;
      settings = {
        user = {
          name = "Jesco";
          email = "JescoVogt@web.de";
        };
        init.defaultBranch = "main";
      };
    };

    services.gnome-keyring = {
      enable = true;
      components = [ "ssh" "secrets" "pkcs11" ];
    };

    programs.fish.enable = true;

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "application/pdf" = [ "zen-beta.desktop" ];
      };
    };

    home.stateVersion = "25.11";
  };
}
