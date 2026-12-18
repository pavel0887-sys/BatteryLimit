# Supported devices

[Back to README](../README.md) · [Русская версия](ru/SUPPORTED-DEVICES.md)

Battery Charge Limit does not use a single universal battery API; Windows does not provide one. Instead, it detects the laptop vendor and uses the vendor-specific interface that is available for that family.

## Detection

The app reads `Win32_ComputerSystem.Manufacturer` and `Win32_ComputerSystem.Model`. Manufacturer strings are matched for:

- Dell
- ASUS / ASUSTeK
- HUAWEI / HONOR
- LENOVO

Other manufacturers are shown as unsupported. The app never writes settings when the backend is not detected.

## Backend matrix

| Vendor | Backend | Requirements | Read-back | Status |
| --- | --- | --- | --- | --- |
| Dell | Dell Command \| PowerShell Provider (`DellSMBIOS:\PowerManagement`) | Official Dell provider module and BIOS attributes `PrimaryBattChargeCfg`, `CustomChargeStart`, `CustomChargeStop` | Yes | Tested on Dell Latitude 5410 |
| ASUS | `root\WMI:AsusAtkWmi_WMNB`, method `DEVS`, `Device_ID=0x00120057` | The ASUS ACPI-WMI interface must exist | No (write-only) | Experimental, not tested by the project on real hardware |
| Huawei / HONOR | `root\WMI:OemWMIMethod`, method `OemWMIfun` | The OEM WMI class must exist | Yes, via query command `03 16` | Experimental, not tested by the project on real hardware |
| Lenovo ThinkPad | Lenovo PM Driver (`\\.\IBMPmDrv`) and `PWRMGRV` settings | `IBMPMDRV` service and `ChargeStartPercentage` in the PWRMGRV registry key | Yes (registry and driver) | Experimental, not tested by the project on real hardware |

## Dell

- **Tested:** Dell Latitude 5410, BIOS mode `Custom`, 50% start / 80% stop.
- Dell Command | PowerShell Provider is a proprietary Dell component. It is required for the Dell backend but is not part of this repository.
- Some Dell models may not expose the `CustomChargeStart` / `CustomChargeStop` attributes even if the provider module is installed. In that case the app reports an unsupported state.

## ASUS

- The app uses the ASUS ACPI-WMI class `AsusAtkWmi_WMNB` and its `DEVS` method with device ID `0x00120057`.
- The ASUS interface is write-only. The app cannot read back the current limit and marks the state accordingly.
- The limit might reset when AC power is disconnected, depending on the model and firmware.
- The required WMI class may be missing on some models or when the ASUS software/driver package is not installed.

## Huawei / HONOR

- The app uses the `OemWMIMethod` / `OemWMIfun` interface.
- Some models use different firmware and may not expose the interface at all.
- The app reads the current mode using the query command and verifies changes where the device reports them.

## Lenovo ThinkPad

- The app requires Lenovo Power Management Driver (`IBMPMDRV`) and the PWRMGRV configuration.
- It writes both the PWRMGRV settings and the Lenovo PM driver interface, because the vendor software uses both.
- The Lenovo backend is intentionally marked experimental. Some ThinkPad models may use a different power management stack.

## Not supported

The following and other manufacturers are currently unsupported because no safe, testable public interface is known for them in this project:

- HP
- Acer
- MSI
- Samsung
- Microsoft Surface
- LG
- and other vendors

On these laptops the app shows the reason and does not modify any settings. Use the manufacturer's own utility or BIOS settings instead.

## Test reports

If you test a vendor backend on real hardware, please open an issue with:

- the laptop manufacturer and exact model;
- the Windows version;
- the mode shown in the app;
- whether **Apply**, **Remove limit**, and **Refresh** worked;
- the relevant lines from `C:\ProgramData\BatteryLimit\app.log` (reviewed for personal data).

Use the bug report or feature request issue templates. Reports with "works" or "does not work" and a log excerpt are valuable even without a screenshot.
