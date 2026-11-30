# Update tern-azdo: pull origin, build release, swap the binary in ~/.cargo/bin, reload the Tern plugin.
# A running tern-azdo.exe is renamed aside (Windows locks it); stale tern-azdo.old*.exe files that
# are no longer locked get deleted. Restart the open Azure DevOps pane to pick up the new binary.
# Last stdout line is the result ("Already up to date ..." or "Updated ..."). -NoReload leaves the
# plugin reload to the caller (the palette command reloads after it has shown its toast).
param([switch]$NoPull, [switch]$NoReload, [switch]$Force)
$ErrorActionPreference = 'Stop'
$PSStyle.OutputRendering = 'PlainText'
$env:NO_COLOR = '1'
$env:CARGO_TERM_COLOR = 'never'
Set-Location $PSScriptRoot

# Plain one-line errors on stderr: the Tern palette command shows the last stderr line in a toast.
trap {
	[Console]::Error.WriteLine($_.Exception.Message)
	exit 1
}

$before = (git rev-parse --short HEAD)
if (-not $NoPull) {
	git fetch origin
	if ($LASTEXITCODE -ne 0) { throw 'git fetch failed' }
	if (git status --porcelain) { throw 'Working tree has changes; commit or stash, or run with -NoPull.' }
	git merge --ff-only '@{u}'
	if ($LASTEXITCODE -ne 0) { throw 'git merge --ff-only failed (local commits not on origin?)' }
}
$after = (git rev-parse --short HEAD)

$bin = Join-Path $HOME '.cargo\bin'
$live = Join-Path $bin 'tern-azdo.exe'
if ($before -eq $after -and -not $Force -and (Test-Path $live) -and ((Get-Item $live).LastWriteTime -ge (Get-Item (Join-Path $PSScriptRoot 'src\app.rs')).LastWriteTime)) {
	Write-Output "Already up to date at $after"
	exit 0
}

cargo build --release 2>&1 | Out-Host
if ($LASTEXITCODE -ne 0) { throw 'cargo build failed' }

if (Test-Path $live) {
	Rename-Item $live ("tern-azdo.old{0}.exe" -f [DateTimeOffset]::UtcNow.ToUnixTimeSeconds())
}
Copy-Item (Join-Path $PSScriptRoot 'target\release\tern-azdo.exe') $live

Get-ChildItem $bin -Filter 'tern-azdo.old*.exe' | ForEach-Object {
	try { Remove-Item $_.FullName -ErrorAction Stop } catch { }
}

if (-not $NoReload) { tern plugin reload azdo | Out-Host }
Write-Output "Updated $before -> $after"
