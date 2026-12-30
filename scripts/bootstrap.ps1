#Requires -Version 7.0
<#
.SYNOPSIS
    Fetches the pinned vouchfx engine commit and builds its CLI.
.DESCRIPTION
    Reads the pinned engine commit SHA from ENGINE_PIN at the repo root,
    shallow-fetches exactly that commit from https://github.com/tomas-rampas/vouchfx
    into .vouchfx-src/, and builds the engine CLI
    (src/Cli/Vouchfx.Cli/Vouchfx.Cli.csproj) in Release configuration. Building
    the CLI project performs the NuGet restore that materialises the Aspire
    AppHost SDK's DCP binaries -- no separate Aspire workload install is needed.

    Idempotent: if .vouchfx-src is already checked out at the pinned SHA, the
    fetch is skipped (the build step still runs, but is a fast no-op
    incremental build).
.EXAMPLE
    ./scripts/bootstrap.ps1
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot      = Split-Path -Parent $PSScriptRoot
$EngineRepoUrl = 'https://github.com/tomas-rampas/vouchfx.git'
$VouchfxSrcDir = Join-Path $RepoRoot '.vouchfx-src'
$CliProjectRel = 'src/Cli/Vouchfx.Cli/Vouchfx.Cli.csproj'

function Write-BootstrapLog {
    param([string]$Message)
    Write-Host "[bootstrap] $Message"
}

function Write-Fail {
    param([string]$Message)
    Write-Host "[bootstrap] ERROR: $Message" -ForegroundColor Red
    exit 1
}

function Assert-Success {
    param([string]$Message)
    if ($LASTEXITCODE -ne 0) {
        Write-Fail $Message
    }
}

function Get-SourceWorktreeStatus {
    $status = git -C $VouchfxSrcDir -c core.longpaths=true status --porcelain --untracked-files=all
    Assert-Success "Could not inspect the source checkout at $VouchfxSrcDir."
    return @($status)
}

function Assert-SourceCheckout {
    $actualSha = (git -C $VouchfxSrcDir -c core.longpaths=true rev-parse HEAD 2>$null)
    Assert-Success "Could not read the source checkout commit at $VouchfxSrcDir."
    if ($actualSha.Trim() -ne $EngineSha) {
        Write-Fail "Source checkout at $VouchfxSrcDir is at $($actualSha.Trim()), expected $EngineSha. Refusing to build an unexpected revision."
    }

    $status = @(Get-SourceWorktreeStatus)
    if ($status.Count -gt 0) {
        Write-Fail "Source checkout at $VouchfxSrcDir is incomplete or modified. Refusing to build or overwrite it; inspect `git -C `"$VouchfxSrcDir`" status` and restore the intended checkout manually."
    }
}

# -- Preflight: required tools ------------------------------------------------
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Fail "git is not installed or not on PATH. Install it from https://git-scm.com/downloads and re-run."
}
if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
    Write-Fail ".NET SDK is not installed or not on PATH. Install the .NET 10 SDK from https://dotnet.microsoft.com/download/dotnet and re-run."
}
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Fail "Docker is not installed or not on PATH. Install Docker Desktop (or the Docker Engine) from https://www.docker.com/products/docker-desktop/ -- the engine orchestrates test topology via containers and cannot run without it."
}
docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Fail "Docker is installed but the daemon is not responding. Start Docker Desktop (or the Docker service) and re-run."
}

$dotnetVersion = $null
try {
    $dotnetVersion = (dotnet --version 2>$null)
} catch {
    $dotnetVersion = $null
}
Write-BootstrapLog "Using dotnet $(if ($dotnetVersion) { $dotnetVersion } else { '<unknown>' })"

# -- Read and validate ENGINE_PIN ----------------------------------------------
$EnginePinFile = Join-Path $RepoRoot 'ENGINE_PIN'
if (-not (Test-Path $EnginePinFile)) {
    Write-Fail "ENGINE_PIN not found at $EnginePinFile."
}

$EngineSha = (Get-Content -Path $EnginePinFile -TotalCount 1).Trim()

if ($EngineSha -match '^0{40}$') {
    Write-Fail "ENGINE_PIN still holds the placeholder SHA (all zeros). Stamp it with a real 40-character commit SHA from https://github.com/tomas-rampas/vouchfx before running bootstrap."
}

if ($EngineSha -notmatch '^[0-9a-fA-F]{40}$') {
    Write-Fail "ENGINE_PIN's first line ('$EngineSha') is not a full 40-character commit SHA. A short SHA or a branch/tag name will not work -- shallow cross-repo fetches require the full SHA."
}

Write-BootstrapLog "Pinned engine commit: $EngineSha"

# -- Fetch the pinned commit (skip if already checked out at that SHA) -------
$CurrentSha = $null
if (Test-Path (Join-Path $VouchfxSrcDir '.git')) {
    try {
        $CurrentSha = (git -C $VouchfxSrcDir rev-parse HEAD 2>$null)
        if ($CurrentSha) { $CurrentSha = $CurrentSha.Trim() }
    } catch {
        $CurrentSha = $null
    }
}

if ($CurrentSha -eq $EngineSha) {
    Write-BootstrapLog ".vouchfx-src is already at the pinned commit ($($EngineSha.Substring(0,12))...) -- skipping fetch."
    Assert-SourceCheckout
} else {
    if (Test-Path $VouchfxSrcDir) {
        $status = @(Get-SourceWorktreeStatus)
        if ($status.Count -gt 0) {
            Write-Fail "Existing source checkout at $VouchfxSrcDir is modified or incomplete. Refusing to erase it while changing pins; inspect `git -C `"$VouchfxSrcDir`" status and preserve any needed work first."
        }
        $shortCurrent = if ($CurrentSha) { $CurrentSha } else { '<none>' }
        Write-BootstrapLog "Removing stale .vouchfx-src (was at $shortCurrent, pin is $($EngineSha.Substring(0,12))...)."
        Remove-Item -Recurse -Force $VouchfxSrcDir
    }

    Write-BootstrapLog "Fetching $EngineSha from $EngineRepoUrl (shallow, depth 1)..."
    New-Item -ItemType Directory -Force -Path $VouchfxSrcDir | Out-Null

    git -C $VouchfxSrcDir init -q
    Assert-Success "git init failed in $VouchfxSrcDir."

    git -C $VouchfxSrcDir remote add origin $EngineRepoUrl
    Assert-Success "git remote add failed in $VouchfxSrcDir."

    git -C $VouchfxSrcDir -c core.longpaths=true fetch --depth 1 origin $EngineSha
    if ($LASTEXITCODE -ne 0) {
        Remove-Item -Recurse -Force $VouchfxSrcDir -ErrorAction SilentlyContinue
        Write-Fail "Could not fetch commit $EngineSha from $EngineRepoUrl. Check the SHA in ENGINE_PIN is correct, reachable in the engine's history, and that you have network access to GitHub."
    }

    git -C $VouchfxSrcDir -c core.longpaths=true checkout -q FETCH_HEAD
    Assert-Success "git checkout FETCH_HEAD failed in $VouchfxSrcDir."

    Write-BootstrapLog "Checked out $EngineSha into .vouchfx-src/"
    Assert-SourceCheckout
}

# -- Build the engine CLI -------------------------------------------------------
$CliProjectPath = Join-Path $VouchfxSrcDir $CliProjectRel
if (-not (Test-Path $CliProjectPath)) {
    Write-Fail "Expected CLI project not found at $CliProjectPath. The engine's repo layout may have changed since this pin was set -- check that src/Cli/Vouchfx.Cli/ exists at commit $EngineSha."
}

Write-BootstrapLog "Building engine CLI (Release)... this also restores the Aspire AppHost SDK's DCP binaries."
# The engine source at ENGINE_PIN (the v1.4.0 tag commit onwards) targets net10.0, the
# runtime this repository requires, so it is built as-is and needs no roll-forward. The
# earlier stopgap pin was a net8.0 build and needed -p:RollForward=Major; if the pin is ever
# moved back to a net8.0 commit, restore that flag. run-sample.* start the CLI with
# `dotnet run --project ... --no-build`, so nothing here depends on the target framework.
# The engine at this pin depends on YamlDotNet 16.3.0 (GHSA-r5w3-c3gf-w53h) and treats
# warnings as errors, so NuGet audit findings would stop the restore. WarningsNotAsErrors
# reports NU1901 to NU1904 as warnings; the audit stays on. Keep the codes equal to those in
# samples/ledger-jsonrpc/runner/Directory.Build.rsp. Remove the argument when ENGINE_PIN
# moves to an engine commit with the fixed YamlDotNet.
dotnet build $CliProjectPath -c Release '-p:WarningsNotAsErrors=NU1901%3BNU1902%3BNU1903%3BNU1904'
Assert-Success "dotnet build failed for $CliProjectPath. See the build output above for details."

Write-BootstrapLog "Bootstrap complete. Engine CLI built from commit $EngineSha."
# Derive the sample list dynamically (mirroring run-sample.ps1's Get-AvailableSample,
# including its missing-directory guard — a corrupted checkout must not fail bootstrap
# after the real work succeeded) so this hint can never drift from the samples the
# runner actually offers.
$SamplesDir = Join-Path $RepoRoot 'samples'
$SampleNames = @(if (Test-Path $SamplesDir) {
    Get-ChildItem -Path $SamplesDir -Directory | Select-Object -ExpandProperty Name | Sort-Object
})
Write-BootstrapLog ("Next: scripts/run-sample.ps1 <{0}|all>" -f ($SampleNames -join '|'))
