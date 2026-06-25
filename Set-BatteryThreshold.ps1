#Requires -RunAsAdministrator
#Requires -Version 5.0
<#
.SYNOPSIS
    Sets Dell battery charge thresholds to protect Li-Po cells.
.PARAMETER StartThreshold
    Percentage at which the battery starts charging. Default: 75.
.PARAMETER StopThreshold
    Percentage at which the battery stops charging. Default: 80.
    Must be at least 5% higher than StartThreshold (BIOS requirement).
.EXAMPLE
    .\Set-BatteryThreshold.ps1
    .\Set-BatteryThreshold.ps1 -StartThreshold 80 -StopThreshold 90
#>

[CmdletBinding()]
param(
    [ValidateRange(20, 95)]
    [int]$StartThreshold = 75,

    [ValidateRange(25, 100)]
    [int]$StopThreshold = 80
)

# BIOS requires minimum 5% gap between start and stop
if (($StopThreshold - $StartThreshold) -lt 5) {
    Write-Error "StopThreshold must be at least 5% higher than StartThreshold. Got: $StartThreshold / $StopThreshold"
    exit 1
}

# DellBIOSProvider does not support ARM64
if ([System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -eq
    [System.Runtime.InteropServices.Architecture]::Arm64) {
    Write-Error "DellBIOSProvider is not supported on ARM64 systems."
    exit 1
}

# Verify module is installed
if (-not (Get-Module -Name DellBIOSProvider -ListAvailable)) {
    Write-Error "DellBIOSProvider module not found. Run install.ps1 first."
    exit 1
}

try {
    Import-Module DellBIOSProvider -ErrorAction Stop
} catch {
    Write-Error "Failed to import DellBIOSProvider: $_"
    exit 1
}

# Check if this Dell model supports battery charge configuration
try {
    $null = Get-Item -Path DellSmbios:\BatterySettings\PrimaryBattChargeCfg -ErrorAction Stop
} catch {
    Write-Error "This Dell model does not support battery charge configuration."
    Write-Error "Check compatibility: https://github.com/rikych-hue/dell-battery-threshold-windows#compatible-models"
    exit 1
}

# Apply settings
try {
    Set-Item -Path DellSmbios:\BatterySettings\PrimaryBattChargeCfg -Value Custom      -ErrorAction Stop
    Set-Item -Path DellSmbios:\BatterySettings\CustomChargeStart     -Value $StartThreshold -ErrorAction Stop
    Set-Item -Path DellSmbios:\BatterySettings\CustomChargeStop      -Value $StopThreshold  -ErrorAction Stop
} catch {
    Write-Error "Failed to apply settings: $_"
    exit 1
}

# Verify — detects silent failure caused by BIOS admin password
$appliedMode  = (Get-Item -Path DellSmbios:\BatterySettings\PrimaryBattChargeCfg).CurrentValue
$appliedStart = (Get-Item -Path DellSmbios:\BatterySettings\CustomChargeStart).CurrentValue
$appliedStop  = (Get-Item -Path DellSmbios:\BatterySettings\CustomChargeStop).CurrentValue

if ($appliedMode -ne "Custom" -or
    [int]$appliedStart -ne $StartThreshold -or
    [int]$appliedStop  -ne $StopThreshold) {
    Write-Warning "Settings were submitted but verification failed."
    Write-Warning "Current BIOS values: Mode=$appliedMode  Start=$appliedStart  Stop=$appliedStop"
    Write-Warning "Most likely cause: your BIOS has an admin password set."
    Write-Warning "To fix: enter BIOS Setup (F2 at boot), remove or disable the admin password, then run this script again."
    exit 1
}

Write-Host ""
Write-Host "Battery thresholds applied and verified:" -ForegroundColor Green
Write-Host "  Start charging below : $appliedStart%"
Write-Host "  Stop charging at     : $appliedStop%"
Write-Host ""
Write-Host "No reboot required. Changes take effect immediately."
