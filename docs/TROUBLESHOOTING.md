# Troubleshooting

[Back to README](../README.md) · [Русская версия](ru/TROUBLESHOOTING.md)

## First, check the log

The local log records detection results and operations:

```text
C:\ProgramData\BatteryLimit\app.log
```

A typical startup line contains the version, administrator status, and language:

```text
Start: version=1.0 admin=True language=en
```

Detection results show the backend and mode:

```text
Init ok: supported=True backend=Dell vendor=Dell model=Latitude 5410 mode=Custom (50% → 80%)
```

Review the log for personal data before attaching it to an issue.

## The app says "control unavailable"

This is the safe fallback. Possible reasons:

- The manufacturer is not one of the supported vendors.
- The vendor is supported, but the required module, WMI class, driver, or configuration is missing.
- The model exposes a different interface that the project does not support yet.

The app does not change settings in this state. Check the status line for the specific reason.

- **Dell:** install Dell Command | PowerShell Provider and restart the app.
- **ASUS:** the `AsusAtkWmi_WMNB` WMI interface must be present.
- **Huawei/HONOR:** the `OemWMIMethod` WMI class must be present.
- **Lenovo ThinkPad:** Lenovo PM Driver and its `IBMPMDRV` service must be installed.

## UAC or administrator prompts

The app requires administrator rights because BIOS/WMI and Lenovo driver operations need them. The script elevates itself. If UAC is declined, the window does not appear. Launch it again and approve the prompt.

The language switch launches a new process. Because the old process is elevated, the new one inherits the elevated token without an extra prompt. Do not switch language while Apply or Remove limit is running; the app blocks that and shows a message.

## SmartScreen or antivirus warnings

The setup is not code-signed, so SmartScreen may warn on a freshly downloaded copy. Check the release source and any published checksum.

The app compiles a small C# helper at runtime for the Lenovo driver and uses WMI/BIOS interfaces. Some security products may flag this as unexpected runtime compilation. Review the source and use the app only from a source you trust.

## Language problems

- The app language is stored in `%APPDATA%\BatteryLimit\language.txt`.
- The installer language controls the setup wizard and shortcut names, not the already stored in-app choice.
- If the language button does not appear to change anything, wait for the automatic restart to finish. The new window may take several seconds to detect the laptop.
- If the language file is corrupt, delete it; the app will fall back to the Windows UI language (Russian or English; other UI languages default to English).

## Dell-specific issues

### Dell module is not installed or not found

The app looks for:

```text
C:\Program Files\WindowsPowerShell\Modules\DellBIOSProvider\DellBIOSProvider.psd1
```

Install Dell Command | PowerShell Provider from Dell's official distribution. If your build of the installer includes it, reinstall the app. Restart the app after installing the module.

### BIOS attributes are missing

Some Dell models may not expose custom charge attributes through the provider. The app reports that BIOS does not provide `CustomChargeStart` / `CustomChargeStop` and does not write anything.

### The limit does not seem to change

- Check that the app's mode line is `Custom (start% → stop%)`.
- On some systems, charging can continue briefly after the threshold is written.
- The BIOS or firmware may manage the battery differently. Use the vendor's own diagnostics to confirm the current threshold.
- A laptop on battery cannot charge; connect the charger to test charging behavior.

## ASUS-specific issues

- The value is write-only. The app cannot read it back, so the mode line says the limit is not readable.
- A model may reset the limit after AC power is removed. This is a vendor behavior; the app warns about it.
- If the WMI interface is missing, the app shows the unsupported state.

## Huawei/HONOR-specific issues

- The OEM WMI interface may be missing on some models or firmware.
- If the app rejects a command, read the error message and the log. Do not try repeated writes on unsupported models.

## Lenovo ThinkPad-specific issues

- The Lenovo Power Management Driver and `IBMPMDRV` service must be present.
- If the driver or PWRMGRV configuration is missing, the app reports an unsupported state.
- The backend is experimental. Some models have different power management stacks and will not work.

## Refresh does not update the limit

On ASUS the interface is write-only, so **Refresh** cannot read the limit and only refreshes battery information. This is expected.

On a read-capable backend, use Refresh after changing the vendor's own software or BIOS settings.

## Supported devices and reporting

See [Supported devices](SUPPORTED-DEVICES.md). When opening an issue, include the laptop model, Windows version, app version, backend shown in the app, and relevant log lines.
