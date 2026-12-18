# Third-party components and references

This project's own source code is licensed under the MIT License (see [LICENSE](LICENSE)).
The following third-party components, names, and protocol references are not covered by that license.

## Dell Command | PowerShell Provider

- **Component:** Dell Command | PowerShell Provider (`DellBIOSProvider`)
- **Owner:** Dell Inc.
- **Copyright notice from the module metadata:** `Copyright 2015 - 2026 Dell Inc. All rights reserved.`
- **Use in this project:** Dell laptops are controlled through the official PowerShell provider module.
- **Distribution:** The module is **not part of this repository**. It is proprietary Dell software and is governed by Dell's own terms. Obtain it from Dell's official distribution or the PowerShell Gallery:
  - <https://www.powershellgallery.com/packages/DellBIOSProvider>
  - Dell Command | PowerShell Provider documentation: <https://www.dell.com/support/manuals/en-us/command-powershell-provider/dcpp_tpl/>

The installer can optionally bundle a locally supplied copy when the builder has the right to redistribute it. See [third_party/README.md](third_party/README.md). If a copy is bundled, Dell's own license and third-party notices (including the module's third-party licenses PDF) apply to that component.

## Protocol references

The ASUS, Huawei, and Lenovo backends are experimental implementations based on publicly visible vendor interfaces and open protocol documentation. No code from these projects is vendored into this repository.

- **G-Helper** — ASUS WMI battery limit commands and ACPI-WMI usage: <https://github.com/seerge/g-helper>
- **ChargeGuard** — Huawei `OemWMIfun` threshold protocol: <https://github.com/tutualican/chargeguard>
- **LBM** — Lenovo `IBMPmDrv` / `PWRMGRV` protocol: <https://github.com/wesmar/lbm>

These projects and their authors are not affiliated with Battery Charge Limit. Their licenses and terms apply to their own code and documentation.

## Build tooling

- **Inno Setup 6** is used to produce the Windows installer: <https://jrsoftware.org/isinfo.php>
- **Windows PowerShell 5.1** and the .NET Framework are supplied by Windows.

## Trademarks

Dell, Latitude, Dell Command, ASUS, Huawei, HONOR, Lenovo, ThinkPad, and Windows are trademarks or registered trademarks of their respective owners. This project is not affiliated with, endorsed by, or sponsored by any of them.
