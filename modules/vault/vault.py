"""vault: a separate, password-locked GNOME Keyring collection.

The login keyring unlocks at login and never asks again. The "Vault" collection
has its own password and is locked on screen lock (vault-lock), so a process
running as you (an AI agent, say) cannot read it without you typing the password.

  vault create                    create the vault (keyring dialog asks for a password)
  vault status                    locked / unlocked
  vault lock | unlock             lock or unlock it (unlock shows the keyring dialog)
  vault has k=v [k=v...]          exit 0 if an item matches (no unlock needed)
  vault list                      labels and attributes, never values
  vault get k=v [k=v...]          print one secret to stdout (for pipes and askpass only)
  vault store LABEL k=v [k=v...]  store a secret; prompts without echo, or reads stdin
  vault move LABEL_SUBSTRING      move matching items from the login keyring into the vault
  vault delete k=v [k=v...]       delete matching items

Tokens for `with-secret` use: vault store "Agent token: NAME" service=agents name=NAME
"""
import getpass
import os
import subprocess
import sys

import secretstorage as ss

LABEL = "Vault"


def attrs_of(args):
    try:
        return dict(a.split("=", 1) for a in args)
    except ValueError:
        sys.exit("attributes must be key=value")


def find_vault(conn):
    for c in ss.get_all_collections(conn):
        if c.get_label() == LABEL:
            return c
    return None


def ensure_unlocked(vault):
    if not vault.is_locked():
        return
    if vault.unlock():
        sys.exit("vault: unlock dismissed")
    # The vault stays open at most VAULT_TIMEOUT after an unlock; vault-lock also
    # drops every SSH key from the agent.
    lock_cmd = os.environ.get("VAULT_LOCK_CMD")
    if lock_cmd:
        subprocess.run(
            ["systemd-run", "--user", "--quiet", "--collect", "--unit=vault-autolock",
             f"--on-active={os.environ.get('VAULT_TIMEOUT', '1h')}", lock_cmd],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def main():
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help", "help"):
        print(__doc__)
        return
    conn = ss.dbus_init()
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "create":
        if find_vault(conn):
            print("vault already exists")
        else:
            print("created", ss.create_collection(conn, LABEL).collection_path)
        return
    vault = find_vault(conn)
    if vault is None:
        sys.exit("vault: no vault yet, run `vault create`")

    if cmd == "status":
        print("locked" if vault.is_locked() else "unlocked")
    elif cmd == "lock":
        vault.lock()
    elif cmd == "unlock":
        ensure_unlocked(vault)
    elif cmd == "has":  # exit 0 if an item matches; works while locked, never prompts
        sys.exit(0 if list(vault.search_items(attrs_of(args))) else 1)
    elif cmd == "list":
        ensure_unlocked(vault)
        for it in vault.get_all_items():
            print(it.get_label(), it.get_attributes())
    elif cmd == "get":
        ensure_unlocked(vault)
        items = list(vault.search_items(attrs_of(args)))
        if not items:
            sys.exit(f"vault: nothing matches {args}")
        sys.stdout.buffer.write(items[0].get_secret())
    elif cmd == "store":
        if len(args) < 2:
            sys.exit("usage: vault store LABEL k=v [k=v...]")
        label, attrs = args[0], attrs_of(args[1:])
        if sys.stdin.isatty():
            secret = getpass.getpass(f"value for {label!r}: ").encode()
            if not secret:
                sys.exit("vault: empty value, nothing stored")
        else:
            secret = sys.stdin.buffer.read().rstrip(b"\n")
        ensure_unlocked(vault)
        vault.create_item(label, attrs, secret, replace=True)
        print("stored:", label, attrs)
    elif cmd == "move":
        if not args:
            sys.exit("usage: vault move LABEL_SUBSTRING")
        login = ss.get_default_collection(conn)
        items = [i for i in login.get_all_items() if args[0] in i.get_label()]
        if not items:
            sys.exit(f"vault: no login keyring item matches {args[0]!r}")
        ensure_unlocked(vault)
        for it in items:
            label, attrs = it.get_label(), it.get_attributes()
            secret, ctype = it.get_secret(), it.get_secret_content_type()
            new = vault.create_item(label, attrs, secret, replace=True, content_type=ctype)
            if new.get_secret() != secret or new.get_attributes() != attrs:
                new.delete()
                sys.exit(f"vault: verify failed for {label!r}, original kept")
            it.delete()
            print("moved:", label, attrs)
    elif cmd == "delete":
        ensure_unlocked(vault)
        for it in list(vault.search_items(attrs_of(args))):
            print("deleted:", it.get_label(), it.get_attributes())
            it.delete()
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
