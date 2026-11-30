# =============================================================================
# PowerShell Profile — modern interactive defaults
# =============================================================================

# ── Environment ─────────────────────────────────────────────────────────────
$env:EDITOR  ??= 'nvim'
$env:VISUAL  ??= 'nvim'
$env:PAGER   ??= 'delta'

# ── AWS ─────────────────────────────────────────────────────────────────────
$env:AWS_PROFILE = 'gamekit-next-aq-prod-aws-bedrock-136172187201'
$env:CLAUDE_CODE_USE_BEDROCK = 1
$env:AWS_REGION = 'us-east-1'
$env:AWS_DEFAULT_REGION = $env:AWS_REGION

# ── PATH ────────────────────────────────────────────────────────────────────
$env:PATH = @(
  $env:PATH
  '~/.local/bin'
  '~/.dotnet/tools'
  '~/.cargo/bin'
  '~/.bun/bin'
) -join ':'

# ── PSStyle ─────────────────────────────────────────────────────────────────
$PSStyle.FileInfo.Directory          = "`e[34;1m"
$PSStyle.FileInfo.SymbolicLink       = "`e[36m"
$PSStyle.FileInfo.Executable         = "`e[32m"
$PSStyle.Progress.View               = 'Classic'

# ── PSReadLine ──────────────────────────────────────────────────────────────
Set-PSReadLineOption `
  -HistoryNoDuplicates `
  -HistorySearchCursorMovesToEnd `
  -MaximumHistoryCount     10000 `
  -PredictionSource        HistoryAndPlugin `
  -PredictionViewStyle     ListView `
  -BellStyle               None `
  -Colors                  @{ Command = 'Yellow'; Parameter = 'Green'; String = 'Cyan' }

# Key handlers
Set-PSReadLineKeyHandler -Key UpArrow       -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow     -Function HistorySearchForward
Set-PSReadLineKeyHandler -Key Tab           -Function MenuComplete
Set-PSReadLineKeyHandler -Chord 'Ctrl+u'   -Function BackwardDeleteLine
Set-PSReadLineKeyHandler -Chord 'Ctrl+k'   -Function ForwardDeleteLine
Set-PSReadLineKeyHandler -Chord 'Ctrl+w'   -Function BackwardDeleteWord

# Store previous command's output in $__
$PSDefaultParameterValues['Out-Default:OutVariable'] = '__'

# ── Aliases ─────────────────────────────────────────────────────────────────
Remove-Alias -Name grep -ErrorAction SilentlyContinue  # don't shadow system grep
Set-Alias -Name lg    -Value lazygit
Set-Alias -Name which -Value Get-Command
Set-Alias -Name open  -Value Invoke-Item


function cld
{ claude --dangerously-skip-permissions 
}
function omp ([Parameter(ValueFromRemainingArguments=$true)] [string[]] $PassThrough)
{ F:/repo/oh-my-pi/worktrees/pwsh/packages/coding-agent/dist/omp.exe $PassThrough
}
function touch
{ New-Item -ItemType File -Path $args -Force 
}
function ll
{ Get-ChildItem -Force @args 
}
function ..
{ Set-Location .. 
}
function ...
{ Set-Location ../.. 
}
function ....
{ Set-Location ../../.. 
}

# ── Prompt (Starship) ───────────────────────────────────────────────────────
if (Get-Command starship -ErrorAction SilentlyContinue)
{
  $ENV:STARSHIP_CONFIG ??= "$HOME/.config/starship.toml"
  Invoke-Expression (&starship init powershell)
}

