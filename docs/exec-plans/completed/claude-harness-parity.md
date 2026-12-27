# ExecPlan: Claude Code Harness Parity & Zero-Duplication Multi-Harness Skills

- **Status:** Completed — Verified by Reviewer (`PASS`)
- **Branch:** `feat/claude-harness-parity`
- **Owner:** Primary Orchestrator
- **Target Harnesses Affected:** Primary: `claude/`; Cross-harness sync & docs: `scripts/sync.ps1`, `README.md`, `docs/sentry-cli.md`, `docs/cf-cli.md` (with verification across OpenCode, AGY, Codex, and Pi)

---

## 1. Objective

Bring the `bloant` Claude Code harness (`claude/`) to operational parity with OpenCode (`opencode/`), Codex (`codex/`), and AGY (`agy/`) while preserving a **single source of truth on disk** (`skills/` → `~/.agents/skills/`) and ensuring **zero duplicate skill catalogs** across OpenCode, AGY, Codex, and Pi.

Specifically:
1. Apply the user's exact Claude Code model & effort lineup across the primary orchestrator session and all specialist subagents.
2. Unify the **Orchestrator Contract** (including `teacher` primary-session handling) into `claude/CLAUDE.md` so Claude Code follows bloant's delegation, ExecPlan, independent review, and archival policies consistently.
3. Expose all 32 shared skills from `skills/` (`~/.agents/skills/`) to Claude Code via NTFS Junctions in `~/.claude/skills/` without duplicating files on disk and without causing duplicate skill catalogs in OpenCode (or any other harness).
4. Add missing security and delegation guardrails to Claude Code (`permissions.deny` / `permissions.ask` in `claude/settings.json` with additive merge in `scripts/sync.ps1`, plus anti-nesting `disallowedTools` in `claude/agents/*.md`).
5. Keep `claude/statusline.mjs` accurate when effort is configured under `modelSettings` (Opus 5.6+).

---

## 2. Context & Confirmed Decisions

### Confirmed Model & Effort Lineup (User-Specified)

| Role | Scope | Target Model (Claude Code Alias / Backing ID) | Target Effort | Current State in `bloant/claude` | Change Required |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `orchestrator` | Primary session (`settings.json`) | `opus` (`claude-opus-5-6`) | `medium` | Model unset; top-level `effortLevel: medium` | Set `"model": "opus"`, `"effortLevel": "medium"`, and `"modelSettings": { "claude-opus-5-6": { "effortLevel": "medium" } }` |
| `explorer` | Subagent (`claude/agents/explorer.md`) | `haiku` (`claude-haiku-5-5`) | `medium` | `haiku`, `medium` | Keep model/effort; add anti-nesting tools |
| `specs-writer` | Subagent (`claude/agents/specs-writer.md`) | `sonnet` (`claude-sonnet-5-6`) | `medium` | `opus`, `medium` | Change `model` `opus` → `sonnet`; add anti-nesting tools |
| `designer` | Subagent (`claude/agents/designer.md`) | `opus` (`claude-opus-5-6`) | `high` | `opus`, `medium` | Change `effort` `medium` → `high`; add anti-nesting tools |
| `implementer` | Subagent (`claude/agents/implementer.md`) | `sonnet` (`claude-sonnet-5-6`) | `medium` | `sonnet`, `medium` | Keep model/effort; add anti-nesting tools |
| `reviewer` | Subagent (`claude/agents/reviewer.md`) | `opus` (`claude-opus-5-6`) | `medium` | `sonnet`, `medium` | Change `model` `sonnet` → `opus`; add anti-nesting tools |
| `fix-agent` | Subagent (`claude/agents/fix-agent.md`) | `opus` (`claude-opus-5-6`) | `high` | `sonnet`, `medium` | Change `model` `sonnet` → `opus` and `effort` `medium` → `high`; add anti-nesting tools |
| `archiver` | Subagent (`claude/agents/archiver.md`) | `haiku` (`claude-haiku-5-5`) | `medium` | `haiku`, `medium` | Keep model/effort; add anti-nesting tools |
| `init` *(unmodified role)* | Subagent (`claude/agents/init.md`) | `sonnet` | `medium` | `sonnet`, `medium` | Keep model/effort; add anti-nesting tools |
| `teacher` *(unmodified role)* | Primary mode via `CLAUDE.md` rule (or `--agent teacher`) | `sonnet` | `medium` | `sonnet`, `medium` | Keep model/effort; add anti-nesting tools; route directly in primary session via `CLAUDE.md` |

> **Alias vs. Exact Model ID Decision:** Subagent frontmatter and `settings.json` `"model"` keep Claude Code's canonical aliases (`opus`, `sonnet`, `haiku`), which resolve to the current `claude-opus-5-6`, `claude-sonnet-5-6`, and `claude-haiku-5-5` models without breaking across minor Anthropic point releases. `modelSettings` additionally keys `"claude-opus-5-6"` explicitly because Claude Code v2.1+ ignores top-level `effortLevel` for Opus 5.5/5.6 unless declared under `modelSettings`. (If the user prefers strict version pinning in subagent frontmatter instead of aliases, that can be flipped trivially before execution.)

### Cross-Harness Skill Discovery Topology (Zero Duplication)

| Harness | Configured Skill Discovery Paths | Impact of Junctioning All 32 Skills into `~/.claude/skills/` | Mitigation / Verification |
| :--- | :--- | :--- | :--- |
| **Claude Code** | `~/.claude/skills/`, `.claude/skills/` (does **not** read `~/.agents/skills/`) | Gains all 32 shared skills + native `init-harness` (= 33 skills total), zero file duplication | Dynamic NTFS Junctions from `~/.agents/skills/<name>` managed by `sync.ps1` |
| **OpenCode** | `~/.config/opencode/skills/`, `~/.agents/skills/`, **and `~/.claude/skills/`** | **Would duplicate** all 32 skills + pull in Claude's `init-harness` if unmitigated | Set User env var `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1` idempotently in `sync.ps1` so OpenCode skips `~/.claude/skills/` and reads only `~/.agents/skills/` |
| **AGY** | `~/.gemini/config/skills/` + `{{SKILLS_DIR}}` (`~/.agents/skills/`) via `agy/skills.json` | None (does not scan `~/.claude/skills/`) | Verify skill count unchanged |
| **Codex CLI** | `~/.agents/skills/`, `~/.codex/skills/` | None (does not scan `~/.claude/skills/`) | Verify skill count unchanged |
| **Pi** | `~/.pi/agent/skills/`, `~/.agents/skills/` (no `~/.claude/skills` in `pi/settings.json`; `pi-claude-code` routes `claude -p` as model provider) | Expected none (and Pi deduplicates colliding skill names/symlinks by design) | Verify post-sync in Pi that no skill warnings or duplicates appear |

---

## 3. Scope

### In Scope
- `claude/CLAUDE.md` — unify Working Principles + Orchestrator Contract + Claude Role Routing table + `teacher` primary-session directive.
- `claude/settings.json` — set primary `"model": "opus"`, `"effortLevel": "medium"`, `"modelSettings": { "claude-opus-5-6": { "effortLevel": "medium" } }`, `"syncClaudeAiSkills": false`, and `permissions` (`deny` and `ask` guardrails).
- `claude/statusline.mjs` — resolve configured effort from `modelSettings[modelId].effortLevel` (and alias fallback) before falling back to top-level `effortLevel`.
- `claude/agents/*.md` — update `model`, `effort`, and `disallowedTools` frontmatter across all 9 agent definitions (`explorer`, `specs-writer`, `designer`, `implementer`, `reviewer`, `fix-agent`, `archiver`, `init`, `teacher`).
- `scripts/sync.ps1` —
  1. Additive merge for Claude `settings.json` (`modelSettings` per-key merge + `permissions.allow`/`ask`/`deny` deduplicated merge, preserving user-local rules instead of clobbering `permissions`).
  2. Dynamic NTFS Junction creation for all skill directories in `skills/` into `~/.claude/skills/` (with collision guard against `claude/skills/*` and safe pruning of stale junctions pointing inside `~/.agents/skills/`).
  3. Idempotent User environment variable `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1` setup (respecting `-DryRun`).
- `README.md`, `docs/sentry-cli.md`, `docs/cf-cli.md` — update the `claude/` and `skills/` documentation rows in `README.md`, and update stale `$ClaudeLinkedSkills` uninstall instructions in `docs/sentry-cli.md` and `docs/cf-cli.md` to reflect dynamic junction discovery and automatic orphan pruning.

### Explicitly Out of Scope
- Modifying `opencode/opencode.json`, `opencode/agents/*`, `opencode/system-permissions.json`, `agy/*`, `codex/*`, `pi/*`, or any skill bodies under `skills/` (unless post-sync validation reveals the OpenCode env var fallback is needed — see Section 6).
- Renaming Claude's `/init-harness` skill to `/init` (intentionally distinct to avoid colliding with Claude Code's built-in `/init` command).
- Preloading all skills statically via subagent frontmatter `skills: [...]` (would bloat every subagent's initial context; subagents retain dynamic on-demand discovery via the `Skill` tool).
- OS-level Claude Code sandbox (`sandbox.filesystem.denyRead`) enablement (kept out of scope to avoid breaking Windows developer shell tooling without explicit opt-in; documented as a known boundary below).
- Git push, PR creation, or merge (requires explicit user authorization).

---

## 4. Detailed Execution Plan

### Step 1: Unify Orchestrator Contract in `claude/CLAUDE.md`
Replace the current `opencode/AGENTS.md`-only copy in `claude/CLAUDE.md` with a cohesive `# Working Principles & Orchestrator Contract` modeled on `codex/AGENTS.md` and `agy/AGENTS.md`, while preserving all valuable `Execution Safety` and `Validation` details:
- Keep concise Working Principles (`Communication`, `Context and Sources of Truth`, `Scope Protection`, `Execution Safety & Git Delivery`).
- Add `## Orchestration & Role Routing`:
  - Define direct execution (small local maintenance/presentation adjustments or explicit direct requests) vs. important changes (behavior, architecture, integrations, or multi-area changes requiring an ExecPlan before implementation; specs/design docs optional and proportional).
  - Add the Claude Code native subagent routing table (`~/.claude/agents/*.md`) reflecting the exact new model & effort matrix (`explorer`, `specs-writer`, `designer`, `implementer`, `reviewer`, `fix-agent`, `archiver`, `init`) plus expected handoff inputs per role (aligned with `opencode/agents/orchestrator.md`).
  - Add explicit `teacher` rule: *"When the user explicitly requests teaching or guided learning mode, follow `~/.claude/agents/teacher.md` directly in the primary session and do not delegate."*
  - Clarify that subagents run on their frontmatter-pinned models/efforts and must not spawn nested subagents; keep GitHub write operations (push, PR, merge) in the primary session under explicit user authorization.
- Keep `## Validation & Completion`:
  - Role-specific validation ownership (implementer self-check, reviewer acceptance validation, fix-agent fix verification).
  - Focused tests on feature/develop branches; full suites only for pre-PR targeting `main`.
  - Load `testing` skill for test-related tasks (now actually available in `~/.claude/skills/testing`!).
  - Important work completion gate: implementation → independent `reviewer` → `fix-agent` for findings → `archiver` for documentation reconciliation and ExecPlan closure.

### Step 2: Update Subagent Frontmatter in `claude/agents/*.md`
Keep all 9 agent Markdown bodies intact (preserving 100% contract parity with `opencode/agents/*.md`) and update YAML frontmatter only:
- `claude/agents/explorer.md`: `model: haiku`, `effort: medium`, `disallowedTools: Write, Edit, NotebookEdit, Agent, Task`
- `claude/agents/specs-writer.md`: `model: sonnet`, `effort: medium`, `disallowedTools: Agent, Task`
- `claude/agents/designer.md`: `model: opus`, `effort: high`, `disallowedTools: Agent, Task`
- `claude/agents/implementer.md`: `model: sonnet`, `effort: medium`, `disallowedTools: Agent, Task`
- `claude/agents/reviewer.md`: `model: opus`, `effort: medium`, `disallowedTools: Write, Edit, NotebookEdit, Agent, Task`
- `claude/agents/fix-agent.md`: `model: opus`, `effort: high`, `disallowedTools: Agent, Task`
- `claude/agents/archiver.md`: `model: haiku`, `effort: medium`, `disallowedTools: Agent, Task`
- `claude/agents/init.md`: `model: sonnet`, `effort: medium`, `disallowedTools: Agent, Task`
- `claude/agents/teacher.md`: `model: sonnet`, `effort: medium`, `disallowedTools: Agent, Task`

*(Blocking both `Agent` and `Task` in `disallowedTools` covers both modern Claude Code v2.1 `Agent` and legacy `Task` tool aliases cleanly.)*

### Step 3: Update `claude/settings.json` (Model, Effort & Guardrails)
Update `claude/settings.json` with:
- `"model": "opus"`
- `"effortLevel": "medium"`
- `"modelSettings": { "claude-opus-5-6": { "effortLevel": "medium" } }`
- `"syncClaudeAiSkills": false`
- `"permissions"`:
  - `"ask"`:
    - `Bash(git push *)`, `Bash(git * push *)`
    - `Bash(gh pr create*)`
    - `Bash(gh pr merge*)`
  - `"deny"`:
    - Destructive Git commands (mirroring `opencode/system-permissions.json` & `agy/permissions.json`, including `git <global-flags> <cmd>` wildcard variants such as `git -C <dir> ...`):
      - `Bash(git reset *--hard*)`, `Bash(git * reset *--hard*)`
      - `Bash(git clean *)`, `Bash(git * clean *)`
      - `Bash(git push *--force*)`, `Bash(git * push *--force*)`, `Bash(git push -f*)`, `Bash(git push * -f*)`, `Bash(git * push -f*)`, `Bash(git * push * -f*)`, `Bash(git push *--mirror*)`, `Bash(git * push *--mirror*)`, `Bash(git push *--delete*)`, `Bash(git * push *--delete*)`, `Bash(git push -d*)`, `Bash(git push * -d*)`, `Bash(git * push -d*)`, `Bash(git * push * -d*)`, `Bash(git push * +*)`, `Bash(git * push * +*)`, `Bash(git push * :*)`, `Bash(git * push * :*)`
      - `Bash(git checkout *-- *)`, `Bash(git checkout .)`, `Bash(git checkout * .)`, `Bash(git checkout *--force*)`, `Bash(git checkout -f*)`, `Bash(git checkout * -f*)`, `Bash(git checkout -B*)`, `Bash(git checkout * -B*)`, `Bash(git * checkout *-- *)`, `Bash(git * checkout *--force*)`, `Bash(git * checkout * -f*)`, `Bash(git * checkout * -B*)`
      - `Bash(git switch *--discard-changes*)`, `Bash(git switch *--force*)`, `Bash(git switch -f*)`, `Bash(git switch * -f*)`, `Bash(git * switch *--discard-changes*)`, `Bash(git * switch *--force*)`, `Bash(git * switch * -f*)`
      - `Bash(git restore *)`, `Bash(git * restore *)`
      - `Bash(git branch *--force*)`, `Bash(git branch -f*)`, `Bash(git branch * -f*)`, `Bash(git * branch *--force*)`, `Bash(git * branch * -f*)`
      - `Bash(git stash clear*)`, `Bash(git stash drop*)`, `Bash(git * stash clear*)`, `Bash(git * stash drop*)`
      - `Bash(git filter-branch*)`, `Bash(git filter-repo*)`, `Bash(git * filter-branch*)`, `Bash(git * filter-repo*)`
    - Sensitive file protection across `Read(...)`, `Edit(...)`, and `Write(...)` (using Claude Code's verified global-settings path anchor syntax — **no leading single `/`**, which would wrongly anchor to `~/.claude/`):
      - CWD/project-relative globs (mirrored across `Read(...)`, `Edit(...)`, and `Write(...)`):
        - `.env`, `.env.*`, `*.env`, `*.env.*`, `**/.env`, `**/.env.*`, `**/*.env`, `**/*.env.*`, `**/*.key`, `**/*.pem`, `**/credentials.json`, `**/secrets/**`, `**/.credentials/**`
      - Home-anchored paths (mirrored across `Read(...)`, `Edit(...)`, and `Write(...)`):
        - `~/.ssh/**`, `~/.aws/credentials`, `~/.config/gh/hosts.yml`

*(Note on precedence & scope: Claude Code evaluates `deny` → `ask` → `allow`, so `Bash(git push *--force*)` and `Bash(git * push *--force*)` in `deny` strictly override `Bash(git push *)` / `Bash(git * push *)` in `ask`. Because Claude Code permission rules are per-tool — `Read(...)` blocks `Read` (and best-effort `Grep`/`Glob`), not `Edit` or `Write` — the sensitive paths are denied explicitly across `Read`, `Edit`, and `Write`.)*

### Step 4: Update `claude/statusline.mjs` Effort Lookup
Update `getConfiguredEffort(modelId)` in `claude/statusline.mjs` so that:
- `main()` explicitly passes `data.model?.id` (not `rawModel`, which prefers `data.model?.display_name` like `"Opus 5.6"`).
- When stdin `data.model?.effort` / `data.effort_level` is absent, `getConfiguredEffort(modelId)` checks:
  1. Exact key `parsed?.modelSettings?.[modelId]?.effortLevel`
  2. Normalized key stripping context/date suffixes (e.g., `claude-opus-5-6[1m]` → `claude-opus-5-6`) or family alias match (`opus`, `sonnet`, `haiku`) in `parsed?.modelSettings`
  3. Fallback to top-level `parsed?.effortLevel`

This guarantees the statusline displays the true configured effort (`medium`) for Opus 5.6 even when stdin reports display names or suffixed model IDs.

### Step 5: Upgrade `scripts/sync.ps1` (Additive Merge, All-32 Junctions, Orphan Pruning & OpenCode Env Var)
1. **Add `Ensure-UserEnvVar([string]$Name, [string]$Value)` helper:**
   - Checks `[Environment]::GetEnvironmentVariable($Name, 'User')`.
   - If already equal to `$Value`, performs a no-op; if different or missing, logs `[DryRun] set User env $Name=$Value` under `-DryRun`, or persists via `[Environment]::SetEnvironmentVariable($Name, $Value, 'User')` and sets `$env:$Name = $Value` in the active session.
   - Invoke `Ensure-UserEnvVar 'OPENCODE_DISABLE_CLAUDE_CODE_SKILLS' '1'` during sync.
2. **Fix Claude `settings.json` merge (preserve local state):**
   - Replace the shallow top-level property overwrite loop for `permissions` and `modelSettings`:
     - For `permissions`: merge `allow`, `ask`, and `deny` arrays additively with case-sensitive deduplication (`-cnotcontains`), identical to AGY's merge logic.
     - For `modelSettings`: merge per-model entries additively AND merge sub-properties inside each existing `modelSettings.<modelId>` object (e.g., updating `effortLevel` while preserving any other user-local per-model keys such as auto-compact settings).
     - For scalar defaults (`model`, `effortLevel`, `syncClaudeAiSkills`): update from `bloant/claude/settings.json`.
     - For `statusLine`: preserve existing logic.
3. **Dynamic NTFS Junctions for all shared skills into `~/.claude/skills/` (PowerShell 5.1 safe):**
   - Update the stale comment at `scripts/sync.ps1:444` and replace hardcoded `$ClaudeLinkedSkills = @('sentry-cli', 'cf-cli')` with dynamic discovery of all immediate subdirectories in `$SkillsRepo` (`Get-ChildItem -Path $SkillsRepo -Directory`).
   - Collect native Claude skill names from `$ClaudeRepo\skills` (currently `init-harness`) and skip with a warning if a shared skill ever collides with a Claude-native skill name.
   - Normalize junction targets via a small helper: take `@($item.Target)[0]`, strip any leading `\\?\` extended-path prefix, trim trailing `\` / `/`, and compare case-insensitively (`OrdinalIgnoreCase`).
   - Detect existing links (including **dangling/broken** junctions, where `Test-Path` returns `$false` in Windows PowerShell 5.1!) using `Get-Item -LiteralPath $claudeLink -Force -ErrorAction SilentlyContinue`.
   - **Never call `Remove-Item -Recurse -Force` on an NTFS Junction or SymbolicLink** (in PS 5.1 that can traverse into `~/.agents/skills/<name>` and delete target files): always remove junctions/symlinks strictly via `$existingItem.Delete()`, and only use `Remove-Item -Recurse -Force` if replacing a real non-reparse directory.
   - **Safe orphan junction pruning:** scan existing items in `~/.claude/skills` with `Get-ChildItem -LiteralPath (Join-Path $ClaudeTarget 'skills') -Force`; for each item where `$item.LinkType -eq 'Junction'`, normalize its target and verify it strictly resides under `$normalizedSkillsTarget\` (case-insensitive). If its name is no longer in `$SkillsRepo` (and not a native Claude skill), delete **only** the junction using `$item.Delete()` (respecting `-DryRun`). Never touch real directories (`init-harness`, `synced`, user-local skills) or junctions pointing outside `~/.agents/skills`.

### Step 6: Reconcile `README.md`, `docs/sentry-cli.md`, and `docs/cf-cli.md`
- **`README.md`**: update the `claude/` and `skills/` rows (and Quick Start summary if relevant) to accurately reflect Claude Code's unified `CLAUDE.md` (Orchestrator contract + `teacher` primary handling), updated model/effort matrix (`opus`/`sonnet`/`haiku` at `medium`/`high`), `permissions` guardrails (`deny`/`ask`), `modelSettings`, all 32 shared skills linked via NTFS Junctions, and `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1`.
- **`docs/sentry-cli.md` (line ~120)** and **`docs/cf-cli.md` (line ~177)**: remove the stale instruction to delete the skill from `$ClaudeLinkedSkills` in `scripts/sync.ps1`, replacing it with the actual workflow (delete from `skills/<name>/` and `~/.agents/skills/<name>`, then re-run `scripts/sync.ps1` to automatically prune the stale Claude junction).

---

## 5. Risks, Edge Cases & Mitigations

| Risk / Edge Case | Impact | Mitigation / Contingency |
| :--- | :--- | :--- |
| **OpenCode env var version quirk:** some OpenCode versions may treat `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1` broadly or require a terminal restart to pick up a new User env var | OpenCode could either still show duplicates (before restart) or hide `~/.agents/skills/` | 1) Restart terminal after `sync.ps1`. 2) Validate OpenCode's visible skill list explicitly. 3) **Contingency fallback:** if OpenCode hides `~/.agents/skills/` when `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1` is set, add `"skills": ["~/.agents/skills"]` explicitly in `opencode/opencode.json`. |
| **Pi skill collision:** Pi (`pi-mono` + `pi-claude-code`) may scan `~/.claude/skills` depending on version | Duplicate or warning logs in Pi | Validate Pi post-sync. Pi deduplicates by skill name/symlink by default; if warnings appear, configure explicit skill dir exclusion in `pi/settings.json`. |
| **`Read`/`Edit`/`Write` deny rules do not block `Bash` shell reads** (e.g., `cat .env` via Bash) | Secret read/write via shell is still possible unless OS sandbox is enabled | Documented known boundary (same as OpenCode's `read` vs `shell` rule split). Avoid enabling Claude OS sandbox globally without user opt-in to prevent breaking Windows CLI workflows. |
| **Git flag-before-subcommand bypass in `Bash(...)` glob rules** (e.g., `git -C repo push --force`) | Glob matching is less expressive than regex (unlike AGY) | Add both `git <cmd>` and `git * <cmd>` patterns across `deny` and `ask` (including `git * push *`), plus rely on `CLAUDE.md` scope/safety rules. |
| **Existing user-local `permissions` or `modelSettings` in `~/.claude/settings.json` overwritten** | Loss of user-approved local tool permissions or per-model tuning | Explicitly implement additive deduplicated merge for `permissions` and nested per-model property merge for `modelSettings` in `scripts/sync.ps1`. |
| **PowerShell 5.1 NTFS Junction hazards** (dangling links invisible to `Test-Path`, `\\?\` target prefix, `Remove-Item -Recurse` traversing target) | Accidental deletion inside `~/.agents/skills/` or sync failure on dangling links | Detect links with `Get-Item -LiteralPath -Force -ErrorAction SilentlyContinue`, normalize `@($item.Target)[0]` (strip `\\?\`, trim `\`), always delete junctions via `$item.Delete()` (never `Remove-Item -Recurse`), and prune only junctions strictly targeting `$SkillsTarget\`. |

---

## 6. Validation Plan

### Automated / Local Checks (During Implementation & Independent Review)
1. **JSON & JS syntax checks:**
   - Validate `claude/settings.json` parses cleanly as UTF-8 JSON (`ConvertFrom-Json` / `node -e "JSON.parse(...)"`).
   - Validate `claude/statusline.mjs` with `node --check claude/statusline.mjs` plus a mock stdin smoke test verifying `modelSettings["claude-opus-5-6"].effortLevel` renders `medium` when stdin omits `effort`.
2. **Agent frontmatter integrity check:**
   - Scripted check over all 9 `claude/agents/*.md` files verifying exact `name`, `model`, `effort`, and `disallowedTools` values match the confirmed matrix, and that Markdown bodies remain identical to `opencode/agents/*.md` (for the 8 shared roles).
3. **PowerShell parser & DryRun verification:**
   - Parse `scripts/sync.ps1` via `[System.Management.Automation.Language.Parser]::ParseFile(...)` (zero syntax errors).
   - Run `powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1 -DryRun` and verify:
     - Shows all 32 shared skill junctions (`~/.claude/skills/<name> -> ~/.agents/skills/<name>`), skips `init-harness`, sets `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1`, and shows additive settings merge.
     - Zero files modified during `-DryRun`.

### Live Deployment & Cross-Harness Smoke Checks (Post-Approval, Outside Sandbox / User Terminal)
1. Run `powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1` (idempotency check: run twice, verify zero errors and no duplicate permission entries in `~/.claude/settings.json`).
2. **Claude Code:** start a new terminal session; verify `/agents` shows the 9 roles with updated models/efforts, `/skills` (or `/skill-doctor`) lists all 33 skills (`init-harness` + 32 shared), statusline shows `Opus ... medium`, and test a harmless denied action (e.g., asking to read a dummy `.env`) to confirm deny enforcement.
3. **OpenCode:** in a **new** terminal (so `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1` is loaded), verify the 32 shared skills appear once each and `init-harness` does **not** appear.
4. **AGY, Codex, Pi:** verify zero duplicate skills in each harness.

---

## 7. Progress

- [x] Branch `feat/claude-harness-parity` created
- [x] ExecPlan drafted (`docs/exec-plans/active/claude-harness-parity.md`)
- [x] Independent `reviewer` verification of ExecPlan (no gaps/flaws) — `PASS` after fixing 3 warnings + 1 suggestion
- [x] User approval of ExecPlan
- [x] Implementation of Steps 1–6
- [x] Independent `reviewer` acceptance review & fixes (`PASS`, zero material findings)
- [x] ExecPlan closure via `archiver`

---

## Implementation Outcome

### Implemented
- `claude/CLAUDE.md`: Unified `# Working Principles & Orchestrator Contract` with Claude native subagent routing table and explicit primary-session `teacher` directive.
- `claude/agents/*.md` (all 9): Updated YAML frontmatter (`model`, `effort`, `disallowedTools`) to the confirmed lineup (`explorer`/`archiver`: `haiku`/`medium`; `specs-writer`/`implementer`/`init`/`teacher`: `sonnet`/`medium`; `reviewer`: `opus`/`medium`; `designer`/`fix-agent`: `opus`/`high`; `Write, Edit, NotebookEdit, Agent, Task` on `explorer` & `reviewer`, `Agent, Task` on all other roles) while preserving Markdown bodies intact.
- `claude/settings.json`: Configured primary `"model": "opus"`, `"effortLevel": "medium"`, `"modelSettings": { "claude-opus-5-6": { "effortLevel": "medium" } }`, `"syncClaudeAiSkills": false`, 4 `permissions.ask` rules (including `Bash(git * push *)`), and 104 `permissions.deny` rules (56 destructive git variants + 16×3 symmetric `Read`/`Edit`/`Write` sensitive-path rules with zero single-leading-`/` path anchors).
- `claude/statusline.mjs`: Updated `getConfiguredEffort(modelId)` and `main()` to pass `data.model?.id` and resolve `modelSettings` (exact, bracket-stripped `[1m]`, date-stripped, case-insensitive, family fallback) before falling back to top-level `effortLevel`.
- `scripts/sync.ps1`: Added `Ensure-UserEnvVar` (`OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1`), `Normalize-LinkTarget`, additive deduplicated `permissions` merge + nested `modelSettings` sub-property merge for `~/.claude/settings.json`, dynamic NTFS Junction discovery for all 32 shared skills with native-skill collision guard (`init-harness`), PS 5.1 dangling-link detection (`Get-Item -LiteralPath -Force`), strict `$item.Delete()` removal, and safe orphan junction pruning strictly under `$SkillsTarget\`.
- `README.md`, `docs/sentry-cli.md`, `docs/cf-cli.md`: Reconciled documentation and removed all stale `$ClaudeLinkedSkills` references.

### Deviations from Design
None.

### Validation
- **Independent Reviewer (`reviewer-2`, `Gemini Neon (Medium)`):** `PASS` — zero material findings.
- `git status` / `git diff`: Confirmed exact scope (16 files modified + ExecPlan); `opencode/*`, `agy/*`, `codex/*`, `pi/*`, `skills/*` untouched.
- 9/9 `claude/agents/*.md` frontmatter + body parity verification against `opencode/agents/*.md`: `PASS`.
- `claude/settings.json` JSON parse + 104 `deny` / 4 `ask` symmetry & anchor check: `PASS`.
- `node --check claude/statusline.mjs` + 10/10 mock-stdin smoke tests in isolated scratch `HOME`: `PASS`.
- `scripts/sync.ps1` PowerShell AST parse (0 errors), isolated `-DryRun` with redirected `USERPROFILE` (32/32 junctions, `init-harness` skipped, `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1` dry-run, pre-populated `settings.json` untouched), and 2-run PS 5.1 additive merge idempotency test: `PASS`.
- Repo-wide search for `$ClaudeLinkedSkills`: 0 stale matches outside ExecPlan.

### Follow-up
- Dynamic NTFS Junction creation (`New-Item -ItemType Junction`) and orphan-junction pruning with a live pre-existing junction returned `Access is denied` inside the Windows sandbox (verified via static inspection + `-DryRun`).
- Live deployment (`powershell -ExecutionPolicy Bypass -File .\scripts\sync.ps1`, run twice for idempotency) and new-terminal cross-harness smoke checks across Claude Code (33 skills, `/agents`, statusline, deny enforcement), OpenCode (32 skills without duplicates or `init-harness`; contingency fallback `"skills": ["~/.agents/skills"]` in `opencode/opencode.json` if needed), AGY, Codex, and Pi remain as operator post-deployment steps in the user's terminal.
