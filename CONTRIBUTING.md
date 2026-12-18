# Contributing

Thanks for considering a contribution. Bug reports, hardware test reports, translations, and
small focused fixes are welcome.

## Before you open an issue

- Search existing issues first.
- Include the app version, Windows version, laptop vendor and model, and the backend shown in the
  window or the log.
- For Dell issues, say whether Dell Command | PowerShell Provider is installed.
- Attach relevant screenshots and the application log (remove anything you do not want to publish).

The log is at:

```text
C:\ProgramData\BatteryLimit\app.log
```

## Pull requests

- Keep changes focused and explain what hardware or language was tested.
- The UI is bilingual. When adding a user-visible string, add it to both `ru` and `en` tables in
  `src\BatteryLimit.strings.psd1` and use the same key in both.
- PowerShell source files are Windows PowerShell 5.1 compatible and are saved as UTF-8 with BOM.
  Inno Setup scripts also need UTF-8 with BOM for their Cyrillic strings.
- Do not add a vendor backend unless it fails safely on unsupported hardware and does not change
  settings when detection fails.
- Run the build validation before submitting:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

If the Dell provider is present locally and you are allowed to use it for testing, pass its folder
with `-DellProviderPath`. Do not commit the proprietary module.

## Testing hardware

The project currently has hardware confirmation only for a Dell Latitude 5410. Reports for ASUS,
Huawei/HONOR, and Lenovo ThinkPad models are especially useful. Please state clearly whether the
back-end read and write paths worked, or whether the app showed an unsupported state.

By contributing, you agree that your contribution may be distributed under the project's MIT
License. Third-party components remain under their own terms.
