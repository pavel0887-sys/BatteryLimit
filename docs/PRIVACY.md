# Privacy

[Back to README](../README.md) · [Русская версия](ru/PRIVACY.md)

Battery Charge Limit is a local Windows utility. It does not provide a cloud service and does not collect telemetry.

## Data stored locally

| Data | Location | Purpose |
| --- | --- | --- |
| Interface language | `%APPDATA%\BatteryLimit\language.txt` | Remembers `ru` or `en` |
| Diagnostic log | `C:\ProgramData\BatteryLimit\app.log` | Records startup, detection, and operation results |
| Program files | `C:\Program Files\BatteryLimit\` | Application scripts and assets |
| Optional Dell module | `C:\Program Files\WindowsPowerShell\Modules\DellBIOSProvider\` | Official Dell provider |

The log is rotated to `app.log.old` if it exceeds roughly 1 MB. It may contain the laptop model, backend name, mode, and error text.

## Network

The app does not make network requests. The support window does not process payments or send data. Its **Support on GitHub** button opens the default browser to <https://github.com/pavel0887-sys>.

## Administrator access

The app runs with administrator rights because it reads and writes BIOS/vendor settings and, for Lenovo, driver/registry settings. This is required for the utility to work. Windows UAC must confirm the elevation.

## Third-party components

Dell Command | PowerShell Provider is Dell software and is governed by Dell's own terms. If it is present, its files and diagnostics are handled according to Dell's documentation. The module is not part of this repository and is not covered by the project's MIT License.

## Removing data

Uninstall removes the program and shortcuts. It intentionally leaves the language settings and log. To remove them manually:

```text
C:\Users\<you>\AppData\Roaming\BatteryLimit\language.txt
C:\ProgramData\BatteryLimit\app.log
```

The optional Dell module is left installed because it may be used by other Dell tools.

## Support

Support is handled on GitHub. The app does not process payments and stores no payment details.
