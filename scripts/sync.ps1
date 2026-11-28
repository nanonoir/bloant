[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$InstallDeps
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$UserHome = $env:USERPROFILE
$UserHomeFwd = $UserHome -replace '\\', '/'
$OpenCodeTarget = Join-Path $UserHome '.config\opencode'
$PiTarget = Join-Path $UserHome '.pi\agent'
$AgyTarget = Join-Path $UserHome '.gemini\config'
$ClaudeTarget = Join-Path $UserHome '.claude'
$ClaudeStateFile = Join-Path $UserHome '.claude.json'
$CodexTarget = Join-Path $UserHome '.codex'
$SkillsTarget = Join-Path $UserHome '.agents\skills'
$NpmGlobalFwd = ($env:APPDATA -replace '\\', '/') + '/npm'

function Ensure-Dir([string]$Path) {
    if (-not (Test-Path $Path)) {
        if ($DryRun) {
            Write-Host "[DryRun] mkdir $Path"
        } else {
            New-Item -ItemType Directory -Path $Path -Force | Out-Null
        }
    }
}

function Copy-Tree([string]$Source, [string]$Target) {
    Ensure-Dir $Target
    Get-ChildItem -Path $Source -Recurse -Force | ForEach-Object {
        $rel = $_.FullName.Substring($Source.Length).TrimStart('\', '/')
        $destPath = Join-Path $Target $rel
        if ($_.PSIsContainer) {
            Ensure-Dir $destPath
        } else {
            Ensure-Dir (Split-Path -Parent $destPath)
            if ($DryRun) {
                Write-Host "[DryRun] copy $rel -> $destPath"
            } else {
                Copy-Item -Path $_.FullName -Destination $destPath -Force
            }
        }
    }
}

function Expand-Template([string]$SourceFile, [string]$DestFile) {
    $content = [System.IO.File]::ReadAllText($SourceFile)
    $content = $content.Replace('{{OPENCODE_CONFIG_DIR}}', ($OpenCodeTarget -replace '\\', '/'))
    $content = $content.Replace('{{NPM_GLOBAL_BIN_DIR}}', $NpmGlobalFwd)
    $content = $content.Replace('{{SKILLS_DIR}}', ($SkillsTarget -replace '\\', '/'))
    if ($content.Contains('{{GITHUB_PERSONAL_ACCESS_TOKEN}}')) {
        $ghToken = $env:GITHUB_PERSONAL_ACCESS_TOKEN
        if (-not $ghToken) {
            Write-Warning "GITHUB_PERSONAL_ACCESS_TOKEN is not set; leaving placeholder in $DestFile"
        } else {
            $content = $content.Replace('{{GITHUB_PERSONAL_ACCESS_TOKEN}}', $ghToken)
        }
    }
    Ensure-Dir (Split-Path -Parent $DestFile)
    if ($DryRun) {
        Write-Host "[DryRun] template $SourceFile -> $DestFile"
    } else {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($DestFile, $content, $utf8NoBom)
    }
}

Write-Host "Deploying bloant harnesses..."
Write-Host "  OpenCode -> $OpenCodeTarget"
Write-Host "  Pi       -> $PiTarget"
Write-Host "  AGY      -> $AgyTarget"
Write-Host "  Claude   -> $ClaudeTarget"
Write-Host "  Codex    -> $CodexTarget"
Write-Host "  Skills   -> $SkillsTarget"

# 1. OpenCode
$OcRepo = Join-Path $RepoRoot 'opencode'
foreach ($dir in @('agents', 'commands', 'opencode-quota', 'vendor')) {
    $srcDir = Join-Path $OcRepo $dir
    if (Test-Path $srcDir) {
        Copy-Tree $srcDir (Join-Path $OpenCodeTarget $dir)
    }
}
foreach ($file in @('AGENTS.md', 'package.json', 'tui-preferences.jsonc')) {
    $srcFile = Join-Path $OcRepo $file
    if (Test-Path $srcFile) {
        if ($DryRun) {
            Write-Host "[DryRun] copy $file -> $(Join-Path $OpenCodeTarget $file)"
        } else {
            Ensure-Dir $OpenCodeTarget
            Copy-Item -Path $srcFile -Destination (Join-Path $OpenCodeTarget $file) -Force
        }
    }
}
Expand-Template (Join-Path $OcRepo 'opencode.json') (Join-Path $OpenCodeTarget 'opencode.json')
Expand-Template (Join-Path $OcRepo 'cli.json') (Join-Path $OpenCodeTarget 'cli.json')
$qtSrc = Join-Path $OcRepo 'opencode-quota\quota-toast.jsonc'
if (Test-Path $qtSrc) {
    Expand-Template $qtSrc (Join-Path $OpenCodeTarget 'opencode-quota\quota-toast.jsonc')
}

# 2. Pi (preserves existing deviceId if settings.json already exists)
$PiRepo = Join-Path $RepoRoot 'pi'
foreach ($dir in @('agents', 'extensions', 'prompts', 'modes', 'themes')) {
    $srcDir = Join-Path $PiRepo $dir
    if (Test-Path $srcDir) {
        Copy-Tree $srcDir (Join-Path $PiTarget $dir)
    }
}
foreach ($file in @('AGENTS.md', 'APPEND_SYSTEM.md', 'mcp.json', 'pi-atelier.json', 'profile-cycler.json', 'subscription-panel.json')) {
    $srcFile = Join-Path $PiRepo $file
    if (Test-Path $srcFile) {
        if ($DryRun) {
            Write-Host "[DryRun] copy $file -> $(Join-Path $PiTarget $file)"
        } else {
            Ensure-Dir $PiTarget
            Copy-Item -Path $srcFile -Destination (Join-Path $PiTarget $file) -Force
        }
    }
}
$piSettingsSrc = Join-Path $PiRepo 'settings.json'
$piSettingsDst = Join-Path $PiTarget 'settings.json'
if ($DryRun) {
    Write-Host "[DryRun] sync settings.json -> $piSettingsDst (preserving local deviceId if present)"
} else {
    Ensure-Dir $PiTarget
    $newSettings = Get-Content $piSettingsSrc -Raw -Encoding UTF8 | ConvertFrom-Json
    if (Test-Path $piSettingsDst) {
        try {
            $oldSettings = Get-Content $piSettingsDst -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($oldSettings.deviceId) {
                $newSettings | Add-Member -NotePropertyName 'deviceId' -NotePropertyValue $oldSettings.deviceId -Force
            }
        } catch {}
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($piSettingsDst, ($newSettings | ConvertTo-Json -Depth 10) + "`n", $utf8NoBom)
}

# 3. Antigravity CLI (preserves config.json, hooks.json, and projects/)
$AgyRepo = Join-Path $RepoRoot 'agy'
if (Test-Path $AgyRepo) {
    foreach ($sub in @('agents', 'skills')) {
        $agySub = Join-Path $AgyRepo $sub
        if (Test-Path $agySub) {
            Copy-Tree $agySub (Join-Path $AgyTarget $sub)
        }
    }
    foreach ($file in @('AGENTS.md')) {
        $srcFile = Join-Path $AgyRepo $file
        if (Test-Path $srcFile) {
            if ($DryRun) {
                Write-Host "[DryRun] copy $file -> $(Join-Path $AgyTarget $file)"
            } else {
                Ensure-Dir $AgyTarget
                Copy-Item -Path $srcFile -Destination (Join-Path $AgyTarget $file) -Force
            }
        }
    }
    foreach ($tpl in @('skills.json', 'mcp_config.json')) {
        $srcTpl = Join-Path $AgyRepo $tpl
        if (Test-Path $srcTpl) {
            Expand-Template $srcTpl (Join-Path $AgyTarget $tpl)
        }
    }
    $slSrc = Join-Path $AgyRepo 'statusline.mjs'
    $permSrc = Join-Path $AgyRepo 'permissions.json'
    $AgyCliDir = Join-Path $UserHome '.gemini\antigravity-cli'
    $slDst = Join-Path $AgyCliDir 'statusline.mjs'
    $agySettingsPath = Join-Path $AgyCliDir 'settings.json'
    if ((Test-Path $slSrc) -or (Test-Path $permSrc)) {
        if ($DryRun) {
            if (Test-Path $slSrc) { Write-Host "[DryRun] copy statusline.mjs -> $slDst (and enable statusLine in settings.json)" }
            if (Test-Path $permSrc) { Write-Host "[DryRun] merge permissions (allow/ask/deny) -> $agySettingsPath (preserving existing rules & trustedWorkspaces)" }
        } else {
            Ensure-Dir $AgyCliDir
            $agySettings = if (Test-Path $agySettingsPath) { Get-Content $agySettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json } else { [pscustomobject]@{} }
            if (Test-Path $slSrc) {
                Copy-Item -Path $slSrc -Destination $slDst -Force
                $slCfg = [pscustomobject]@{
                    type = 'command'
                    command = "node $($slDst -replace '\\', '/')"
                    enabled = $true
                    padding = 0
                    stack_with_default = $false
                }
                $agySettings | Add-Member -NotePropertyName 'statusLine' -NotePropertyValue $slCfg -Force
            }
            if (Test-Path $permSrc) {
                $permDefaults = Get-Content $permSrc -Raw -Encoding UTF8 | ConvertFrom-Json
                if (-not $agySettings.PSObject.Properties['permissions'] -or -not $agySettings.permissions) {
                    $agySettings | Add-Member -NotePropertyName 'permissions' -NotePropertyValue ([pscustomobject]@{}) -Force
                }
                foreach ($bucket in @('allow', 'ask', 'deny')) {
                    if ($permDefaults.PSObject.Properties[$bucket] -and $permDefaults.$bucket) {
                        $existingList = @()
                        if ($agySettings.permissions.PSObject.Properties[$bucket] -and $agySettings.permissions.$bucket) {
                            $existingList = @($agySettings.permissions.$bucket)
                        }
                        $mergedList = @($existingList)
                        foreach ($rule in @($permDefaults.$bucket)) {
                            if ($mergedList -cnotcontains $rule) {
                                $mergedList += $rule
                            }
                        }
                        $agySettings.permissions | Add-Member -NotePropertyName $bucket -NotePropertyValue $mergedList -Force
                    }
                }
            }
            $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
            [System.IO.File]::WriteAllText($agySettingsPath, ($agySettings | ConvertTo-Json -Depth 10) + "`n", $utf8NoBom)
        }
    }
}

# 4. Claude Code (preserves .credentials.json, .claude.json session/oauth state, and synced skills)
$ClaudeRepo = Join-Path $RepoRoot 'claude'
if (Test-Path $ClaudeRepo) {
    foreach ($sub in @('agents', 'skills')) {
        $claudeSub = Join-Path $ClaudeRepo $sub
        if (Test-Path $claudeSub) {
            Copy-Tree $claudeSub (Join-Path $ClaudeTarget $sub)
        }
    }
    foreach ($file in @('CLAUDE.md', 'statusline.mjs')) {
        $srcFile = Join-Path $ClaudeRepo $file
        if (Test-Path $srcFile) {
            if ($DryRun) {
                Write-Host "[DryRun] copy $file -> $(Join-Path $ClaudeTarget $file)"
            } else {
                Ensure-Dir $ClaudeTarget
                Copy-Item -Path $srcFile -Destination (Join-Path $ClaudeTarget $file) -Force
            }
        }
    }

    # Merge portable defaults + statusLine into ~/.claude/settings.json
    $claudeSettingsSrc = Join-Path $ClaudeRepo 'settings.json'
    $claudeSettingsDst = Join-Path $ClaudeTarget 'settings.json'
    $claudeSlDst = Join-Path $ClaudeTarget 'statusline.mjs'
    if (Test-Path $claudeSettingsSrc) {
        if ($DryRun) {
            Write-Host "[DryRun] merge settings.json + statusLine -> $claudeSettingsDst"
        } else {
            Ensure-Dir $ClaudeTarget
            $defaults = Get-Content $claudeSettingsSrc -Raw -Encoding UTF8 | ConvertFrom-Json
            $existing = if (Test-Path $claudeSettingsDst) {
                try { Get-Content $claudeSettingsDst -Raw -Encoding UTF8 | ConvertFrom-Json } catch { [pscustomobject]@{} }
            } else { [pscustomobject]@{} }
            foreach ($prop in $defaults.PSObject.Properties) {
                $existing | Add-Member -NotePropertyName $prop.Name -NotePropertyValue $prop.Value -Force
            }
            if (Test-Path $claudeSlDst) {
                $slCfg = [pscustomobject]@{
                    type = 'command'
                    command = "node $($claudeSlDst -replace '\\', '/')"
                    padding = 0
                }
                $existing | Add-Member -NotePropertyName 'statusLine' -NotePropertyValue $slCfg -Force
            }
            $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
            [System.IO.File]::WriteAllText($claudeSettingsDst, ($existing | ConvertTo-Json -Depth 10) + "`n", $utf8NoBom)
        }
    }

    # Merge mcpServers from bloant/claude/mcp.json into ~/.claude.json without touching auth/session state
    $claudeMcpSrc = Join-Path $ClaudeRepo 'mcp.json'
    if (Test-Path $claudeMcpSrc) {
        if ($DryRun) {
            Write-Host "[DryRun] merge mcpServers -> $ClaudeStateFile"
        } else {
            $mcpRaw = [System.IO.File]::ReadAllText($claudeMcpSrc)
            if ($mcpRaw.Contains('{{GITHUB_PERSONAL_ACCESS_TOKEN}}')) {
                $ghToken = $env:GITHUB_PERSONAL_ACCESS_TOKEN
                if (-not $ghToken) {
                    Write-Warning "GITHUB_PERSONAL_ACCESS_TOKEN is not set; leaving placeholder in Claude mcpServers"
                } else {
                    $mcpRaw = $mcpRaw.Replace('{{GITHUB_PERSONAL_ACCESS_TOKEN}}', $ghToken)
                }
            }
            $mcpObj = $mcpRaw | ConvertFrom-Json
            $stateObj = if (Test-Path $ClaudeStateFile) {
                try { Get-Content $ClaudeStateFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch { [pscustomobject]@{} }
            } else { [pscustomobject]@{} }
            if (-not $stateObj.PSObject.Properties['mcpServers'] -or -not $stateObj.mcpServers) {
                $stateObj | Add-Member -NotePropertyName 'mcpServers' -NotePropertyValue ([pscustomobject]@{}) -Force
            }
            foreach ($srv in $mcpObj.mcpServers.PSObject.Properties) {
                $stateObj.mcpServers | Add-Member -NotePropertyName $srv.Name -NotePropertyValue $srv.Value -Force
            }
            $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
            [System.IO.File]::WriteAllText($ClaudeStateFile, ($stateObj | ConvertTo-Json -Depth 16) + "`n", $utf8NoBom)
        }
    }
}

# 5. Codex CLI (preserves auth.json, history.jsonl, and sessions/)
$CodexRepo = Join-Path $RepoRoot 'codex'
if (Test-Path $CodexRepo) {
    foreach ($sub in @('agents', 'skills')) {
        $codexSub = Join-Path $CodexRepo $sub
        if (Test-Path $codexSub) {
            Copy-Tree $codexSub (Join-Path $CodexTarget $sub)
        }
    }
    foreach ($file in @('AGENTS.md', 'config.toml')) {
        $srcFile = Join-Path $CodexRepo $file
        if (Test-Path $srcFile) {
            if ($DryRun) {
                Write-Host "[DryRun] copy $file -> $(Join-Path $CodexTarget $file)"
            } else {
                Ensure-Dir $CodexTarget
                Copy-Item -Path $srcFile -Destination (Join-Path $CodexTarget $file) -Force
            }
        }
    }
}

# 6. Skills (shared ~/.agents/skills; Claude keeps only claude/skills/init-harness to avoid duplicate skill catalogs in OpenCode)
$SkillsRepo = Join-Path $RepoRoot 'skills'
Copy-Tree $SkillsRepo $SkillsTarget

# Link selected shared skills into ~/.claude/skills via NTFS Junction (single source of truth, no file duplication)
$ClaudeLinkedSkills = @('sentry-cli')
foreach ($skillName in $ClaudeLinkedSkills) {
    $skillSource = Join-Path $SkillsTarget $skillName
    $claudeLink = Join-Path $ClaudeTarget "skills\$skillName"
    if (Test-Path (Join-Path $SkillsRepo $skillName)) {
        if ($DryRun) {
            Write-Host "[DryRun] junction $claudeLink -> $skillSource"
        } else {
            Ensure-Dir (Join-Path $ClaudeTarget 'skills')
            $needsLink = $true
            if (Test-Path $claudeLink) {
                $existingItem = Get-Item $claudeLink -Force
                $existingTarget = if ($existingItem.Target) { @($existingItem.Target)[0] } else { $null }
                if ($existingItem.LinkType -eq 'Junction' -and $existingTarget -eq $skillSource) {
                    $needsLink = $false
                } elseif ($existingItem.LinkType -eq 'Junction' -or $existingItem.LinkType -eq 'SymbolicLink') {
                    $existingItem.Delete()
                } else {
                    Remove-Item -Path $claudeLink -Recurse -Force
                }
            }
            if ($needsLink) {
                New-Item -ItemType Junction -Path $claudeLink -Target $skillSource | Out-Null
            }
        }
    }
}

# 7. Optional dependency install
if ($InstallDeps -and -not $DryRun) {
    Write-Host "Installing OpenCode root dependencies..."
    Push-Location $OpenCodeTarget
    try { npm install } finally { Pop-Location }
}

Write-Host "Done. Existing secrets, auth files, and sessions were not modified."
