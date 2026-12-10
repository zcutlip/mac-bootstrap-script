# Mac Boostrap Script TODO

## Resolved in bootstrap0.sh

- Private git server reachability: WireGuard replaced with Tailscale.
    - `install_tailscale` installs the formula and starts `tailscaled`.
    - `connect_tailscale` joins with `--accept-routes`; exegol advertises
      10.0.1.0/24, so git.ascendency.org (10.0.1.4) is reachable off-LAN.
- 1Password SSH agent via `configure_1password_agent`.
    - Writes `~/.config/1Password/ssh/agent.toml` from `OP_SSH_AGENT_TOML_REF`.
    - Symlinks `~/.1password/agent.sock` to the app's group-container socket.
    - Exports `SSH_AUTH_SOCK` for the SSH check and clone steps.

## Remaining (one-time, outside the script)

- In the 1Password bootstrap note add:
    - `TAILSCALE_AUTHKEY_REF="op://..."` — reusable auth key (else browser login).
    - `OP_SSH_AGENT_TOML_REF="op://..."` — agent.toml body (else all keys offered).
- Persist `SSH_AUTH_SOCK` for interactive shells via dotfiles, not bootstrap0.
