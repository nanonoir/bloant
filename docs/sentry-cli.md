# Sentry CLI & Official Skill

Bloant integrates the standalone **Sentry CLI** (`sentry`) and its official `sentry-cli` agent skill globally across all managed harnesses, without adding `dotagents` or extra MCP servers.

## Architecture & Single Source of Truth

| Component | Location | Notes |
| :--- | :--- | :--- |
| **CLI binary** | `~/.local/bin/sentry.exe` | Installed via official Windows installer; added to User `PATH` |
| **Credentials & cache** | `~/.config/sentry/cli.db` | Local SQLite DB (never committed to Bloant) |
| **Canonical skill (repo)** | [`skills/sentry-cli/`](../skills/sentry-cli) | Single source of truth (`SKILL.md` + `references/`) |
| **Deployed shared skill** | `~/.agents/skills/sentry-cli/` | Synced by [`scripts/sync.ps1`](../scripts/sync.ps1); discovered natively by **OpenCode**, **Codex**, **Pi**, and **Antigravity CLI** |
| **Claude Code link** | `~/.claude/skills/sentry-cli` | NTFS Junction → `~/.agents/skills/sentry-cli` (managed by `sync.ps1`; zero file duplication) |

Automatic skill overwriting by the CLI is disabled (`sentry cli defaults agent-skills off`) so `sentry cli upgrade` does not create duplicate physical copies in `~/.claude/skills/sentry-cli` or diverge from Bloant.

---

## Installation (Windows)

### 1. Install the official standalone binary

```powershell
irm https://cli.sentry.dev/install.ps1 | iex
```

To install without letting the binary write its own skill copies (if Bloant is already synced):

```powershell
irm https://cli.sentry.dev/install.ps1 | iex
sentry cli defaults agent-skills off
```

### 2. Authenticate with Sentry (interactive)

```powershell
sentry auth
sentry auth status
```

Credentials are stored locally in `~/.config/sentry/cli.db` with automatic OAuth token refresh. Never store tokens or `.sentryclirc` credentials inside this repository.

### 3. Deploy the skill through Bloant

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1
```

This copies `skills/sentry-cli/` to `~/.agents/skills/sentry-cli/` and ensures `~/.claude/skills/sentry-cli` is an NTFS Junction pointing to it.

---

## Updating

### Update the CLI binary

```powershell
sentry cli upgrade
```

Check for available updates without installing:

```powershell
sentry cli upgrade --check
```

### Refresh the `sentry-cli` skill in Bloant (optional)

When a new CLI release introduces commands or flags you want reflected in the skill:

```powershell
# 1. Extract the updated embedded skill from the binary
sentry cli setup --no-modify-path --no-completions

# 2. Keep CLI-managed skill auto-install disabled afterwards
sentry cli defaults agent-skills off

# 3. Copy the updated skill into Bloant's single source of truth
Remove-Item .\skills\sentry-cli -Recurse -Force
Copy-Item "$env:USERPROFILE\.agents\skills\sentry-cli" .\skills\sentry-cli -Recurse -Force

# 4. Re-sync to replace any duplicate copy in ~/.claude/skills/sentry-cli with a Junction
powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1
```

---

## Uninstallation

### 1. Remove the Sentry CLI binary, PATH entry, and local config

Preview what will be removed:

```powershell
sentry cli uninstall --dry-run
```

Full uninstall (removes binary, completions, PATH entry, and `~/.config/sentry/`):

```powershell
sentry cli uninstall
```

Keep local config/auth while removing the binary:

```powershell
sentry cli uninstall --keep-config
```

### 2. Remove the skill from Bloant (if desired)

```powershell
# Remove the Claude Code Junction (if still present)
$link = Join-Path $env:USERPROFILE '.claude\skills\sentry-cli'
if (Test-Path $link) { (Get-Item $link -Force).Delete() }

# Remove the deployed skill copy (if still present)
Remove-Item (Join-Path $env:USERPROFILE '.agents\skills\sentry-cli') -Recurse -Force -ErrorAction SilentlyContinue

# Remove the canonical skill from the repo, delete the deployed copy, and re-run scripts/sync.ps1 to prune the Claude junction automatically
Remove-Item .\skills\sentry-cli -Recurse -Force
powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1
```

---

## Verification

```powershell
# CLI accessibility and auth
Get-Command sentry
sentry --version
sentry auth status

# Skill discovery paths
Test-Path "$env:USERPROFILE\.agents\skills\sentry-cli\SKILL.md"   # OpenCode, Codex, Pi, AGY
Get-Item "$env:USERPROFILE\.claude\skills\sentry-cli" -Force | Select-Object Name, LinkType, Target  # Claude Code
```
