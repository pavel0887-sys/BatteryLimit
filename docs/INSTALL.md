# Installation

[Back to README](../README.md) · [Русская версия](ru/INSTALL.md)

## Requirements

- Windows 10 or Windows 11, x64.
- Windows PowerShell 5.1 (built into Windows).
- Administrator rights for installation and for the app itself.
- For Dell laptops: **Dell Command | PowerShell Provider**. It is proprietary Dell software and is not part of this repository. If your release does not bundle it, install it separately.
- For Lenovo ThinkPad: Lenovo Power Management Driver and the `IBMPMDRV` service.

The application is a local desktop utility. It does not install a Windows service and does not start automatically.

## Download

Download the latest setup from the [Releases page](../../releases/latest). The asset name is normally:

```text
BatteryLimit-Setup-1.0.exe
```

The setup is not code-signed. When downloading it on another computer, Windows SmartScreen may ask for confirmation. Use a checksum from the release page if one is provided.

## Install

1. Run the setup.
2. On the language page, choose **Русский** or **English**. This language is used by the setup wizard, the shortcut names, and the uninstall entry.
3. The installer uses the fixed folder `C:\Program Files\BatteryLimit`.
4. Keep the **desktop shortcut** option enabled if you want a shortcut.
5. Finish the wizard.

The installer creates:

- `C:\Program Files\BatteryLimit\BatteryLimit.ps1`
- `C:\Program Files\BatteryLimit\BatteryLimit.strings.psd1`
- `C:\Program Files\BatteryLimit\BatteryLimit.ico`
- a Start menu group and a desktop shortcut;
- an entry in **Settings → Apps → Installed apps** (or Apps & features).

If the installer includes the Dell provider module, it copies it to:

```text
C:\Program Files\WindowsPowerShell\Modules\DellBIOSProvider
```

If the module is already installed, it is left untouched.

## First launch

Start **Battery Charge Limit** / **Ограничение зарядки батареи** from the desktop or Start menu and approve the UAC prompt. The app starts elevated because it reads and writes firmware or vendor settings.

The app detects the manufacturer and model, then shows its state:

- **Dell** — uses the official Dell provider.
- **ASUS, Huawei/HONOR, Lenovo ThinkPad** — uses an experimental vendor interface if the required WMI class or driver is present.
- **Unsupported** — shows the reason and leaves the machine unchanged.

The first detection can take around 30 seconds when the Dell module has to be imported.

## Language

The installer language and the app language are separate after the first installation.

- The app has a language button in the top-right corner. It is labelled **RU** in English mode and **EN** in Russian mode. Clicking it saves the choice and automatically restarts the app.
- The first-install setup language becomes the app's initial language if no in-app preference exists.
- An existing `%APPDATA%\BatteryLimit\language.txt` is preserved by later installs.

## Silent installation (administrators)

Inno Setup supports standard silent switches. For example:

```powershell
BatteryLimit-Setup-1.0.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LANG=english
```

Russian:

```powershell
BatteryLimit-Setup-1.0.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LANG=russian
```

The installer runs as administrator. For a per-machine install, launch it from an elevated session.

## Updates

- There is no built-in updater. Download a newer setup and run it.
- The installer uses the same application ID, so it replaces the previous version.
- Upgrade installs remove old Start menu and desktop shortcuts for the Russian and English product names before creating the new ones, avoiding duplicate shortcuts.
- The in-app language file is not removed by an update.

## Files and data

| Path | Purpose |
| --- | --- |
| `C:\Program Files\BatteryLimit\` | Program files |
| `C:\Program Files\WindowsPowerShell\Modules\DellBIOSProvider\` | Optional Dell provider module |
| `%APPDATA%\BatteryLimit\language.txt` | Saved app language (`ru` or `en`) |
| `C:\ProgramData\BatteryLimit\app.log` | Local log |

The log can be read with any text editor. It contains detection results, backend names, and actions. Do not publish a log without reviewing it.

## Uninstall

Use **Settings → Apps → Installed apps → Battery Charge Limit → Uninstall**, or run:

```text
C:\Program Files\BatteryLimit\unins000.exe
```

The uninstaller removes the shortcuts and program files. It leaves:

- the Dell provider module (installed with an `uninsneveruninstall` flag);
- `%APPDATA%\BatteryLimit\language.txt`;
- `C:\ProgramData\BatteryLimit\app.log`.

Remove those manually only if you no longer need them.

## Troubleshooting installation

- **SmartScreen warning:** the binary is unsigned. Check the download source.
- **The wizard is in the wrong language:** close it and run the setup again. Choose the language on the first page.
- **Program will not start:** make sure Windows PowerShell 5.1 is available. Run the script from an elevated PowerShell if you need the exact error:

  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Program Files\BatteryLimit\BatteryLimit.ps1"
  ```

- **Dell is reported as unsupported:** install Dell Command | PowerShell Provider and restart the app.

See also: [Troubleshooting](TROUBLESHOOTING.md), [Usage](USAGE.md), and [Supported devices](SUPPORTED-DEVICES.md).
