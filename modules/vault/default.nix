# Vault: a second GNOME Keyring collection with its own password, for SSH key
# passphrases and tokens that should not be readable by every process running as
# me (AI agents included). The login keyring unlocks at login; the vault only
# when I type its password, and it locks again after 1h or on screen lock.
#
#   vault ...                  manage it (see `vault help`)
#   vault-ssh-add KEY [TIME]   load an SSH key into the agent using its vault passphrase
#   vault-lock                 lock the vault and drop all SSH keys from the agent
#   with-secret NAME VAR CMD   run CMD with VAR set to vault item service=agents name=NAME
#
# ssh unlocks automatically: a `Match exec` line runs vault-ssh-auto before each
# connection, which loads the host's IdentityFile if its passphrase is in the vault.
# (gcr-ssh-agent finds passphrases in the vault only while it is unlocked and never
# unlocks it itself, hence the hook.)
{ pkgs, lib, vars, ... }:
let
  timeout = "1h";
  # real ssh-agent behind gcr-ssh-agent; gcr lists every key with a .pub file,
  # so only this socket tells which keys are actually loaded
  innerSock = ''/run/user/$(id -u)/gcr/.ssh'';

  py = pkgs.python3.withPackages (p: [ p.secretstorage ]);

  vault-lock = pkgs.writeShellApplication {
    name = "vault-lock";
    runtimeInputs = [ pkgs.openssh ];
    text = ''
      ${vault}/bin/vault lock || true
      SSH_AUTH_SOCK=${innerSock} ssh-add -D >/dev/null 2>&1 || true
      systemctl --user stop vault-autolock.timer >/dev/null 2>&1 || true
    '';
  };

  vault = pkgs.writeShellApplication {
    name = "vault";
    text = ''
      export VAULT_TIMEOUT=''${VAULT_TIMEOUT:-${timeout}}
      export VAULT_LOCK_CMD=/etc/profiles/per-user/${vars.username}/bin/vault-lock
      exec ${py}/bin/python3 -I ${./vault.py} "$@"
    '';
  };

  # askpass for ssh-add: prints the vault passphrase of $VAULT_SSH_KEY
  askpass = pkgs.writeShellScript "vault-askpass" ''
    exec ${vault}/bin/vault get "unique=ssh-store:$VAULT_SSH_KEY"
  '';

  vault-ssh-add = pkgs.writeShellApplication {
    name = "vault-ssh-add";
    runtimeInputs = [ pkgs.openssh pkgs.gawk pkgs.coreutils pkgs.gnugrep ];
    text = ''
      key=$(readlink -f "''${1:?usage: vault-ssh-add KEYFILE [LIFETIME]}")
      life=''${2:-${timeout}}
      fp=$(ssh-keygen -lf "$key.pub" | awk '{print $2}')
      if SSH_AUTH_SOCK=${innerSock} ssh-add -l 2>/dev/null | grep -qF "$fp"; then exit 0; fi
      VAULT_SSH_KEY=$key SSH_AUTH_SOCK=${innerSock} SSH_ASKPASS=${askpass} \
        SSH_ASKPASS_REQUIRE=force DISPLAY=''${DISPLAY:-:0} \
        ssh-add -q -t "$life" "$key" </dev/null
    '';
  };

  # Called from ssh_config `Match exec`. Always exits 1 so the Match never applies;
  # it only loads keys as a side effect, and never blocks the connection.
  vault-ssh-auto = pkgs.writeShellApplication {
    name = "vault-ssh-auto";
    runtimeInputs = [ pkgs.openssh pkgs.gawk pkgs.coreutils ];
    text = ''
      [ -n "''${VAULT_SSH_INNER:-}" ] && exit 1   # ssh -G below re-evaluates the Match
      export VAULT_SSH_INNER=1
      while read -r f; do
        f=''${f/#\~/$HOME}
        [ -f "$f" ] && [ -f "$f.pub" ] || continue
        ${vault}/bin/vault has "unique=ssh-store:$(readlink -f "$f")" 2>/dev/null || continue
        ${vault-ssh-add}/bin/vault-ssh-add "$f" >&2 || true
      done < <(ssh -G "$1" 2>/dev/null | awk '$1 == "identityfile" {print $2}')
      exit 1
    '';
  };

  with-secret = pkgs.writeShellApplication {
    name = "with-secret";
    text = ''
      if [ $# -lt 3 ]; then
        echo "usage: with-secret NAME VAR CMD [ARGS...]  (vault item service=agents name=NAME)" >&2
        exit 2
      fi
      name=$1 var=$2; shift 2
      val=$(${vault}/bin/vault get service=agents "name=$name")
      export "$var=$val"
      exec "$@"
    '';
  };

  # lock the vault when the session locks (hypridle: loginctl lock-session)
  lock-watch = pkgs.writeShellScript "vault-lock-watch" ''
    ${pkgs.dbus}/bin/dbus-monitor --system \
      "type='signal',interface='org.freedesktop.login1.Session',member='Lock'" |
    while read -r line; do
      case "$line" in *member=Lock*) ${vault-lock}/bin/vault-lock ;; esac
    done
  '';
in
{
  home-manager.users.${vars.username} = {
    home.packages = [ vault vault-lock vault-ssh-add vault-ssh-auto with-secret ];

    home.file.".ssh/config".text = lib.mkBefore ''
      # Load the host's key from the Vault keyring before connecting (modules/vault).
      Match exec "${vault-ssh-auto}/bin/vault-ssh-auto %n"
      # close the Match block, so the Include below applies to every host
      Match all
    '';

    systemd.user.services.vault-lock-watch = {
      Unit = {
        Description = "Lock the Vault keyring when the session locks";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${lock-watch}";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
