<#
.SYNOPSIS
    Scans staged/unstaged added lines in git diff and untracked source files
    for common band-aid, error-swallowing (including multiline blocks), and
    test-weakening patterns.
.NOTES
    Matches are review signals, not automatic failures. Exit code is 0 on clean
    or hits found, 2 if git is missing.
#>
param(
    [string]$RepoPath = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Error "git is not installed or not in PATH."
    exit 2
}

Push-Location $RepoPath
try {
    $inside = git rev-parse --is-inside-work-tree 2>$null
    if ($LASTEXITCODE -ne 0 -or $inside -ne 'true') {
        Write-Output "NOT_A_GIT_REPO: $RepoPath"
        exit 0
    }

    $linePatterns = @(
        @{ Name = 'Test skip/only';          Regex = '(\.skip\b|\.only\b|\bxit\s*\(|\bxdescribe\s*\(|@pytest\.mark\.skip|\bxfail\b|@Ignore\b)' }
        @{ Name = 'Swallowed error/PS';      Regex = '(except\s*:\s*pass|catch\s*\{\s*\}|catch\s*\([^)]*\)\s*\{\s*\}|or\s+die\s*\(|-ErrorAction\s+(SilentlyContinue|Ignore)|2>\$null)' }
        @{ Name = 'Swallowed async';         Regex = '(\.catch\s*\(\s*\(\s*\)\s*=>\s*\{\s*\}\s*\)|unawaited\s*\()' }
        @{ Name = 'Type/lint suppression';   Regex = '(@ts-ignore|@ts-expect-error|\bas\s+any\b|\bas\s+unknown\s+as\b|eslint-disable)' }
        @{ Name = 'Timing sync hack';        Regex = '(\bFuture\.delayed\b|\bsleep\s*\(|\bStart-Sleep\b|\bsetTimeout\s*\()' }
        @{ Name = 'Global state shortcut';   Regex = '(\bwindow\.[A-Za-z_]\w*\s*=|\bglobal\s+\$\w+|\bstatic\s+var\b)' }
        @{ Name = 'Debug logs left behind';  Regex = '(\bconsole\.log\s*\(|\bvar_dump\s*\(|\bdd\s*\()' }
        @{ Name = 'Destructive SQL';         Regex = '\b(DROP\s+TABLE|DROP\s+COLUMN|TRUNCATE\s+TABLE)\b' }
        @{ Name = 'Masking fallback';        Regex = '(\|\|\s*\[\s*\]|\?\?\s*\[\s*\]|\|\|\s*\{\s*\})' }
    )

    $multilinePatterns = @(
        @{ Name = 'Swallowed catch (multiline)'; Regex = '(?m)\bcatch\s*(?:\([^)]*\))?\s*\{\s*\r?\n\s*\}' }
        @{ Name = 'Swallowed async (multiline)'; Regex = '(?m)\.catch\s*\(\s*(?:\([^)]*\)|[A-Za-z_]\w*)\s*=>\s*\{\s*\r?\n\s*\}\s*\)' }
        @{ Name = 'Swallowed except: pass';      Regex = '(?m)\bexcept\b[^\r\n:]*:\s*\r?\n\s*pass\b' }
    )

    $codeExtRegex = '\.(dart|js|jsx|ts|tsx|mjs|cjs|php|py|ps1|psm1|sql|java|kt|swift|sh|html)$'
    $skipDirRegex = '(^|[\\/])(node_modules|\.dart_tool|build|dist|\.git|android[\\/]build|ios[\\/]Pods)([\\/]|$)'

    $hits = @()
    $addedLinesByFile = @{}

    function Scan-DiffStream {
        param([string[]]$DiffLines)
        $currentFile = ''
        $lineNum = 0
        foreach ($line in $DiffLines) {
            if ($line -match '^\+\+\+ b/(.+)$') {
                $currentFile = $Matches[1]
                continue
            }
            if ($line -match '^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@') {
                $lineNum = [int]$Matches[1] - 1
                continue
            }
            if ($line -match '^\+([^\+].*)$') {
                $lineNum++
                $added = $Matches[1]
                if ($currentFile) {
                    if (-not $script:addedLinesByFile.ContainsKey($currentFile)) {
                        $script:addedLinesByFile[$currentFile] = New-Object 'System.Collections.Generic.HashSet[int]'
                    }
                    [void]$script:addedLinesByFile[$currentFile].Add($lineNum)
                }
                if ($currentFile -notmatch $skipDirRegex) {
                    foreach ($p in $linePatterns) {
                        if ($added -match $p.Regex) {
                            $script:hits += [pscustomobject]@{
                                Source  = 'diff'
                                File    = "$($currentFile):$lineNum"
                                Signal  = $p.Name
                                Snippet = $added.Trim()
                            }
                        }
                    }
                }
            }
        }
    }

    $unstaged = git diff --unified=0 --no-color
    if ($unstaged) { Scan-DiffStream -DiffLines $unstaged }

    $staged = git diff --cached --unified=0 --no-color
    if ($staged) { Scan-DiffStream -DiffLines $staged }

    function Get-LineNumberAtOffset {
        param([string]$Text, [int]$Offset)
        if ($Offset -le 0) { return 1 }
        return ([regex]::Matches($Text.Substring(0, $Offset), "`n").Count + 1)
    }

    function Scan-FileMultiline {
        param(
            [string]$RelPath,
            [string]$SourceTag,
            [object]$LineFilterSet
        )
        if ($RelPath -match $skipDirRegex -or $RelPath -notmatch $codeExtRegex) { return }
        if (-not (Test-Path -LiteralPath $RelPath -PathType Leaf)) { return }
        $item = Get-Item -LiteralPath $RelPath
        if ($item.Length -gt 1048576) { return }

        $raw = Get-Content -LiteralPath $RelPath -Raw -Encoding UTF8
        if (-not $raw) { return }

        foreach ($mp in $multilinePatterns) {
            foreach ($m in [regex]::Matches($raw, $mp.Regex)) {
                $startLine = Get-LineNumberAtOffset -Text $raw -Offset $m.Index
                $endLine = Get-LineNumberAtOffset -Text $raw -Offset ($m.Index + $m.Length)
                $inScope = ($null -eq $LineFilterSet)
                if (-not $inScope) {
                    for ($ln = $startLine; $ln -le $endLine; $ln++) {
                        if ($LineFilterSet.Contains($ln)) { $inScope = $true; break }
                    }
                }
                if ($inScope) {
                    $snippet = ($m.Value -replace '\s*\r?\n\s*', ' ').Trim()
                    $script:hits += [pscustomobject]@{
                        Source  = $SourceTag
                        File    = "${RelPath}:${startLine}"
                        Signal  = $mp.Name
                        Snippet = $snippet
                    }
                }
            }
        }
    }

    foreach ($relFile in $addedLinesByFile.Keys) {
        Scan-FileMultiline -RelPath $relFile -SourceTag 'diff' -LineFilterSet $addedLinesByFile[$relFile]
    }

    $untracked = @(git ls-files --others --exclude-standard)
    foreach ($uFile in $untracked) {
        if ($uFile -match $skipDirRegex -or $uFile -notmatch $codeExtRegex) { continue }
        if (-not (Test-Path -LiteralPath $uFile -PathType Leaf)) { continue }
        $item = Get-Item -LiteralPath $uFile
        if ($item.Length -gt 1048576) { continue }

        $lines = @(Get-Content -LiteralPath $uFile -Encoding UTF8)
        for ($i = 0; $i -lt $lines.Count; $i++) {
            $ln = $i + 1
            $lineText = $lines[$i]
            foreach ($p in $linePatterns) {
                if ($lineText -match $p.Regex) {
                    $hits += [pscustomobject]@{
                        Source  = 'untracked'
                        File    = "${uFile}:${ln}"
                        Signal  = $p.Name
                        Snippet = $lineText.Trim()
                    }
                }
            }
        }
        Scan-FileMultiline -RelPath $uFile -SourceTag 'untracked' -LineFilterSet $null
    }

    if ($hits.Count -eq 0) {
        Write-Output "DIFF_SCAN: CLEAN (0 signals in staged/unstaged diff & untracked code files)"
    } else {
        Write-Output "DIFF_SCAN: $($hits.Count) review signal(s) found:"
        $hits | Format-Table -AutoSize -Wrap | Out-String | Write-Output
    }

    if ($untracked.Count -gt 0) {
        Write-Output "UNTRACKED_FILES ($($untracked.Count)):"
        $untracked | ForEach-Object { Write-Output "  $_" }
    }
}
finally {
    Pop-Location
}
