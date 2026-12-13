# mac-bootstrap-script

Stage-0 bootstrap for a fresh Mac: installs the tools needed to authenticate to
a private git server, then clones the dotfiles repo that does everything else.

It exists to break one dependency cycle. The dotfiles live on a private server
that is only reachable over SSH through the 1Password agent and, off-LAN,
through WireGuard — none of which is configured on a fresh machine.
`bootstrap0.sh` sets up the 1Password agent and tailnet, then hands off.

The script is public-safe: it contains only opaque `op://` UUID references and
no private git server address, path, or credential.

## Quick start

```sh
curl -fsSL https://raw.githubusercontent.com/zcutlip/mac-bootstrap-script/refs/heads/main/bootstrap0.sh | bash
```

Or from a checkout:

```sh
./bootstrap0.sh
```

The script stops once mid-run for a manual 1Password step and waits for ENTER;
that prompt and Homebrew's sudo prompt read from `/dev/tty`, so the `curl | bash`
form works.

## What it does

| # | Step | Result |
|---|------|--------|
| 1 | `install_homebrew` | Homebrew installed if missing, `brew` added to PATH |
| 2 | `install_1password` | 1Password app + `op` CLI via cask |
| 3 | `wait_for_1password_setup` | Skips when already set up; otherwise pauses for SSH/CLI setup and verifies `op` can see the account |
| 4 | `load_config` | `op read` → `~/.config/bootstrap0.conf` (mode 600), sourced |
| 5 | `configure_1password_agent` | Writes `agent.toml` only if it differs (timestamped backup), symlinks `~/.1password/agent.sock`, exports `SSH_AUTH_SOCK` |
| 6 | `install_tailscale` | Tailscale installed, `tailscaled` started via `sudo brew services` |
| 7 | `connect_tailscale` | `tailscale up` without `--accept-routes`; off-LAN subnet routing belongs to WireGuard |
| 8 | `verify_ssh_auth` | Non-interactive `ssh -n -T -o BatchMode=yes` probe of the git host |
| 9 | `clone_dotfiles` | `$DOTFILES_REPO` cloned to `~/src/dotfiles` |
| 10 | `clone_bootstrap_repo` | This repo cloned to `~/src/mac-bootstrap-script` via SSH, falling back to HTTPS; failure is a warning |
| 11 | `print_handoff` | Prints the dotfiles install commands |

Step 7 deliberately does not pass `--accept-routes`: off-LAN, the WireGuard
profile installed from the dotfiles carries the `10.0.1.0/24` route, and a
tailnet route for the same prefix would overlap it. If accept-routes is already
enabled, or the git host is unreachable at that point, the step warns instead of
changing the setting. Step 8 needs `-n` and `BatchMode=yes` because the target is
a real login server: a bare `ssh -T` keeps an authenticated shell open forever,
and without BatchMode a key problem would block on a prompt instead of failing.

Script-owned output is indented and prefixed with a glyph (`•`, `✓`, `⚠`, `✗`);
commands are shown as a dim `$` line, and their raw output is unprefixed.

## Configuration

The script reads one 1Password secure note. `CONFIG_REF` at the top of
`bootstrap0.sh` points at it; its body contains shell assignments and is cached
to `~/.config/bootstrap0.conf` on the first run. Override the cache location
with `BOOTSTRAP0_CONFIG=/path/to/file`.

Required line:

```sh
DOTFILES_REPO="git@<host>:/<path>/dotfiles.git"
```

Optional lines:

```sh
TAILSCALE_AUTHKEY_REF="op://<vault>/<item>/password"   # else: browser login URL
OP_SSH_AGENT_TOML_REF="op://<vault>/<item>/notesPlain" # else: only default-vault keys offered
```

`agent.toml` matters because without it the agent only offers keys from your
default vault, so a key kept in any other vault is never presented and SSH auth
fails.

Both `CONFIG_REF` and `OP_SSH_AGENT_TOML_REF` are baked in for the author's
account. A fork must point them at its own items — the UUIDs resolve only when
signed into the matching 1Password account.

## Requirements

- macOS, Apple Silicon or Intel (Homebrew prefix is detected)
- A 1Password account holding the config note, with an SSH key authorized on the git host
- Terminal access to 1Password app data (`Privacy & Security → Files & Folders →
  Data shared by 1Password`), so `op` can see the account
- `sudo` for `brew services start tailscale`
- Membership in the Tailscale tailnet
- Off-LAN: a WireGuard profile that routes the git host's subnet; `accept-routes`
  is intentionally left off to avoid an overlapping route

## After it finishes

```sh
cd ~/src/dotfiles
make personal-install   # or: make work-install
```

`SSH_AUTH_SOCK` is only exported for the bootstrap run; persisting it in
interactive shells is left to the dotfiles. That, and adding the two optional
`op://` lines to the 1Password note, are tracked in `TODO.md`.

## Re-running

Every step checks state first, so re-running is safe: existing config is reused,
a working 1Password setup skips the manual pause, an existing `agent.toml` is
only replaced when its content differs (after a timestamped backup), a connected
tailnet is not re-joined, and existing dotfiles/bootstrap clones are kept (a
dotfiles remote mismatch is reported, not fixed).

Manual recovery if `tailscale up` fails after the tailnet settings were changed
by hand:

```sh
tailscale up --reset
```

## License

MIT — see `LICENSE`.
