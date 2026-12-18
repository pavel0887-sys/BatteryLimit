# Changelog

All notable changes to Battery Charge Limit are documented here.

The public GitHub edition starts at version 1.0. Earlier 2.x builds were private and were never published.

## [1.0] - 2026-12-18

### Added

- Initial public release.
- Russian and English interface with an in-app language switch. The choice is stored per user and the app restarts automatically.
- Bilingual installer with Russian and English setup languages, shortcut names, and uninstall information.
- Automatic laptop vendor and model detection.
- Vendor backends:
  - Dell through the official Dell Command | PowerShell Provider module.
  - ASUS through ACPI-WMI, experimental.
  - Huawei/HONOR through ACPI-WMI, experimental.
  - Lenovo ThinkPad through Lenovo PM Driver and PWRMGRV, experimental.
- One-threshold and two-threshold modes with an adaptive interface.
- Apply, remove, and refresh actions executed in a background worker.
- Safe unsupported fallback where no vendor settings are changed.
- About window and a support window with a **Support on GitHub** button.
- Local application log for troubleshooting.
- GitHub documentation, issue templates, pull request template, and automated build workflow.
- Installer cleanup for shortcuts and obsolete files from previous installations.

### Changed

- The public edition contains no payment details.
