# dell-battery-threshold-windows

Battery charge threshold protection for Dell laptops on Windows.

Sets the battery to stop charging at **80%** and resume at **75%**, keeping
Li-Po cells in the range where they degrade slowest. A Task Scheduler task
re-applies the setting at every Windows startup so it survives reboots.

> This is a personal project that worked on my machine and is shared in case
> it helps others. **Each person is responsible for their own installation.**
> Read the [Disclaimer](#disclaimer) before using.

> **Linux user?** See the companion project:
> [dell-battery-threshold](https://github.com/rikych-hue/dell-battery-threshold)

---

## Why 75–80%?

Li-Po cells degrade fastest when kept near 100% charge. Limiting to 80% can
extend battery useful life from 3–5 years to 12–17 years under typical use.

| Charging habit | Estimated useful life |
|---|---|
| Always to 100% (default) | 3–5 years |
| Limited to 80% | 12–17 years |

---

## Compatible models

Uses **DellBIOSProvider** — an official Dell PowerShell module published by Dell
on PSGallery. Works on Dell models whose BIOS exposes battery charge configuration.

**Known compatible families:**
- Latitude (most models, 2015 and newer)
- Precision (most models, 2015 and newer)
- XPS (most models)
- Inspiron (varies by model — check compatibility step below)
- Vostro (varies by model)
- G Series / Alienware (most models)

**Not compatible:**
- Dell ARM64 devices (DellBIOSProvider limitation)
- Very old models (pre-2015) without BIOS battery settings
- Dell desktops and all-in-ones
- Non-Dell laptops (use manufacturer's own tool)

**Check before installing:**
```powershell
# Run in PowerShell as Administrator
Install-Module DellBIOSProvider -Force -Scope AllUsers
Import-Module DellBIOSProvider
Get-Item DellSmbios:\BatterySettings\PrimaryBattChargeCfg
```
If it returns a value — your model is compatible. If it throws an error — it is not.

---

## Requirements

- Windows 10 or Windows 11
- Dell laptop (see compatible models above)
- PowerShell 5.0 or newer (included in Windows 10/11)
- Administrator account
- Internet access on first run (to download DellBIOSProvider from PSGallery)
- **BIOS admin password must NOT be set** (see [Known limitations](#known-limitations))

---

## Installation

1. Download or clone this repository
2. Open PowerShell **as Administrator**
3. Run:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\install.ps1
```

The installer will:
- Install `DellBIOSProvider` from PSGallery (official Dell module)
- Apply the 75%/80% thresholds immediately
- Register a Task Scheduler task to re-apply at every startup
- Verify that settings were actually written to the BIOS

---

## Changing the thresholds

Edit and re-run `install.ps1`, or call the script directly:

```powershell
# Example: 80% start, 90% stop
.\Set-BatteryThreshold.ps1 -StartThreshold 80 -StopThreshold 90
```

**Important:** Stop must be at least **5% higher** than Start — BIOS requirement.
Valid examples: 75/80, 80/90, 70/85. Invalid: 78/80 (only 2% gap — will be rejected).

---

## Temporarily charge to 100% (before a trip)

```powershell
# Run as Administrator
Import-Module DellBIOSProvider
Set-Item DellSmbios:\BatterySettings\PrimaryBattChargeCfg -Value Standard
```

This sets the battery to charge to 100%. The Task Scheduler task will restore
the 80% limit at next startup. To keep 100% longer, disable the task:

```powershell
Disable-ScheduledTask -TaskName "DellBatteryThreshold"
# Re-enable later:
Enable-ScheduledTask  -TaskName "DellBatteryThreshold"
```

---

## How to revert everything

Run the uninstaller:
```powershell
.\uninstall.ps1
```

This will:
1. Remove the Task Scheduler task
2. Delete the script files from `C:\ProgramData\dell-battery-threshold`
3. Restore battery charging to Dell's **Adaptive** mode (charges to 100%)

**Manual revert (if uninstaller fails):**

Option A — BIOS Setup:
1. Restart and press **F2** at the Dell logo
2. Go to **Power Management → Primary Battery Charge Configuration**
3. Select **Adaptive** or **Standard** → Save with **F10**

Option B — PowerShell (as Administrator):
```powershell
Import-Module DellBIOSProvider
Set-Item DellSmbios:\BatterySettings\PrimaryBattChargeCfg -Value Adaptive
```

---

## Monitoring

```powershell
# Check current thresholds
Import-Module DellBIOSProvider
Get-Item DellSmbios:\BatterySettings\PrimaryBattChargeCfg
Get-Item DellSmbios:\BatterySettings\CustomChargeStart
Get-Item DellSmbios:\BatterySettings\CustomChargeStop

# Check battery health
powercfg /batteryreport /output "$env:USERPROFILE\battery-report.html"
# Then open battery-report.html in a browser
```

---

## Known limitations

| Limitation | Detail |
|---|---|
| **BIOS admin password** | If your BIOS has an admin password, DellBIOSProvider writes will be accepted without error but the values won't actually change. The script detects this via post-write verification and exits with a warning. **Remove the BIOS password before installing.** |
| **ARM64** | DellBIOSProvider does not support Dell ARM64 devices. The script checks and exits early. |
| **Inspiron/Vostro varies** | Not all budget models expose battery charge settings in the BIOS. Check compatibility before installing. |
| **Reboot after uninstall** | After restoring to Adaptive mode, a restart is recommended to ensure the BIOS applies the change fully. |
| **PSGallery access** | First run requires internet access to download DellBIOSProvider. Offline environments must install the module manually. |

---

## FAQ

**Q: My battery is at 92% and not going down to 80%.**
The thresholds don't discharge the battery — they only control charging. The
battery drains naturally through use. Next time it needs charging it will stop at 80%.

**Q: The installer says verification failed.**
Most likely cause: BIOS admin password. See Known Limitations above.

**Q: Does this work on Lenovo / ASUS / HP?**
No. Each brand uses its own interface. This script is Dell-only via DellBIOSProvider.
For Lenovo: use Lenovo Vantage (Conservation Mode).
For ASUS: use MyASUS (Battery Health Charging).
For HP business laptops: use HP Adaptive Battery Optimizer.

**Q: Is this safe?**
DellBIOSProvider is an official Dell module published by Dell on PSGallery.
It uses the same BIOS interface as Dell Power Manager. The BIOS validates
every value before applying — out-of-range values are rejected.
That said, you are modifying a BIOS setting. Read the disclaimer.

**Q: Will Windows Defender flag this?**
Possibly. A PowerShell script running as SYSTEM that touches BIOS settings
may trigger a SmartScreen warning. The script is open source — you can read
every line before running it. You may need to allow it in Windows Security.

**Q: Can I set thresholds other than 75/80?**
Yes. Pass parameters to the script (minimum 5% gap required):
```powershell
.\Set-BatteryThreshold.ps1 -StartThreshold 80 -StopThreshold 90
```

---

## Disclaimer

This project was built for personal use on a specific machine (Dell Precision 7730,
Windows 11) and shared in case it helps others in the same situation.

**Each person is responsible for their own installation and for any consequences
of running this software.** This script modifies a BIOS setting with root-level
access. Read the code before running it. Make sure you understand what it does.

The author and any contributors cannot be held responsible for any damage,
data loss, or hardware issues that may result from using this software.

**Everything this script does is fully reversible.** The [revert instructions](#how-to-revert-everything)
above cover both automatic and manual restoration to Dell factory defaults.

---

## Contributing

If you tested this on a specific Dell model, open an issue with:
- Model name and Windows version
- Whether it worked or failed (and the error if it failed)
- Output of `Get-Item DellSmbios:\BatterySettings\PrimaryBattChargeCfg`

The goal is to help as many Dell users as possible protect their batteries.
Every tested model report helps build a clearer compatibility picture.

---

## License

MIT
