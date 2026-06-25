#Requires -RunAsAdministrator
#Requires -Version 5.0
<#
.SYNOPSIS
    Completely removes dell-battery-threshold and restores Dell's default
    Adaptive charging mode (battery charges to 100%).
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

Write-Host ""
Write-Host "dell-battery-threshold for Windows — uninstaller" -ForegroundColor Cyan
Write-Host "-------------------------------------------------"
Write-Host ""

# 1. Remove scheduled task
$taskName = "DellBatteryThreshold"
if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    Write-Host "==> Scheduled task '$taskName' removed." -ForegroundColor Green
} else {
    Write-Host "==> Scheduled task '$taskName' not found (already removed or never installed)."
}

# 2. Remove script files
$TargetDir = "$env:ProgramData\dell-battery-threshold"
if (Test-Path $TargetDir) {
    Remove-Item -Path $TargetDir -Recurse -Force
    Write-Host "==> Script files removed from $TargetDir." -ForegroundColor Green
} else {
    Write-Host "==> No script files found at $TargetDir."
}

# 3. Restore BIOS battery setting to Adaptive (Dell default)
Write-Host "==> Restoring battery charging to Dell Adaptive mode..."
try {
    Import-Module DellBIOSProvider -ErrorAction Stop
    Set-Item -Path DellSmbios:\BatterySettings\PrimaryBattChargeCfg -Value Adaptive -ErrorAction Stop

    $restored = (Get-Item -Path DellSmbios:\BatterySettings\PrimaryBattChargeCfg).CurrentValue
    if ($restored -eq "Adaptive") {
        Write-Host "    Battery charging restored to: Adaptive" -ForegroundColor Green
        Write-Host "    The battery will now charge based on Dell's adaptive algorithm."
        Write-Host "    To charge to 100%: set to 'Standard' in BIOS (F2 at boot)."
    } else {
        Write-Warning "Could not verify restore. Current value: $restored"
        Write-Warning "Manual restore: BIOS Setup (F2 at boot) -> Power Management -> Battery Settings -> Adaptive or Standard"
    }
} catch {
    Write-Warning "Could not restore BIOS setting automatically: $_"
    Write-Warning ""
    Write-Warning "MANUAL RESTORE (two options):"
    Write-Warning "  Option A — BIOS Setup:"
    Write-Warning "    1. Restart and press F2 at the Dell logo"
    Write-Warning "    2. Go to Power Management -> Primary Battery Charge Configuration"
    Write-Warning "    3. Select 'Adaptive' or 'Standard' -> Save (F10)"
    Write-Warning ""
    Write-Warning "  Option B — PowerShell (run as Admin):"
    Write-Warning "    Import-Module DellBIOSProvider"
    Write-Warning "    Set-Item DellSmbios:\BatterySettings\PrimaryBattChargeCfg -Value Adaptive"
}

Write-Host ""
Write-Host "Uninstall complete." -ForegroundColor Green
