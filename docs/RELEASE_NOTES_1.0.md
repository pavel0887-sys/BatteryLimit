# Battery Charge Limit 1.0

## Highlights

- First public GitHub release.
- Russian and English interface with an in-app language switch.
- Bilingual installer with language selection.
- Dell backend through the official Dell Command | PowerShell Provider module.
- Experimental ASUS, Huawei/HONOR, and Lenovo ThinkPad backends.
- About window and a support window with a **Support on GitHub** button.

## Changes

- Added the support window with a GitHub support button.
- The public repository contains no payment details.
- The installer removes obsolete files from earlier private installations.
- Added documentation, issue templates, pull request template, and a GitHub Actions build workflow.

## Installation

Download `BatteryLimit-Setup-1.0.exe` from the release assets. Run it and choose Russian or English in the setup wizard. The app requires Windows 10/11 x64 and administrator rights.

The default public build does not include Dell Command | PowerShell Provider. If the release notes for the asset you downloaded do not say it is included, install the official Dell module separately before using the Dell backend.

The installer is unsigned, so SmartScreen may warn. Use the release checksum when available.

## Full changelog

See [CHANGELOG.md](../CHANGELOG.md).

**SHA-256 of this release asset:**

```text
EF0E4F296DDA94B5369BBF77D58A46D0175392B225FB68FACE4FBB4B994F4653
```
