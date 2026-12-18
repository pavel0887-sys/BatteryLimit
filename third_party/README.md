# Optional third-party Dell module

Dell laptops are controlled through the official **Dell Command | PowerShell Provider** module
(`DellBIOSProvider`). That module is proprietary Dell software and is **not** included in this
repository by default.

For Dell support, install the module from Dell's official distribution or the PowerShell Gallery:

- <https://www.powershellgallery.com/packages/DellBIOSProvider>
- <https://www.dell.com/support/manuals/en-us/command-powershell-provider/dcpp_tpl/>

The app looks for it at:

```text
C:\Program Files\WindowsPowerShell\Modules\DellBIOSProvider\DellBIOSProvider.psd1
```

## Including it in a build

Only do this if you have the right to redistribute the module. Extract the Dell package so that
`DellBIOSProvider.psd1` is directly inside a folder, then either:

1. Place that folder at `third_party\DellBIOSProvider\` and run `installer\build.ps1`; or
2. Pass the folder explicitly:

```powershell
pwsh -File installer\build.ps1 -DellProviderPath "C:\path\to\DellBIOSProvider"
```

The setup script includes the module only when its folder is present. Without it, the installer
is still built and works for ASUS, Huawei, and Lenovo modes, but Dell laptops will report that
the Dell provider module is unavailable until it is installed separately.

The module folder contains Dell's own license and third-party notices. Do not remove those files.
