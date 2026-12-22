---
name: vault-keyring
description: Password-locked "Vault" GNOME Keyring collection for SSH passphrases and agent tokens (modules/vault); open TODOs
type: project
---

Since 2026-12-18 SSH key passphrases (personal, homeserver-backup, infrastructure, arcade; github moved back to login keyring for agent pushes) and the Stripe account recovery code live in a separate keyring collection "Vault" with its own password, not in the login keyring. ssh loads keys via `Match exec vault-ssh-auto` (1h lifetime); the vault locks 1h after unlock and on screen lock (`vault-lock` also clears the agent). Agent tokens: `vault store "Agent token: NAME" service=agents name=NAME`, used via `with-secret NAME VAR cmd`.

**Why:** the login keyring unlocks at login, so any process running as the user (AI agents) could read secrets silently. gcr-ssh-agent finds vault passphrases only while the vault is open and never unlocks it itself, hence the Match exec hook.

**How to apply:** never move secrets back to the login keyring or into plaintext files (one exception, decided by the operator: the CLIProxyAPI key, see [[claude-proxy]]); agents use `with-secret`, never `vault get` into their own output.

Open TODOs (2026-12-19):
- `personal` key (renamed from `homeserver` on 2026-12-19) is added to `/home/jesco/Documents/home-server/hosts/homeserver/default.nix` alongside `infrastructure`. Once deployed to the homeserver, switch `~/.ssh/config.d/hosts.conf` to `~/.ssh/personal` and remove the `infrastructure` key from `home-server`.
- Revoke the restricted Stripe live key created by `stripe login` on 2026-11-09 (device "tower"); only test mode is needed for `stripe listen`.
- Stale vault item `unique=ssh-store:~/.ssh/zft` (key file gone) can be deleted.
