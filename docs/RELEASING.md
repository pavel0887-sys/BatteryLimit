# Releasing on GitHub

[Back to README](../README.md) · [Русская инструкция](ru/PUBLISHING.md)

This guide assumes the repository is at `pavel0887-sys/BatteryLimit` and the release version is `1.0`.

## 1. Prepare the version

Update all occurrences of the version:

- `src/BatteryLimit.ps1`: `$script:AppVersion`.
- `installer/BatteryLimit-Setup.iss`: `MyAppVersion` and `VersionInfoVersion` / `VersionInfoProductVersion`.
- `README.md`, `README.ru.md`, and docs.
- `CHANGELOG.md`.

Decide whether the release will include **Dell Command | PowerShell Provider**:

- The default repository build does **not** include it.
- The module is proprietary Dell software. Only bundle it if you have the right to redistribute it.
- If you bundle it, state that clearly in the release notes and keep Dell's license files with the module.

## 2. Test and build

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

If the Dell module is intentionally included:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1 -DellProviderPath "C:\path\to\DellBIOSProvider"
```

The output is `dist\BatteryLimit-Setup-1.0.exe`. Calculate a checksum:

```powershell
Get-FileHash dist\BatteryLimit-Setup-1.0.exe -Algorithm SHA256
```

Test on real hardware where possible, including both languages and both Apply/Remove limit.

## 3. Repository metadata

Suggested GitHub repository description:

```text
Battery charge limit utility for Windows laptops: Dell, ASUS, Huawei/HONOR, and Lenovo ThinkPad. Bilingual RU/EN interface.
```

Suggested topics:

```text
battery, battery-health, charge-limit, dell, asus, huawei, lenovo, windows, powershell, inno-setup
```

## 4. Publish the repository

Initial upload:

```powershell
git init
git add .
git commit -m "Battery Charge Limit 1.0"
git branch -M main
git remote add origin https://github.com/pavel0887-sys/BatteryLimit.git
git push -u origin main
```

GitHub's web upload can also be used, but Git preserves the repository history better.

## Publishing without Git (web upload)

If Git is not installed, GitHub's web interface can be used:

1. Create a new **empty** repository on GitHub (do not add a README, license, or `.gitignore`).
2. On the repository's quick-setup page, choose **uploading an existing file**.
3. Drag the contents of this repository into the upload area. Do not upload the `dist` folder.
4. Commit the files.
5. If the web uploader skips hidden files, add `.gitignore`, `.gitattributes`, and the `.github` folder afterwards with **Add file**. The application itself works without `.github`; those files only provide issue templates and the build workflow.
6. Create the release as described below.

Git can be installed later from <https://git-scm.com/download/win> if you want command-line history and easier updates. You do not need Git to download or use the app.

## 5. Tag and create a release

```powershell
git tag -a v1.0 -m "Battery Charge Limit 1.0"
git push origin v1.0
```

Then, on GitHub:

1. Open **Releases** → **Draft a new release**.
2. Choose tag `v1.0`.
3. Title: `Battery Charge Limit 1.0`.
4. Paste the release notes (see [RELEASE_NOTES_1.0.md](RELEASE_NOTES_1.0.md)).
5. Attach `BatteryLimit-Setup-1.0.exe`.
6. Optionally add the SHA-256 checksum.
7. Publish the release.

GitHub CLI alternative:

```powershell
gh release create v1.0 dist\BatteryLimit-Setup-1.0.exe `
  --title "Battery Charge Limit 1.0" `
  --notes-file docs\RELEASE_NOTES_1.0.md
```

## 6. Release checklist

- [ ] Version updated consistently.
- [ ] `CHANGELOG.md` updated.
- [ ] `README.md` and `README.ru.md` show the current version.
- [ ] Russian and English UI checked.
- [ ] Apply/Remove limit/Refresh checked on real hardware.
- [ ] Language switch and persistence checked.
- [ ] About and the Support window (including the GitHub button) checked in both languages.
- [ ] Installer language selection and shortcut cleanup checked.
- [ ] Dell module decision documented in release notes.
- [ ] Setup checksum computed.
- [ ] `dist\` is ignored and not committed.
- [ ] License and third-party notices present.

## 7. After the release

- Close issues fixed in the release.
- Ask for hardware test reports for experimental backends.
- Do not claim that untested vendors are verified.
- Keep the Dell module licensing statement accurate.
