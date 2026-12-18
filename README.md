<p align="right"><a href="README.ru.md">Русский</a> | <b>English</b></p>

<p align="center">
  <img src="docs/screenshots/icon.png" width="72" alt="Battery Limit icon">
</p>

<h1 align="center">Battery Charge Limit</h1>

<p align="center">
  A small Windows utility for controlling the battery charge threshold on supported laptops.<br>
  Dell, ASUS, Huawei/HONOR and Lenovo ThinkPad · Russian and English interface
</p>

<p align="center">
  <img alt="Platform: Windows 10/11" src="https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-0078D6">
  <img alt="PowerShell 5.1" src="https://img.shields.io/badge/PowerShell-5.1-5391FE">
  <img alt="Version 1.0" src="https://img.shields.io/badge/version-1.0-2E7D32">
  <img alt="Languages: RU / EN" src="https://img.shields.io/badge/languages-RU%20%7C%20EN-blueviolet">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-yellow.svg"></a>
</p>

---

**Documentation:** [Installation](docs/INSTALL.md) · [Usage](docs/USAGE.md) · [Supported devices](docs/SUPPORTED-DEVICES.md) · [Troubleshooting](docs/TROUBLESHOOTING.md) · [Build](docs/BUILD.md) · [All docs](docs/README.md)

**Battery Charge Limit** sets a charge stop threshold (for example 80 %) and a lower resume threshold (for example 50 %), so the battery does not sit at 100 % while plugged in. It detects the laptop vendor automatically and uses the official Dell interface where available, with experimental backends for ASUS, Huawei/HONOR and Lenovo ThinkPad.

The app is one bilingual build: the language can be changed at any time from the main window. The installer is bilingual as well.

## Features

- Automatic laptop vendor and model detection.
- Two-threshold mode (start / stop) where the vendor supports it.
- One-threshold mode for ASUS, where only the upper limit is available.
- Apply, remove and refresh actions with background worker execution.
- Safe unsupported fallback: unsupported models are reported and no settings are changed.
- Russian / English interface switch, saved per user. The app restarts when the language changes.
- Bilingual installer (RU/EN) with language selection and shortcut cleanup for older versions.
- About window and a support window with a **Support on GitHub** button.
- Local application log for troubleshooting.

## Supported hardware

| Vendor | Interface | Status |
| --- | --- | --- |
| **Dell** | Dell Command \| PowerShell Provider, `DellSMBIOS:\PowerManagement` | Tested on a Dell Latitude 5410. The official Dell module is required. |
| **ASUS** | ACPI-WMI `AsusAtkWmi_WMNB`, method `DEVS` | Experimental. One threshold (stop only); the value is write-only and may reset when AC power is disconnected. |
| **Huawei / HONOR** | ACPI-WMI `OemWMIMethod`, method `OemWMIfun` | Experimental. Requires the OEM WMI interface. |
| **Lenovo ThinkPad** | Lenovo PM Driver (`IBMPMDRV`) and `PWRMGRV` settings | Experimental. Requires the Lenovo Power Management Driver. |

Other manufacturers (HP, Acer, MSI, Samsung, Microsoft, and others) are **not** supported. Windows has no single public API for battery charge limits, and the project will not change settings on a model it cannot control safely.

Only the Dell Latitude 5410 has been confirmed on real hardware. ASUS, Huawei, and Lenovo backends are implemented from public interfaces and need testing on real models. Please report your model if you try one.

More details: [Supported devices](docs/SUPPORTED-DEVICES.md).

## Requirements

- Windows 10 or 11, x64.
- Windows PowerShell 5.1 (included with Windows).
- Administrator rights. The app elevates itself.
- For Dell laptops: **Dell Command | PowerShell Provider**. It is proprietary Dell software, is not part of this repository, and is not covered by this project's license. Install it separately if it is not included in your release.
- For Lenovo ThinkPad: Lenovo Power Management Driver and the `IBMPMDRV` service.

## Download and install

1. Open [Releases](../../releases/latest) and download the latest **BatteryLimit-Setup-*.exe**.
2. Run the setup. It asks for the installer language (Русский / English).
3. Follow the wizard. The installer copies the program to `C:\Program Files\BatteryLimit`, creates shortcuts, and registers an uninstaller.
4. Start **Battery Charge Limit** from the desktop or Start menu and approve the UAC prompt.
5. The app detects the laptop, then lets you choose the charge thresholds.

The installer is not code-signed, so Windows SmartScreen may show a warning when the file is downloaded on another PC. The app also compiles a small C# helper at runtime for the Lenovo driver; some security products may flag that behavior.

On first installation, the installer language also becomes the app's initial language if no in-app language choice exists. After that, the app language is controlled by the button in the app and is preserved across updates.

Requirements and detailed steps: [Installation](docs/INSTALL.md).

## Quick start

1. Connect the charger and open the app.
2. Wait for detection to finish (up to about 30 seconds on a Dell with the provider module).
3. Enter the start and stop thresholds. The stop threshold must be at least 5 % above the start threshold.
4. Click **Apply**.
5. Use **Remove limit** to restore normal charging, or **Refresh** to read the current state again.

The language button in the top-right corner is labelled **RU** in English mode and **EN** in Russian mode. Clicking it saves the new language and restarts the app.

More details: [Usage](docs/USAGE.md).

## Screenshots

<p align="center">
  <img src="docs/screenshots/main-en.png" width="420" alt="Battery Charge Limit in English">
  <img src="docs/screenshots/main-ru.png" width="420" alt="Battery Charge Limit in Russian">
</p>

<p align="center">
  <a href="docs/screenshots/about-en.png">About window</a> ·
  <a href="docs/screenshots/support-en.png">Support window</a>
</p>

## Language

- In-app: click the language button in the main window. The current choice is stored in `%APPDATA%\BatteryLimit\language.txt`.
- Installer: the setup wizard asks for Russian or English and uses that language for its pages and shortcut names.
- Strings are in [src/BatteryLimit.strings.psd1](src/BatteryLimit.strings.psd1). Contributions must keep the Russian and English key sets identical.

## How it works

- **Dell:** through the official Dell Command | PowerShell Provider module. The app reads and writes the `PrimaryBattChargeCfg`, `CustomChargeStart`, and `CustomChargeStop` attributes through `DellSMBIOS:\PowerManagement`.
- **ASUS:** through the `AsusAtkWmi_WMNB` ACPI-WMI class and its `DEVS` method. The interface is write-only, so the app reports that the limit cannot be read back.
- **Huawei/HONOR:** through the `OemWMIMethod` ACPI-WMI class and `OemWMIfun`.
- **Lenovo ThinkPad:** through the Lenovo PM Driver device and its `IBMPMDRV` service, plus the PWRMGRV registry settings.

The app runs as administrator because those operations require it. Worker operations run in a background PowerShell runspace so the window stays responsive.

## Safety and limitations

- Changing firmware or vendor battery-control settings can affect battery behavior. Use the tool at your own risk.
- Dell support depends on the official Dell module and on BIOS attributes exposed by the model.
- ASUS, Huawei, and Lenovo support is experimental and has not been verified by the project on real hardware.
- ASUS may reset its limit after AC power is disconnected. The app warns about this in the interface.
- Unsupported laptops are detected and reported, but no settings are changed.
- The app does not provide updates or a cloud service.
- There is no guarantee that every model from a supported vendor exposes the required interface.

## Privacy

The app does not collect telemetry, has no network service, and does not send settings anywhere. It writes:

- `%APPDATA%\BatteryLimit\language.txt` — the selected interface language;
- `C:\ProgramData\BatteryLimit\app.log` — local diagnostics and actions.

The support window does not process payments or send data. Its **Support on GitHub** button opens the default browser to <https://github.com/pavel0887-sys>.

See [Privacy](docs/PRIVACY.md).

## Build from source

You do not need Git to use the app; download the setup from Releases. To build, clone the repository or download and extract its source ZIP.

Requirements: Windows, PowerShell 5.1, and Inno Setup 6. The Dell provider module is optional for building; if omitted, the resulting installer simply does not copy it.

```powershell
git clone https://github.com/pavel0887-sys/BatteryLimit.git
cd BatteryLimit
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

The setup is written to `dist\BatteryLimit-Setup-1.0.exe`. The build script validates PowerShell syntax, embedded backend scripts, and localization key parity before compiling.

If you have permission to redistribute Dell Command | PowerShell Provider:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1 -DellProviderPath "C:\path\to\DellBIOSProvider"
```

See [Build](docs/BUILD.md) and [third_party/README.md](third_party/README.md).

## Troubleshooting

See [Troubleshooting](docs/TROUBLESHOOTING.md). The local log is at:

```text
C:\ProgramData\BatteryLimit\app.log
```

Common starting points:

- **Dell:** make sure the official Dell provider module is installed.
- **ASUS/Huawei:** the required ACPI-WMI interface may not be present on the model.
- **Lenovo ThinkPad:** Lenovo PM Driver must be installed and the `IBMPMDRV` service must be available.
- **Unsupported manufacturer:** the app shows the unsupported state and does not change anything.

## Contributing

Bug reports, hardware test reports, and focused pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and the [issue tracker](../../issues).

## Support

If you find the project useful, you can support its development on GitHub: <https://github.com/pavel0887-sys>.

The app's **Support** window contains no payment details. It shows a short note and a **Support on GitHub** button that opens the author's GitHub profile.
## License

The project's source code and documentation are licensed under the [MIT License](LICENSE).

**Dell Command | PowerShell Provider** is proprietary Dell software and is not covered by the MIT License. Other third-party names and protocol references are listed in [THIRD-PARTY.md](THIRD-PARTY.md).

## Credits

- Dell Command | PowerShell Provider — official Dell module.
- [G-Helper](https://github.com/seerge/g-helper), [ChargeGuard](https://github.com/tutualican/chargeguard), and [LBM](https://github.com/wesmar/lbm) — public protocol references for the experimental ASUS, Huawei, and Lenovo backends.
- [Inno Setup](https://jrsoftware.org/isinfo.php) — installer compiler.

## Disclaimer

This project is not affiliated with, endorsed by, or sponsored by Dell, ASUS, Huawei, Lenovo, Microsoft, or any other manufacturer mentioned. Vendor names and product names are trademarks of their respective owners. The software is provided "as is", without warranty of any kind.
