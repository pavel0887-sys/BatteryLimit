#Requires -Version 5.1
<#
.SYNOPSIS
Builds the Battery Charge Limit installer.

.DESCRIPTION
Validates the PowerShell sources and localization data, then compiles
installer\BatteryLimit-Setup.iss with Inno Setup 6.

.PARAMETER DellProviderPath
Optional path to an extracted Dell Command | PowerShell Provider module.
Pass this only if you have the right to redistribute that Dell component.
If omitted, the installer is built without it.

.PARAMETER IsccPath
Optional explicit path to ISCC.exe.
#>
[CmdletBinding()]
param(
    [string]$DellProviderPath = '',
    [string]$IsccPath = ''
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceRoot = Join-Path $repoRoot 'src'
$scriptPath = Join-Path $sourceRoot 'BatteryLimit.ps1'
$stringsPath = Join-Path $sourceRoot 'BatteryLimit.strings.psd1'
$issPath = Join-Path $PSScriptRoot 'BatteryLimit-Setup.iss'
$outputRoot = Join-Path $repoRoot 'dist'

if (-not (Test-Path -LiteralPath $scriptPath)) { throw "Source script not found: $scriptPath" }
if (-not (Test-Path -LiteralPath $stringsPath)) { throw "Strings file not found: $stringsPath" }
if (-not (Test-Path -LiteralPath $issPath)) { throw "Setup script not found: $issPath" }

# Validate the main script and all embedded backend scripts.
$tokens = $null
$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -gt 0) {
    $message = ($parseErrors | ForEach-Object { "line $($_.Extent.StartLineNumber): $($_.Message)" }) -join '; '
    throw "PowerShell parse errors in BatteryLimit.ps1: $message"
}

$mainText = [IO.File]::ReadAllText($scriptPath, [Text.Encoding]::UTF8)
$embeddedNames = @('InitScriptText', 'DellActionScriptText', 'AsusActionScriptText', 'HuaweiActionScriptText', 'LenovoActionScriptText')
foreach ($name in $embeddedNames) {
    $marker = '$script:' + $name + " = @'"
    $start = $mainText.IndexOf($marker)
    if ($start -lt 0) { throw "Embedded script marker not found: $name" }
    $contentStart = $start + $marker.Length
    if ($mainText.Substring($contentStart, 2) -eq "`r`n") { $contentStart += 2 }
    elseif ($mainText.Substring($contentStart, 1) -eq "`n") { $contentStart += 1 }
    $end = $mainText.IndexOf("`r`n'@", $contentStart)
    if ($end -lt 0) { $end = $mainText.IndexOf("`n'@", $contentStart) }
    if ($end -lt 0) { throw "Embedded script end marker not found: $name" }
    $embedded = $mainText.Substring($contentStart, $end - $contentStart)
    $embeddedTokens = $null
    $embeddedErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseInput($embedded, [ref]$embeddedTokens, [ref]$embeddedErrors)
    if ($embeddedErrors.Count -gt 0) {
        throw "Parse errors in $name`: $($embeddedErrors[0].Message)"
    }
}

# Validate localization tables and references.
$strings = Import-PowerShellDataFile -LiteralPath $stringsPath
$ruKeys = @($strings.ru.Keys | Sort-Object)
$enKeys = @($strings.en.Keys | Sort-Object)
$onlyRu = $ruKeys | Where-Object { $_ -notin $enKeys }
$onlyEn = $enKeys | Where-Object { $_ -notin $ruKeys }
if ($onlyRu -or $onlyEn) {
    throw "Localization key mismatch. Only RU: $($onlyRu -join ', '). Only EN: $($onlyEn -join ', ')."
}
$references = [regex]::Matches($mainText, '\$(?:script:T|Text)\.([A-Za-z0-9_]+)') |
    ForEach-Object { $_.Groups[1].Value } |
    Sort-Object -Unique
$missingKeys = @($references | Where-Object { $_ -notin $strings.en.Keys })
if ($missingKeys.Count -gt 0) {
    throw "Missing localization keys: $($missingKeys -join ', ')"
}

# Resolve the optional Dell module.
$moduleRoot = if ($DellProviderPath) { $DellProviderPath } else { Join-Path $repoRoot 'third_party\DellBIOSProvider' }
$moduleAvailable = Test-Path -LiteralPath (Join-Path $moduleRoot 'DellBIOSProvider.psd1')
if ($DellProviderPath -and -not $moduleAvailable) {
    throw "DellProviderPath does not contain DellBIOSProvider.psd1: $DellProviderPath"
}

# Locate Inno Setup.
if (-not $IsccPath) {
    $candidates = @()
    $command = Get-Command 'iscc.exe' -ErrorAction SilentlyContinue
    if ($command) { $candidates += $command.Source }
    $candidates += (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe') }
    if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe') }
    foreach ($registryPath in @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 6_is1',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 6_is1'
    )) {
        try {
            $location = (Get-ItemProperty -LiteralPath $registryPath -ErrorAction Stop).InstallLocation
            if ($location) { $candidates += (Join-Path $location 'ISCC.exe') }
        }
        catch { }
    }
    $IsccPath = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
}
if (-not $IsccPath -or -not (Test-Path -LiteralPath $IsccPath)) {
    throw 'Inno Setup 6 (ISCC.exe) was not found. Install it or pass -IsccPath.'
}

if (-not (Test-Path -LiteralPath $outputRoot)) {
    New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
}

Write-Output ("Localization keys: {0} RU / {1} EN, {2} references validated." -f $ruKeys.Count, $enKeys.Count, $references.Count)
if ($moduleAvailable) {
    Write-Output ("Dell provider module: {0} (will be included in the installer)." -f $moduleRoot)
}
else {
    Write-Output 'Dell provider module: not found (installer will be built without it).'
}
Write-Output ("Building: {0}" -f $issPath)
$isccArguments = @(
    '/Qp',
    ('/DSourceRoot=' + $sourceRoot),
    ('/DModuleRoot=' + $moduleRoot),
    ('/DOutputRoot=' + $outputRoot),
    $issPath
)
& $IsccPath @isccArguments
if ($LASTEXITCODE -ne 0) { throw "ISCC failed with exit code $LASTEXITCODE." }

$setup = Join-Path $outputRoot 'BatteryLimit-Setup-1.0.exe'
if (-not (Test-Path -LiteralPath $setup)) { throw "Setup output was not created: $setup" }
$hash = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
Write-Output ("Setup: {0}" -f $setup)
Write-Output ("SHA256: {0}" -f $hash)
