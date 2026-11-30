# Update tern-azdo: pull origin, build release, swap the binary in ~/.cargo/bin, reload the Tern plugin.
# A running tern-azdo.exe is renamed aside (Windows locks it); stale tern-azdo.old*.exe files that
# are no longer locked get deleted. Restart the open Azure DevOps pane to pick up the new binary.
param([switch]$NoPull)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not $NoPull) {
	git fetch origin
	if (git status --porcelain) { throw 'Working tree has changes; commit or stash, or run with -NoPull.' }
	git merge --ff-only '@{u}'
}

cargo build --release
if ($LASTEXITCODE -ne 0) { throw 'cargo build failed' }

$bin = Join-Path $HOME '.cargo\bin'
$live = Join-Path $bin 'tern-azdo.exe'
if (Test-Path $live) {
	Rename-Item $live ("tern-azdo.old{0}.exe" -f [DateTimeOffset]::UtcNow.ToUnixTimeSeconds())
}
Copy-Item (Join-Path $PSScriptRoot 'target\release\tern-azdo.exe') $live

Get-ChildItem $bin -Filter 'tern-azdo.old*.exe' | ForEach-Object {
	try { Remove-Item $_.FullName -ErrorAction Stop } catch { }
}

tern plugin reload azdo
Write-Host ('tern-azdo updated to ' + (git rev-parse --short HEAD))
