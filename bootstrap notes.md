# Notes From using bootstrap


op integration still a problem.

```
Once complete, press ENTER to continue...

==> Loading configuration...
==> Fetching config from 1Password...
No accounts configured for use with 1Password CLI.

 - Turn on the 1Password desktop app integration to sign in with the accounts you've added to the app: https://www.1password.dev/cli/app-integration/ for details.
 - Add an account manually with 'op account add' and sign in by entering your password on the command line. See 'op account add --help' for details.
 - Authenticate using a 1Password service account by setting the 'OP_SERVICE_ACCOUNT_TOKEN' environment variable to your service account token. Learn more: https://www.1password.dev/service-accounts/
 - Use 1Password CLI with a Connect server by setting the 'OP_CONNECT_HOST' and 'OP_CONNECT_TOKEN' environment variables to your Connect host and token, respectively. Learn more: https://www.1password.dev/connect/

Do you want to add an account manually now? [Y/n]
```

## Now Fixed


still fails because of sudo (fixed 2026-12-12)

```
zach@MacBook-Pro ~ % curl -fsSL https://raw.githubusercontent.com/zcutlip/mac-bootstrap-script/refs/heads/main/bootstrap0.sh | bash

==> Starting stage-0 bootstrap for fresh Mac

==> Checking for Homebrew...
==> Installing Homebrew...
Warning: Running in non-interactive mode because `stdin` is not a TTY.
==> Checking for `sudo` access...
Insufficient permissions to install Homebrew to "/opt/homebrew".
```


## Previous notes

**Running bootstrap script. Can't curl to bash**

```
zach@MacBook-Pro ~ % curl -fsSL https://raw.githubusercontent.com/zcutlip/mac-bootstrap-script/refs/heads/main/bootstrap0.sh | bash

==> Starting stage-0 bootstrap for fresh Mac

==> Checking for Homebrew...
==> Installing Homebrew...
Warning: Running in non-interactive mode because `stdin` is not a TTY.
==> Checking for `sudo` access...
Insufficient permissions to install Homebrew to "/opt/homebrew".
```

---

**Bug in output**

```
⚠ MANUAL STEP REQUIRED: Set up 1Password SSH Agent & CLI
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Please complete the following steps:

  1. Open 1Password app
  2. Sign in to your account
  3. Go to: Settings → Developer
  4. Enable: \033[0;34mUse the SSH agent\033[0m
     (This will offer to add an IdentityAgent line to ~/.ssh/config)
  5. Enable: \033[0;34mIntegrate with 1Password CLI\033[0m
     (This allows 'op' to authenticate via the desktop app)
  6. Ensure your SSH key is unlocked/authorized in 1Password
```

---

**Prompted to "manually" add 1Password account**

Needed to grant Terminal app management (or probably full disk access actually) in privacy & security first.

```
Once complete, press ENTER to continue...

==> Loading configuration...
==> Fetching config from 1Password...
No accounts configured for use with 1Password CLI.

 - Turn on the 1Password desktop app integration to sign in with the accounts you've added to the app: https://www.1password.dev/cli/app-integration/ for details.
 - Add an account manually with 'op account add' and sign in by entering your password on the command line. See 'op account add --help' for details.
 - Authenticate using a 1Password service account by setting the 'OP_SERVICE_ACCOUNT_TOKEN' environment variable to your service account token. Learn more: https://www.1password.dev/service-accounts/
 - Use 1Password CLI with a Connect server by setting the 'OP_CONNECT_HOST' and 'OP_CONNECT_TOKEN' environment variables to your Connect host and token, respectively. Learn more: https://www.1password.dev/connect/

Do you want to add an account manually now? [Y/n] n
✗ Failed to fetch config from 1Password
✗ Error: [ERROR] 2026/12/09 21:27:02 could not read secret 'op://kvj3nhzsnosk57qofp4u45rbsy/4zqr26nxshpln3lpydl5xu3ebi/notesPlain': error initializing client:
✗
✗ Please verify:
✗   - 1Password CLI integration is enabled (Settings → Developer)
✗   - The secure note exists and CONFIG_REF is correct
✗   - You are signed into 1Password

```

---


Starting tail scale:

```
root services if you trust all users who can write to your Homebrew installation.
==> Successfully started `tailscale` (label: sh.brew.tailscale)
✗ tailscaled did not start
✗ Try: sudo brew services start tailscale
```

More output bugs:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✓ Stage 0 bootstrap complete!
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Next steps:

  1. cd /Users/zach/src/dotfiles
  2. Run ONE of:

     \033[0;32mmake personal-install\033[0m   # For personal/home use
     \033[0;32mmake work-install\033[0m       # For work machines

After 'make install', your shell configs will be active.
You can then clone other private repos using the 1Password SSH agent.
```

