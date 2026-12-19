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
        AddKeysToAgent 1h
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
    # gnome-keyring's ssh component (gcr-ssh-agent) listens here; modules/vault feeds it
    home.sessionVariables.SSH_AUTH_SOCK = "$XDG_RUNTIME_DIR/gcr/ssh";

    programs.fish.enable = true;

    xdg.mimeApps = {
      enable = true;

      # First installed entry in each list wins, so the fallback goes last:
      # e.g. pdf goes to PdfCraft, or Zen if pdfcraft isn't in myHome.craft.apps.
      defaultApplications = {
        "application/pdf" = [ "ai.storyteller.pdfcraft.desktop" "zen-beta.desktop" ];

        "inode/directory" = [ "org.kde.dolphin.desktop" ];

        # Browsing
        "text/html" = [ "zen-beta.desktop" ];
        "x-scheme-handler/http" = [ "zen-beta.desktop" ];
        "x-scheme-handler/https" = [ "zen-beta.desktop" ];
        "x-scheme-handler/about" = [ "zen-beta.desktop" ];
        "x-scheme-handler/unknown" = [ "zen-beta.desktop" ];
        "application/xhtml+xml" = [ "zen-beta.desktop" ];
        "application/x-extension-htm" = [ "zen-beta.desktop" ];
        "application/x-extension-html" = [ "zen-beta.desktop" ];
        "application/x-extension-xhtml" = [ "zen-beta.desktop" ];

        # Video
        "video/mp4" = [ "vlc.desktop" ];
        "video/x-matroska" = [ "vlc.desktop" ];
        "video/webm" = [ "vlc.desktop" ];
        "video/quicktime" = [ "vlc.desktop" ];
        "video/x-msvideo" = [ "vlc.desktop" ];
        "video/mpeg" = [ "vlc.desktop" ];
        "video/ogg" = [ "vlc.desktop" ];

        # Audio
        "audio/mpeg" = [ "vlc.desktop" ];
        "audio/flac" = [ "vlc.desktop" ];
        "audio/x-flac" = [ "vlc.desktop" ];
        "audio/ogg" = [ "vlc.desktop" ];
        "audio/wav" = [ "vlc.desktop" ];
        "audio/x-wav" = [ "vlc.desktop" ];
        "audio/mp4" = [ "vlc.desktop" ];
        "audio/aac" = [ "vlc.desktop" ];
        "audio/opus" = [ "vlc.desktop" ];

        # Images (Bitmap)
        "image/png" = [ "org.gnome.Loupe.desktop" ];
        "image/jpeg" = [ "org.gnome.Loupe.desktop" ];
        "image/gif" = [ "org.gnome.Loupe.desktop" ];
        "image/webp" = [ "org.gnome.Loupe.desktop" ];
        "image/avif" = [ "org.gnome.Loupe.desktop" ];
        "image/tiff" = [ "org.gnome.Loupe.desktop" ];
        "image/bmp" = [ "org.gnome.Loupe.desktop" ];

        # Images (Vector)
        "image/svg+xml" = [ "ai.storyteller.vectorcraft.desktop" "org.inkscape.Inkscape.desktop" ];
      };
    };

    home.stateVersion = "25.11";
  };
}
