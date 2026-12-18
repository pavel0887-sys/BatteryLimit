# Usage

[Back to README](../README.md) · [Русская версия](ru/USAGE.md)

## Main window

The window is divided into four areas:

1. **Header** — title, detected laptop, language button, About, and Support.
2. **Status card** — battery percentage, current charge mode, and power source.
3. **Charge thresholds** — start and stop thresholds, depending on the backend.
4. **Action row** — Apply, Remove limit, and Refresh, with a status line and log-based diagnostics beneath.

A typical Dell window shows:

- **Status: Custom (50% → 80%)** — the firmware is in custom mode.
- **Power: AC connected, charging** — the current power state.
- **Start charging when battery drops to:** 50%
- **Stop charging at:** 80%
- **Apply**, **Remove limit**, **Refresh**
- A small note explaining the 5% minimum gap.

## Changing thresholds

1. Set the start threshold — charging resumes when the battery drops to this value.
2. Set the stop threshold — charging stops at this value.
3. Click **Apply**.

The stop threshold is always at least 5% above the start threshold. The app clamps values to the ranges supported by the active backend.

| Backend | Start range | Stop range | Minimum gap |
| --- | --- | --- | --- |
| Dell | 50–95% | 55–100% | 5% |
| ASUS | Not available (stop only) | 40–99% | — |
| Huawei/HONOR | 50–95% | 55–100% | 5% |
| Lenovo ThinkPad | 40–94% | 45–99% | 5% |

**Apply** writes the threshold and, where the vendor allows read-back, verifies it.

**Remove limit** restores normal charging behavior. On Dell this selects the Standard mode; on ASUS it sends a 100% write; on Huawei it sends the reset command; on Lenovo it disables the threshold mode.

**Refresh** reads the current state again. On ASUS the limit is write-only, so the button refreshes battery information instead of reading the limit.

## Mode labels

The second line of the status card explains the backend state:

| Example | Meaning |
| --- | --- |
| `Custom (50% → 80%)` | Dell custom charge thresholds. |
| `Standard (charges to 100%)` | Dell normal charging. |
| `Primarily AC (lower threshold)` | Dell primarily-AC mode. |
| `Adaptive`, `Express charge` | Dell vendor charge profiles. |
| `Threshold 50–80%` | Huawei or Lenovo threshold active. |
| `No limit (charges to 100%)` | Huawei or Lenovo normal charging. |
| `Not readable from device` | ASUS: the interface is write-only. |
| `Set to 80% (not read back)` | ASUS: the command was sent; the value cannot be verified. |
| `Control unavailable` | This laptop has no supported backend. |

The app reports the backend's state; the labels describe what the vendor interface returns, not an independent measurement of battery current.

## Language

The button in the top-right corner shows the **target** language:

- In Russian mode it is labelled **EN**.
- In English mode it is labelled **RU**.

Clicking it saves the choice to `%APPDATA%\BatteryLimit\language.txt` and restarts the app in the new language. The restart is automatic; there is no need to close the window manually.

## About and Support

- **About** shows the version, the list of supported vendors, and the experimental status of ASUS, Huawei, and Lenovo.
- **Support** opens a support window. It contains no payment details; the **Support on GitHub** button opens <https://github.com/pavel0887-sys> in the default browser. The window itself does not contact a server.

## Unsupported laptops

For an unsupported laptop, the threshold fields and Apply/Remove limit buttons are disabled. The window shows the reason from detection. The Refresh button is replaced by a **Check** button that reruns detection; it is useful after installing a missing driver or the Dell provider module.

No settings are changed when detection fails.

## Background operations

- Detection, Apply, Remove limit, and Refresh run in a background PowerShell runspace.
- A progress bar appears while an operation is running.
- Closing the window while Apply or Remove limit is running is blocked; other operations can be closed and are stopped on exit.
- Messages use localized text from the active language.

## Vendor notes

### Dell

The app needs Dell Command | PowerShell Provider and a model whose BIOS exposes `PrimaryBattChargeCfg`, `CustomChargeStart`, and `CustomChargeStop`. If those attributes are absent, the app reports an unsupported state with the reason in the status line.

### ASUS

Only the upper threshold is supported. The value is write-only and the app cannot verify it. ASUS may reset the limit when AC power is disconnected. The interface warns about this.

### Huawei/HONOR

The app uses the `OemWMIMethod` / `OemWMIfun` interface. The interface may be unavailable on some models or firmware versions. If it is missing, the app reports an unsupported state.

### Lenovo ThinkPad

The app needs the Lenovo PM Driver (`IBMPMDRV` service) and the PWRMGRV configuration. If the driver or configuration is missing, the app reports an unsupported state. The service and device operations are experimental.

## Log

The log is always local:

```text
C:\ProgramData\BatteryLimit\app.log
```

It records startup, detection results, backend names, and Apply/Reset/Refresh results. Remove lines containing anything you consider private before publishing it.

See [Troubleshooting](TROUBLESHOOTING.md) if an operation fails.
