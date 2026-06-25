#Requires -RunAsAdministrator
#Requires -Version 5.0
<#
.SYNOPSIS
    Installs dell-battery-threshold: applies charge thresholds and registers
    a Task Scheduler task to re-apply them at every Windows startup.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host ""
Write-Host "dell-battery-threshold for Windows — installer" -ForegroundColor Cyan
Write-Host "-----------------------------------------------"
Write-Host ""

# ARM64 check
if ([System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -eq
    [System.Runtime.InteropServices.Architecture]::Arm64) {
    Write-Error "DellBIOSProvider is not supported on ARM64 systems."
    exit 1
}

# Install DellBIOSProvider if not present
if (-not (Get-Module -Name DellBIOSProvider -ListAvailable)) {
    Write-Host "==> Installing DellBIOSProvider from PSGallery..."
    # Trust PSGallery for this session to avoid interactive prompts
    if ((Get-PSRepository -Name PSGallery).InstallationPolicy -ne 'Trusted') {
        Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
    }
    Install-Module -Name DellBIOSProvider -Force -AllowClobber -Scope AllUsers
    Write-Host "    DellBIOSProvider installed." -ForegroundColor Green
} else {
    Write-Host "==> DellBIOSProvider already installed. OK."
}

# Copy script to a permanent location
$TargetDir    = "$env:ProgramData\dell-battery-threshold"
$TargetScript = "$TargetDir\Set-BatteryThreshold.ps1"
$SourceScript = Join-Path $PSScriptRoot "Set-BatteryThreshold.ps1"

if (-not (Test-Path $SourceScript)) {
    Write-Error "Set-BatteryThreshold.ps1 not found next to install.ps1."
    exit 1
}

Write-Host "==> Copying script to $TargetDir ..."
New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
Copy-Item -Path $SourceScript -Destination $TargetScript -Force
Write-Host "    Done." -ForegroundColor Green

# Apply thresholds immediately
Write-Host "==> Applying battery thresholds now..."
& powershell.exe -NonInteractive -ExecutionPolicy Bypass -File $TargetScript
if ($LASTEXITCODE -ne 0) {
    Write-Error "Threshold application failed. Task Scheduler task was NOT created."
    Write-Error "Fix the error above and re-run install.ps1."
    exit 1
}

# Register Task Scheduler task (runs at every startup as SYSTEM)
$taskName   = "DellBatteryThreshold"
$taskAction = New-ScheduledTaskAction `
    -Execute  "PowerShell.exe" `
    -Argument "-NonInteractive -ExecutionPolicy Bypass -File `"$TargetScript`""
$taskTrigger    = New-ScheduledTaskTrigger -AtStartup
$taskPrincipal  = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$taskSettings   = New-ScheduledTaskSettingsSet `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 3) `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1) `
    -StartWhenAvailable $true

Write-Host "==> Registering Task Scheduler task '$taskName'..."
if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
    Set-ScheduledTask -TaskName $taskName `
        -Action    $taskAction `
        -Trigger   $taskTrigger `
        -Principal $taskPrincipal `
        -Settings  $taskSettings | Out-Null
    Write-Host "    Task updated." -ForegroundColor Green
} else {
    Register-ScheduledTask `
        -TaskName   $taskName `
        -Action     $taskAction `
        -Trigger    $taskTrigger `
        -Principal  $taskPrincipal `
        -Settings   $taskSettings `
        -Description "Set Dell battery charge threshold to protect Li-Po cells (dell-battery-threshold)" | Out-Null
    Write-Host "    Task created." -ForegroundColor Green
}

Write-Host ""
Write-Host "Installation complete." -ForegroundColor Green
Write-Host ""
Write-Host "The battery will now charge between 75% and 80% on every startup."
Write-Host ""
Write-Host "Useful commands:"
Write-Host "  Check task    : Get-ScheduledTask -TaskName 'DellBatteryThreshold'"
Write-Host "  Check thresholds:"
Write-Host "    Import-Module DellBIOSProvider"
Write-Host "    Get-Item DellSmbios:\BatterySettings\PrimaryBattChargeCfg"
Write-Host "    Get-Item DellSmbios:\BatterySettings\CustomChargeStart"
Write-Host "    Get-Item DellSmbios:\BatterySettings\CustomChargeStop"
Write-Host "  Uninstall     : Run uninstall.ps1 as Administrator"
