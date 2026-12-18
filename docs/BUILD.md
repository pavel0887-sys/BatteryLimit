# Build from source

[Back to README](../README.md) · [Русская версия](ru/BUILD.md)

## Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1.
- [Inno Setup 6](https://jrsoftware.org/isinfo.php) (the repository was built with 6.7.3; a current Inno Setup 6 is fine).
- Optional: a local copy of Dell Command | PowerShell Provider if you are allowed to redistribute it.

No .NET SDK, Node.js, or other language runtime is required.

## Repository layout

```text
BatteryLimit/
├── src/
│   ├── BatteryLimit.ps1
│   ├── BatteryLimit.strings.psd1
│   └── BatteryLimit.ico
├── installer/
│   ├── BatteryLimit-Setup.iss
│   └── build.ps1
├── docs/
├── third_party/
├── .github/
└── ...
```

## Build

From the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

The script:

1. Parses `src\BatteryLimit.ps1` and all embedded backend scripts.
2. Loads `src\BatteryLimit.strings.psd1` and checks that the Russian and English tables have identical keys.
3. Checks that every localization reference in the script exists.
4. Locates Inno Setup 6.
5. Compiles `installer\BatteryLimit-Setup.iss`.
6. Prints the setup path and SHA-256.

The output is:

```text
dist\BatteryLimit-Setup-1.0.exe
```

The `dist` folder is ignored by Git.

## Optional Dell provider module

By default the build does not include Dell Command | PowerShell Provider. For Dell laptops, the module can be installed separately by the user.

If you have the right to redistribute the module, pass the folder containing `DellBIOSProvider.psd1`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1 -DellProviderPath "C:\path\to\DellBIOSProvider"
```

Alternatively, place the module at `third_party\DellBIOSProvider\` (ignored by Git). The setup script includes it only if it is present. The installer then copies it to:

```text
C:\Program Files\WindowsPowerShell\Modules\DellBIOSProvider
```

The module is proprietary Dell software. See [third_party/README.md](../third_party/README.md) and [THIRD-PARTY.md](../THIRD-PARTY.md).

## Run from source

The script can be started without building an installer. It elevates itself:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File src\BatteryLimit.ps1
```

The script needs its sibling files (`BatteryLimit.strings.psd1`, `BatteryLimit.ico`) in the same directory.

## Version updates

Update the version in all visible places:

- `$script:AppVersion` in `src\BatteryLimit.ps1`.
- `MyAppVersion` and the `VersionInfo*` values in `installer\BatteryLimit-Setup.iss`.
- `README.md`, `README.ru.md`, and docs where the version is mentioned.
- `CHANGELOG.md`.

The installer uses the same AppId for upgrades. Keep it stable.

## Localization

- Strings are in `src\BatteryLimit.strings.psd1` as `ru` and `en` hashtables.
- Keep both tables in the same key order and with identical key sets.
- Format strings use `{0}`, `{1}`, `{2}`.
- The worker runspaces receive the selected language table as `$Text`; main UI code uses `$script:T`.
- The app's own language preference is stored in `%APPDATA%\BatteryLimit\language.txt`.

PowerShell and Inno Setup files must be UTF-8 with BOM because they contain Cyrillic. The main script and the `.iss` are saved that way.

## CI

The workflow in `.github/workflows/build.yml` installs Inno Setup on a Windows runner, runs the same build script, and uploads the setup as a build artifact. It builds **without** the Dell provider module. To publish a build that includes the module, add it in a controlled local build or in a workflow step you control, and verify Dell's redistribution terms first.

## Manual testing checklist

- Start in Russian and English.
- Verify detection on at least one supported laptop.
- Test Apply, Remove limit, and Refresh.
- Test the language switch: the app must restart and keep the choice.
- Open About and Support in both languages.
- Confirm the installer creates shortcuts and removes older shortcuts.
- Verify the uninstaller removes the program files.

Hardware reports for ASUS, Huawei/HONOR, and Lenovo ThinkPad are especially useful because the project has not verified those backends on real models.
