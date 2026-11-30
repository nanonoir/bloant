# Cloudflare CLI (`cf`) & Shared Agent Skill

Bloant integrates the official **Cloudflare CLI** (`cf`) and the shared `cf-cli` agent skill globally across all managed harnesses (**OpenCode**, **Pi**, **Codex CLI**, **Claude Code**, and **Antigravity CLI**) without adding extra MCP servers, wrappers, or harness-specific dependencies.

Official documentation: https://developers.cloudflare.com/cf/

## Architecture & Single Source of Truth

| Component | Location | Notes |
| :--- | :--- | :--- |
| **CLI binary & alias** | `%APPDATA%\npm\cf` & `%APPDATA%\npm\cloudflare` | Single global npm installation (`npm install --global cf`); exposed on User `PATH` (`cloudflare` works as a fallback if another tool occupies `cf`) |
| **Credentials & profiles** | `%APPDATA%\xdg.config\cloudflare\` (Windows) | Shared local OAuth tokens & named profiles across all harnesses (or `$XDG_CONFIG_HOME/cloudflare`; macOS: `~/Library/Preferences/cloudflare/`; Linux: `~/.config/cloudflare/`). Never committed to Bloant |
| **Canonical skill (repo)** | [`skills/cf-cli/`](../skills/cf-cli) | Single source of truth (`SKILL.md` + `references/skill-feedback.md`) |
| **Deployed shared skill** | `~/.agents/skills/cf-cli/` | Synced by [`scripts/sync.ps1`](../scripts/sync.ps1); discovered natively by **OpenCode**, **Pi**, **Codex CLI**, and **Antigravity CLI** |
| **Claude Code link** | `~/.claude/skills/cf-cli` | NTFS Junction → `~/.agents/skills/cf-cli` (managed by `sync.ps1`; zero file duplication) |

All harnesses execute the same global `cf` binary on `PATH` and share the same local authentication state and named profiles.

---

## OS & Runtime Compatibility

- **Supported OS in Bloant:** Windows (PowerShell via [`scripts/sync.ps1`](../scripts/sync.ps1), NTFS Junction for Claude Code). The underlying `npm install --global cf` installation and `skills/cf-cli/` instructions are portable if Bloant adds macOS/Linux sync support in the future.
- **Node.js requirement:** `cf` requires a supported Node.js LTS or active release (`^22.23.0 || ^24.22.0 || ^26.12.0`).
- **Bun is not supported:** Commands that load `cloudflare.config.ts` fail under Bun. Always install and run `cf` on Node.js.
- **Project-local pinning:** If a project declares `cf` in its own `devDependencies` (such as projects created with `cf init` or `cf migrate`), the global `cf` command automatically delegates to the project's installed version.

---

## Installation (Windows)

### 1. Automated idempotent setup via Bloant (recommended)

Preview changes first:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1 -DryRun -InstallDeps
```

Deploy all harnesses, sync `skills/cf-cli/`, create the Claude Code NTFS Junction, ensure the global `cf` CLI is installed, and verify npm's global bin directory is on your User `PATH`:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1 -InstallDeps
```

Running `sync.ps1 -InstallDeps` again is idempotent: if `cf` is already installed globally, it skips reinstallation and preserves existing credentials, profiles, and sessions.

> **Note (npm 11+ `allow-scripts`):** If you use local Workers emulation (`cf dev` / `workerd`) and npm skips the `workerd` postinstall script, allow it explicitly with `npm install --global cf --allow-scripts=workerd` (or `npm config set allow-scripts=workerd --location=user`). Public API commands, `cf cli search`, `cf schema`, and `cf docs search` do not require `workerd`.

### 2. Manual installation (standalone)

```powershell
npm install --global cf
cf --version
```

If another tool named `cf` already exists earlier on your `PATH`, invoke `cloudflare` instead (installed by the same package) or move `%APPDATA%\npm` earlier in `PATH`.

---

## Authentication

`cf` maintains its own credentials separately from Wrangler and does **not** support the legacy Global API Key. Sign in once and every harness (OpenCode, Pi, Codex CLI, Claude Code, AGY) reuses the same credentials.

### Interactive browser login (local development)

```powershell
cf auth login
cf auth whoami
```

`cf auth login` prints a URL and one-time code and opens your browser to approve access. Use `--force` to re-authenticate.

### Remote, SSH, or container login (headless)

```powershell
cf auth login --no-browser
```

Prints the authorization URL without attempting to open a local browser so you can approve it from another device.

### Named profiles (multiple accounts / per-project isolation)

```powershell
# Create and sign in to a named profile
cf auth create work

# Bind the profile to the current project directory (and subdirectories)
cf auth activate work

# Inspect profiles, remove a directory binding, or inspect granted OAuth scopes
cf auth list
cf auth deactivate
cf auth scopes

# Use a profile for a single command
cf zones list --profile work
```

### Automation, CI, and unattended agents

Set environment variables instead of using interactive OAuth login:

```powershell
$env:CLOUDFLARE_API_TOKEN = "<API_TOKEN>"
$env:CLOUDFLARE_ACCOUNT_ID = "<ACCOUNT_ID>"
```

API commands also load `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, and `CLOUDFLARE_ZONE_ID` from local `.env` / `.env.local` files when present (process environment variables always take precedence).

### Credential & account precedence

- **Credentials:** `CLOUDFLARE_API_TOKEN` → `--profile <NAME>` → `CLOUDFLARE_AUTH_PROFILE` → directory-bound profile (`cf auth activate`) → default profile (`cf auth login`).
- **Account:** `CLOUDFLARE_ACCOUNT_ID` → `accountId` in `cloudflare.config.ts` → the single accessible account (non-interactive sessions fail if multiple accounts exist and none is selected).

> **Security:** Never commit API tokens, `.env`, `.dev.vars`, or local auth files to Bloant or any repository. Keep credentials strictly in `%APPDATA%\xdg.config\cloudflare\` (via `cf auth login`) or in runtime environment variables / secret stores.

---

## Usage & Agent Discovery

`cf` covers 2,900+ public Cloudflare API commands and Workers project workflows, returning structured JSON on stdout (status and errors on stderr):

```powershell
# Discover commands locally using plain language (no credentials required)
cf cli search "create a DNS record"

# Inspect the exact API request schema for a generated command (local, no credentials)
cf schema dns records create

# View command-specific flags and usage
cf dns records create --help

# Search official Cloudflare documentation (no login required)
cf docs search "proxy a DNS record"

# Preview a mutation without sending any request or modifying Cloudflare resources
cf dns records create --zone <ZONE_ID> --body '{"type":"A","name":"test","content":"192.0.2.1","proxied":true}' --dry-run
```

### Policy with Wrangler projects

- Use `cf` by default for public API operations and for Workers projects configured with `cloudflare.config.ts`.
- In projects that still use `wrangler.jsonc`, `wrangler.json`, or `wrangler.toml` without `cloudflare.config.ts`, keep using Wrangler for `dev`, `build`, and `deploy` (do not run `cf dev`/`cf build`/`cf deploy` before migrating with `cf migrate --dry-run` → `cf migrate`). `cf` resource commands (DNS, zones, D1, KV, R2, etc.) can be used safely alongside Wrangler.

---

## Updating

### Update the `cf` CLI

```powershell
npm install --global cf@latest
cf --version
```

### Refresh the `cf-cli` skill in Bloant (optional)

When upstream updates land in [`cloudflare/skills`](https://github.com/cloudflare/skills/tree/main/skills/cf-cli), update `skills/cf-cli/` in Bloant and re-sync:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1
```

---

## Uninstallation

```powershell
# 1. Log out and remove stored local credentials (optional)
cf auth logout

# 2. Uninstall the global CLI package
npm uninstall --global cf
```

To also remove the skill from Bloant, delete `~/.claude/skills/cf-cli` (Junction), `~/.agents/skills/cf-cli`, `skills/cf-cli/`, and remove `'cf-cli'` from `$ClaudeLinkedSkills` in [`scripts/sync.ps1`](../scripts/sync.ps1).

---

## Verification

```powershell
# 1. Verify CLI binary & alias on PATH (works from PowerShell, cmd.exe, and all harnesses)
Get-Command cf, cloudflare
cf --version

# 2. Verify local discovery, schema inspection, docs search, and dry-run (zero real mutations)
cf cli search "create a DNS record"
cf schema dns records create
cf docs search "proxy a DNS record"
cf dns records create --zone 00000000000000000000000000000000 --body '{"type":"A","name":"test","content":"192.0.2.1","proxied":true}' --dry-run

# 3. Verify authentication status (after running cf auth login)
cf auth whoami

# 4. Verify skill discovery paths across all harnesses
Test-Path "$env:USERPROFILE\.agents\skills\cf-cli\SKILL.md"                                    # OpenCode, Pi, Codex CLI, AGY
Get-Item "$env:USERPROFILE\.claude\skills\cf-cli" -Force | Select-Object Name, LinkType, Target # Claude Code
```
