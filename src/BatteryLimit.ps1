[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$script:AppTitle = 'Battery Charge Limit'
$script:AppVersion = '1.0'
$script:ModulePath = Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules\DellBIOSProvider\DellBIOSProvider.psd1'
$script:IconPath = Join-Path $PSScriptRoot 'BatteryLimit.ico'
$script:SupportUrl = 'https://github.com/pavel0887-sys'
$script:LogDir = Join-Path $env:ProgramData 'BatteryLimit'
$script:LogPath = Join-Path $script:LogDir 'app.log'
$script:StringsFile = Join-Path $PSScriptRoot 'BatteryLimit.strings.psd1'
$script:LanguageDir = Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'BatteryLimit'
$script:LanguageFile = Join-Path $script:LanguageDir 'language.txt'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdministrator)) {
    try {
        $arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $PSCommandPath
        $elevatedShell = Join-Path $PSHOME 'powershell.exe'
        Start-Process -FilePath $elevatedShell -Verb RunAs -ArgumentList $arguments | Out-Null
    }
    catch {
        # If elevation is cancelled there is no reliable way to report it from a hidden process.
    }
    exit
}

function Write-AppLog([string]$Message) {
    try {
        if (-not (Test-Path -LiteralPath $script:LogDir)) {
            New-Item -ItemType Directory -Path $script:LogDir -Force | Out-Null
        }
        if ((Test-Path -LiteralPath $script:LogPath) -and ((Get-Item -LiteralPath $script:LogPath).Length -gt 1048576)) {
            Move-Item -LiteralPath $script:LogPath -Destination ($script:LogPath + '.old') -Force -ErrorAction SilentlyContinue
        }
        $line = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
        Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8
    }
    catch {
        # Logging must never break the UI.
    }
}

function Get-InitialAppLanguage {
    $saved = $null
    try {
        if (Test-Path -LiteralPath $script:LanguageFile) {
            $saved = ([IO.File]::ReadAllText($script:LanguageFile)).Trim().ToLowerInvariant()
        }
    }
    catch { }
    if ($saved -eq 'ru' -or $saved -eq 'en') { return $saved }
    $uiLanguage = [System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName
    if ($uiLanguage -eq 'ru') { return 'ru' }
    return 'en'
}

if (-not (Test-Path -LiteralPath $script:StringsFile)) {
    throw "Localization data not found: $script:StringsFile"
}
$script:AllText = Import-PowerShellDataFile -LiteralPath $script:StringsFile
$script:Language = Get-InitialAppLanguage
$script:T = $script:AllText[$script:Language]
$script:AppTitle = $script:T.AppTitle

function Switch-AppLanguage {
    if ($script:PendingKind -in @('Apply', 'Reset')) {
        Set-Status $script:T.StatusWait $script:ColorWarning
        return
    }
    $targetLanguage = if ($script:Language -eq 'ru') { 'en' } else { 'ru' }
    try {
        if (-not (Test-Path -LiteralPath $script:LanguageDir)) {
            New-Item -ItemType Directory -Path $script:LanguageDir -Force | Out-Null
        }
        [IO.File]::WriteAllText($script:LanguageFile, $targetLanguage, [Text.Encoding]::ASCII)
    }
    catch {
        [void][System.Windows.Forms.MessageBox]::Show(
            $script:Form,
            ($script:T.LangSaveError -f $_.Exception.Message),
            $script:AppTitle,
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
        return
    }
    try {
        $arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $PSCommandPath
        $shell = Join-Path $PSHOME 'powershell.exe'
        Start-Process -FilePath $shell -ArgumentList $arguments -WorkingDirectory $PSScriptRoot | Out-Null
    }
    catch {
        [void][System.Windows.Forms.MessageBox]::Show(
            $script:Form,
            ($script:T.LangRestartError -f $_.Exception.Message),
            $script:AppTitle,
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
        return
    }
    Write-AppLog ('Language switch: ' + $targetLanguage)
    $script:Form.Close()
}

Write-AppLog "Start: version=$($script:AppVersion) admin=True language=$($script:Language)"

try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()
    [System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)
}
catch {
    Write-AppLog ('UI assembly error: ' + $_.Exception.Message)
    exit 1
}

# Прямой драйвер Lenovo PM (IBMPmDrv) используется только на Lenovo ThinkPad.
try {
    Add-Type -Language CSharp -ErrorAction Stop -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

public static class LenovoBatteryNative
{
    private const uint GENERIC_READ = 0x80000000;
    private const uint FILE_SHARE_READ = 0x00000001;
    private const uint OPEN_EXISTING = 3;
    private const uint IOCTL_SET_CHARGE_MODE = 0x0022261C;
    private const uint IOCTL_SET_START = 0x00222630;
    private const uint IOCTL_SET_STOP = 0x00222638;
    private const uint PRIMARY_BATTERY = 0x00000100;
    private const uint THRESHOLD_MODE = 0x00000101;
    private const uint AUTO_MODE = 0x00000000;

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern IntPtr CreateFileW(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool DeviceIoControl(IntPtr hDevice, uint dwIoControlCode, ref uint lpInBuffer, uint nInBufferSize, out uint lpOutBuffer, uint nOutBufferSize, out uint lpBytesReturned, IntPtr lpOverlapped);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    private static IntPtr Open()
    {
        IntPtr handle = CreateFileW(@"\\.\IBMPmDrv", GENERIC_READ, FILE_SHARE_READ, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero);
        if (handle == new IntPtr(-1) || handle == IntPtr.Zero)
            throw new Win32Exception(Marshal.GetLastWin32Error(), "Failed to open the IBMPmDrv device.");
        return handle;
    }

    private static void Send(IntPtr handle, uint code, uint payload)
    {
        uint input = payload;
        uint output;
        uint returned;
        if (!DeviceIoControl(handle, code, ref input, 4, out output, 4, out returned, IntPtr.Zero))
            throw new Win32Exception(Marshal.GetLastWin32Error(), "Lenovo driver error.");
        if (returned != 4)
            throw new InvalidOperationException("Lenovo driver returned an incomplete response.");
        if ((output & 0x80000000U) != 0)
            throw new InvalidOperationException("Lenovo driver rejected the command.");
    }

    public static void Probe()
    {
        IntPtr handle = Open();
        CloseHandle(handle);
    }

    public static void Apply(int start, int stop)
    {
        if (start < 0 || start > 99 || stop < 0 || stop > 99)
            throw new ArgumentOutOfRangeException("start", "Threshold must be between 0 and 99%.");
        IntPtr handle = Open();
        try
        {
            Send(handle, IOCTL_SET_CHARGE_MODE, THRESHOLD_MODE);
            Send(handle, IOCTL_SET_STOP, PRIMARY_BATTERY | (uint)stop);
            Send(handle, IOCTL_SET_START, PRIMARY_BATTERY | (uint)start);
        }
        finally
        {
            CloseHandle(handle);
        }
    }

    public static void Release()
    {
        IntPtr handle = Open();
        try
        {
            Send(handle, IOCTL_SET_STOP, PRIMARY_BATTERY);
            Send(handle, IOCTL_SET_START, PRIMARY_BATTERY);
            Send(handle, IOCTL_SET_CHARGE_MODE, AUTO_MODE);
        }
        finally
        {
            CloseHandle(handle);
        }
    }
}
'@
}
catch {
    Write-AppLog ('Lenovo native helper error: ' + $_.Exception.Message)
}

$script:ColorHeader = [System.Drawing.ColorTranslator]::FromHtml('#123B70')
$script:ColorHeaderSub = [System.Drawing.ColorTranslator]::FromHtml('#C9DDF8')
$script:ColorBackground = [System.Drawing.ColorTranslator]::FromHtml('#F4F6F9')
$script:ColorCard = [System.Drawing.Color]::White
$script:ColorText = [System.Drawing.ColorTranslator]::FromHtml('#17212F')
$script:ColorMuted = [System.Drawing.ColorTranslator]::FromHtml('#617086')
$script:ColorGreen = [System.Drawing.ColorTranslator]::FromHtml('#2E7D32')
$script:ColorGreenHover = [System.Drawing.ColorTranslator]::FromHtml('#256A2A')
$script:ColorGreenDark = [System.Drawing.ColorTranslator]::FromHtml('#1F5F24')
$script:ColorError = [System.Drawing.ColorTranslator]::FromHtml('#B42318')
$script:ColorWarning = [System.Drawing.ColorTranslator]::FromHtml('#9A6700')
$script:ColorButtonSecondary = [System.Drawing.ColorTranslator]::FromHtml('#E8EDF4')
$script:ColorButtonSecondaryHover = [System.Drawing.ColorTranslator]::FromHtml('#DCE4EE')

$script:FontRegular = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Regular)
$script:FontSmall = New-Object System.Drawing.Font('Segoe UI', 8.25, [System.Drawing.FontStyle]::Regular)
$script:FontSmallBold = New-Object System.Drawing.Font('Segoe UI', 7.5, [System.Drawing.FontStyle]::Bold)
$script:FontTitle = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
$script:FontSubtitle = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Regular)
$script:FontSection = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$script:FontButton = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$script:FontButtonRegular = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Regular)
$script:FontBatteryBig = New-Object System.Drawing.Font('Segoe UI', 26, [System.Drawing.FontStyle]::Bold)
$script:FontMode = New-Object System.Drawing.Font('Segoe UI', 10.5, [System.Drawing.FontStyle]::Bold)
$script:FontLink = New-Object System.Drawing.Font('Segoe UI', 8.5, [System.Drawing.FontStyle]::Bold)
$script:FontDialogTitle = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)

$script:InitScriptText = @'
param($ModulePath, $Text)

$ErrorActionPreference = 'Stop'

function New-BackendState {
    param([hashtable]$Values)
    $base = @{
        Success = $true
        Error = $null
        Supported = $false
        Backend = 'Unsupported'
        Vendor = ''
        Model = ''
        Mode = ''
        ModeLabel = $Text.W_Unavailable
        Start = $null
        Stop = $null
        SupportsStart = $false
        SupportsRead = $false
        LimitActive = $false
        Experimental = $false
        MinStart = 50
        MaxStart = 95
        MinStop = 55
        MaxStop = 100
        MinGap = 5
        Note = ''
        SupportLabel = $Text.W_Unsupported
        UnsupportedReason = $null
    }
    foreach ($key in $Values.Keys) { $base[$key] = $Values[$key] }
    return [pscustomobject]$base
}

function Get-DellModeLabel {
    param([string]$Mode, [int]$Start, [int]$Stop)
    switch ($Mode) {
        'Custom' { return ($Text.W_DellCustom -f $Start, $Stop) }
        'Standard' { return $Text.W_DellStandard }
        'PrimAcUse' { return $Text.W_DellPrimAc }
        'Adaptive' { return $Text.W_DellAdaptive }
        'Express' { return $Text.W_DellExpress }
        default { return $Mode }
    }
}

function Get-LenovoBatteryKeyPath {
    $bases = @(
        'HKLM:\SOFTWARE\WOW6432Node\Lenovo\PWRMGRV\ConfKeys\Data',
        'HKLM:\SOFTWARE\Lenovo\PWRMGRV\ConfKeys\Data'
    )
    foreach ($base in $bases) {
        if (-not (Test-Path -LiteralPath $base)) { continue }
        foreach ($key in @(Get-ChildItem -LiteralPath $base -ErrorAction SilentlyContinue)) {
            $props = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
            if ($props -and $props.PSObject.Properties['ChargeStartPercentage']) {
                return (Join-Path $base $key.PSChildName)
            }
        }
    }
    return $null
}

function Get-LenovoState {
    param([string]$KeyPath)
    $props = Get-ItemProperty -LiteralPath $KeyPath -ErrorAction Stop
    $start = 50
    $stop = 80
    if ($props.PSObject.Properties['ChargeStartPercentage']) { $start = [int]$props.ChargeStartPercentage }
    if ($props.PSObject.Properties['ChargeStopPercentage']) { $stop = [int]$props.ChargeStopPercentage }
    $startCtrl = 0
    $stopCtrl = 0
    if ($props.PSObject.Properties['ChargeStartControl']) { $startCtrl = [int]$props.ChargeStartControl }
    if ($props.PSObject.Properties['ChargeStopControl']) { $stopCtrl = [int]$props.ChargeStopControl }
    return [pscustomobject]@{
        Start = $start
        Stop = $stop
        Enabled = (($startCtrl -ne 0) -and ($stopCtrl -ne 0))
    }
}

function Invoke-HuaweiRaw {
    param([byte[]]$Command)
    $instance = Get-CimInstance -Namespace 'root\WMI' -ClassName 'OemWMIMethod' -ErrorAction Stop | Select-Object -First 1
    if (-not $instance) { throw $Text.W_HuaweiClassMissing }
    $input = [byte[]]::new(64)
    for ($i = 0; $i -lt $Command.Length -and $i -lt 64; $i++) { $input[$i] = [byte]$Command[$i] }
    $result = Invoke-CimMethod -InputObject $instance -MethodName 'OemWMIfun' -Arguments @{ u8Input = $input } -ErrorAction Stop
    $outProperty = $result.PSObject.Properties | Where-Object { $_.Name -match 'u8Output|U8Output|Output' } | Select-Object -First 1
    if (-not $outProperty) { throw $Text.W_HuaweiNoOutput }
    $out = [byte[]]$outProperty.Value
    if (-not $out -or $out.Length -lt 5) { throw $Text.W_HuaweiShortOutput }
    return [pscustomobject]@{ Bytes = $out }
}

$vendorDisplay = ''
$model = ''
$backend = 'Unsupported'
$resultObject = $null

try {
    $computer = Get-CimInstance -Namespace 'root\cimv2' -ClassName Win32_ComputerSystem -ErrorAction Stop | Select-Object -First 1
    $model = ([string]$computer.Model).Trim()
    $rawVendor = ([string]$computer.Manufacturer).Trim()
    $vendorDisplay = $rawVendor
    $batteries = @(Get-CimInstance -Namespace 'root\cimv2' -ClassName Win32_Battery -ErrorAction SilentlyContinue)
    $hasBattery = $batteries.Count -gt 0

    if ($rawVendor -match 'Dell') {
        $vendorDisplay = 'Dell'; $backend = 'Dell'
    }
    elseif ($rawVendor -match 'ASUS|ASUSTeK') {
        $vendorDisplay = 'ASUS'; $backend = 'ASUS'
    }
    elseif ($rawVendor -match 'HUAWEI|HONOR') {
        $vendorDisplay = 'Huawei'; $backend = 'Huawei'
    }
    elseif ($rawVendor -match 'LENOVO') {
        $vendorDisplay = 'Lenovo'; $backend = 'Lenovo'
    }
    else {
        if ($rawVendor -match 'HP|Hewlett-Packard') { $vendorDisplay = 'HP' }
        elseif ($rawVendor -match 'Acer') { $vendorDisplay = 'Acer' }
        elseif ($rawVendor -match 'Micro-Star|MSI') { $vendorDisplay = 'MSI' }
        elseif ($rawVendor -match 'Samsung') { $vendorDisplay = 'Samsung' }
        elseif ($rawVendor -match 'LG') { $vendorDisplay = 'LG' }
        elseif ($rawVendor -match 'Microsoft') { $vendorDisplay = 'Microsoft' }
        $backend = 'Unsupported'
    }

    if (-not $hasBattery) {
        return (New-BackendState @{
            Success = $true; Supported = $false; Backend = 'Unsupported'; Vendor = $vendorDisplay; Model = $model
            ModeLabel = $Text.W_Unavailable; SupportLabel = $Text.W_Unsupported
            Note = $Text.W_BatteryNotFound
            UnsupportedReason = $Text.W_BatteryNotFound
        })
    }

    switch ($backend) {
        'Dell' {
            try {
                if (-not (Test-Path -LiteralPath $ModulePath)) { throw $Text.W_DellModuleMissing }
                Import-Module $ModulePath -Global -Force -ErrorAction Stop
                $items = @(Get-ChildItem 'DellSMBIOS:\PowerManagement' -ErrorAction Stop)
                $modeItem = $items | Where-Object { $_.Attribute -eq 'PrimaryBattChargeCfg' } | Select-Object -First 1
                $startItem = $items | Where-Object { $_.Attribute -eq 'CustomChargeStart' } | Select-Object -First 1
                $stopItem = $items | Where-Object { $_.Attribute -eq 'CustomChargeStop' } | Select-Object -First 1
                if (-not $modeItem -or -not $startItem -or -not $stopItem) {
                    throw $Text.W_DellNoThresholds
                }
                $mode = [string]$modeItem.CurrentValue
                $start = [int]$startItem.CurrentValue
                $stop = [int]$stopItem.CurrentValue
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $true; Backend = 'Dell'; Vendor = $vendorDisplay; Model = $model
                    Mode = $mode; ModeLabel = (Get-DellModeLabel $mode $start $stop)
                    Start = $start; Stop = $stop; SupportsStart = $true; SupportsRead = $true
                    LimitActive = ($mode -eq 'Custom'); Experimental = $false
                    MinStart = 50; MaxStart = 95; MinStop = 55; MaxStop = 100; MinGap = 5
                    Note = $Text.W_DellNote
                    SupportLabel = $Text.W_DellSupport
                }
            }
            catch {
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $false; Backend = 'Unsupported'; Vendor = $vendorDisplay; Model = $model
                    ModeLabel = $Text.W_Unavailable; SupportLabel = $Text.W_Unsupported
                    Note = $Text.W_DellUnavailableNote
                    UnsupportedReason = ('Dell: ' + $_.Exception.Message)
                }
            }
        }
        'ASUS' {
            try {
                $asusClass = Get-CimClass -Namespace 'root\WMI' -ClassName 'AsusAtkWmi_WMNB' -ErrorAction SilentlyContinue
                $asusInstance = Get-CimInstance -Namespace 'root\WMI' -ClassName 'AsusAtkWmi_WMNB' -ErrorAction SilentlyContinue | Select-Object -First 1
                if (-not $asusClass -or -not $asusInstance) { throw $Text.W_AsusNotFound }
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $true; Backend = 'ASUS'; Vendor = $vendorDisplay; Model = $model
                    Mode = 'WriteOnly'; ModeLabel = $Text.W_AsusUnreadable
                    Start = $null; Stop = $null; SupportsStart = $false; SupportsRead = $false
                    LimitActive = $false; Experimental = $true
                    MinStart = 50; MaxStart = 95; MinStop = 40; MaxStop = 99; MinGap = 5
                    Note = $Text.W_AsusNote
                    SupportLabel = $Text.W_AsusSupport
                }
            }
            catch {
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $false; Backend = 'Unsupported'; Vendor = $vendorDisplay; Model = $model
                    ModeLabel = $Text.W_Unavailable; SupportLabel = $Text.W_Unsupported
                    Note = $Text.W_AsusUnavailableNote
                    UnsupportedReason = ('ASUS: ' + $_.Exception.Message)
                }
            }
        }
        'Huawei' {
            try {
                $huaweiClass = Get-CimClass -Namespace 'root\WMI' -ClassName 'OemWMIMethod' -ErrorAction SilentlyContinue
                if (-not $huaweiClass) { throw $Text.W_HuaweiNotFound }
                $query = [byte[]]::new(2)
                $query[0] = 0x03
                $query[1] = 0x16
                $out = (Invoke-HuaweiRaw $query).Bytes
                if ($out[0] -ne 0) { throw $Text.W_HuaweiNoThresholds }
                $mode = [int]$out[1]
                $lo = [int]$out[3]
                $hi = [int]$out[4]
                $modeLabel = $Text.W_HuaweiMode + $mode
                if ($mode -eq 1) { $modeLabel = ($Text.W_Threshold -f $lo, $hi) }
                elseif ($mode -eq 4) { $modeLabel = $Text.W_NoLimit }
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $true; Backend = 'Huawei'; Vendor = $vendorDisplay; Model = $model
                    Mode = ('Huawei:' + $mode); ModeLabel = $modeLabel
                    Start = $lo; Stop = $hi; SupportsStart = $true; SupportsRead = $true
                    LimitActive = ($mode -eq 1 -and $hi -lt 100); Experimental = $true
                    MinStart = 50; MaxStart = 95; MinStop = 55; MaxStop = 100; MinGap = 5
                    Note = $Text.W_HuaweiNote
                    SupportLabel = $Text.W_HuaweiSupport
                }
            }
            catch {
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $false; Backend = 'Unsupported'; Vendor = $vendorDisplay; Model = $model
                    ModeLabel = $Text.W_Unavailable; SupportLabel = $Text.W_Unsupported
                    Note = $Text.W_HuaweiUnavailableNote
                    UnsupportedReason = ('Huawei: ' + $_.Exception.Message)
                }
            }
        }
        'Lenovo' {
            try {
                $service = Get-Service -Name 'IBMPMDRV' -ErrorAction SilentlyContinue
                if (-not $service) { throw $Text.W_LenovoNoDriver }
                if (-not ('LenovoBatteryNative' -as [type])) { throw $Text.W_LenovoNoHelper }
                $keyPath = Get-LenovoBatteryKeyPath
                if (-not $keyPath) { throw $Text.W_LenovoNoConfig }
                $lenovo = Get-LenovoState $keyPath
                $modeLabel = $Text.W_NoLimit
                if ($lenovo.Enabled) { $modeLabel = ($Text.W_Threshold -f $lenovo.Start, $lenovo.Stop) }
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $true; Backend = 'Lenovo'; Vendor = $vendorDisplay; Model = $model
                    Mode = 'LenovoPM'; ModeLabel = $modeLabel
                    Start = $lenovo.Start; Stop = $lenovo.Stop; SupportsStart = $true; SupportsRead = $true
                    LimitActive = $lenovo.Enabled; Experimental = $true
                    MinStart = 40; MaxStart = 94; MinStop = 45; MaxStop = 99; MinGap = 5
                    Note = $Text.W_LenovoNote
                    SupportLabel = $Text.W_LenovoSupport
                }
            }
            catch {
                $resultObject = New-BackendState @{
                    Success = $true; Supported = $false; Backend = 'Unsupported'; Vendor = $vendorDisplay; Model = $model
                    ModeLabel = $Text.W_Unavailable; SupportLabel = $Text.W_Unsupported
                    Note = $Text.W_LenovoUnavailableNote
                    UnsupportedReason = ('Lenovo: ' + $_.Exception.Message)
                }
            }
        }
        default {
            $resultObject = New-BackendState @{
                Success = $true; Supported = $false; Backend = 'Unsupported'; Vendor = $vendorDisplay; Model = $model
                ModeLabel = $Text.W_Unavailable; SupportLabel = $Text.W_Unsupported
                Note = $Text.W_UnsupportedVendorNote
                UnsupportedReason = ($Text.W_UnsupportedVendorReason -f $vendorDisplay)
            }
        }
    }
}
catch {
    $resultObject = New-BackendState @{
        Success = $false; Error = $_.Exception.Message; Supported = $false
        Backend = 'Unsupported'; Vendor = $vendorDisplay; Model = $model
        ModeLabel = $Text.W_ModeError; SupportLabel = $Text.W_DetectionError
        Note = $Text.W_DetectFailedNote
        UnsupportedReason = $_.Exception.Message
    }
}

return $resultObject
'@

$script:DellActionScriptText = @'
param([string]$Action, [int]$Start, [int]$Stop, $Text)

$ErrorActionPreference = 'Stop'

function Get-Attr($Items, [string]$Name) {
    $item = $Items | Where-Object { $_.Attribute -eq $Name } | Select-Object -First 1
    if (-not $item) { throw ($Text.W_BiosAttributeNotFound -f $Name) }
    return [string]$item.CurrentValue
}

function Get-DellModeLabel {
    param([string]$Mode, [int]$Start, [int]$Stop)
    switch ($Mode) {
        'Custom' { return ($Text.W_DellCustom -f $Start, $Stop) }
        'Standard' { return $Text.W_DellStandard }
        'PrimAcUse' { return $Text.W_DellPrimAc }
        'Adaptive' { return $Text.W_DellAdaptive }
        'Express' { return $Text.W_DellExpress }
        default { return $Mode }
    }
}

function Get-DellState {
    $items = @(Get-ChildItem 'DellSMBIOS:\PowerManagement' -ErrorAction Stop)
    $mode = Get-Attr $items 'PrimaryBattChargeCfg'
    $start = [int](Get-Attr $items 'CustomChargeStart')
    $stop = [int](Get-Attr $items 'CustomChargeStop')
    [pscustomobject]@{
        Mode = $mode
        Start = $start
        Stop = $stop
    }
}

function New-DellActionState($State) {
    [pscustomobject]@{
        Success = $true
        Mode = $State.Mode
        ModeLabel = (Get-DellModeLabel $State.Mode $State.Start $State.Stop)
        Start = [int]$State.Start
        Stop = [int]$State.Stop
        LimitActive = ($State.Mode -eq 'Custom')
        Error = $null
    }
}

$oldMode = $null
$oldStart = 50
$oldStop = 80
$advWasEnabled = $false
$touched = $false

try {
    switch ($Action) {
        'Status' {
            $state = Get-DellState
            return (New-DellActionState $state)
        }
        'Apply' {
            if ($Start -lt 50 -or $Start -gt 95) { throw $Text.W_StartRange }
            if ($Stop -lt 55 -or $Stop -gt 100) { throw $Text.W_StopRange }
            if (($Stop - $Start) -lt 5) { throw $Text.W_GapRange }

            $state = Get-DellState
            $oldMode = $state.Mode
            $oldStart = $state.Start
            $oldStop = $state.Stop
            $touched = $true

            $items = @(Get-ChildItem 'DellSMBIOS:\PowerManagement' -ErrorAction Stop)
            $adv = $items | Where-Object { $_.Attribute -eq 'AdvBatteryChargeCfg' } | Select-Object -First 1
            if ($adv -and [string]$adv.CurrentValue -eq 'Enabled') {
                $advWasEnabled = $true
                Set-Item -Path 'DellSMBIOS:\PowerManagement\AdvBatteryChargeCfg' -Value 'Disabled' -Confirm:$false -ErrorAction Stop
                Start-Sleep -Milliseconds 700
            }

            Set-Item -Path 'DellSMBIOS:\PowerManagement\PrimaryBattChargeCfg' -Value 'Custom' -Confirm:$false -ErrorAction Stop
            Start-Sleep -Milliseconds 700
            Set-Item -Path 'DellSMBIOS:\PowerManagement\CustomChargeStart' -Value ([string]$Start) -Confirm:$false -ErrorAction Stop
            Start-Sleep -Milliseconds 700
            Set-Item -Path 'DellSMBIOS:\PowerManagement\CustomChargeStop' -Value ([string]$Stop) -Confirm:$false -ErrorAction Stop
            Start-Sleep -Seconds 2

            $after = Get-DellState
            if ($after.Mode -ne 'Custom' -or $after.Start -ne $Start -or $after.Stop -ne $Stop) {
                throw (($Text.W_ApplyNotConfirmed -f $after.Mode, $after.Start, $after.Stop))
            }
            return (New-DellActionState $after)
        }
        'Reset' {
            Set-Item -Path 'DellSMBIOS:\PowerManagement\PrimaryBattChargeCfg' -Value 'Standard' -Confirm:$false -ErrorAction Stop
            Start-Sleep -Seconds 2
            $after = Get-DellState
            if ($after.Mode -ne 'Standard') {
                throw (($Text.W_DellResetFailed -f $after.Mode))
            }
            return (New-DellActionState $after)
        }
        default {
            throw ($Text.W_UnknownAction -f $Action)
        }
    }
}
catch {
    $message = $_.Exception.Message
    if ($touched) {
        try {
            Set-Item -Path 'DellSMBIOS:\PowerManagement\CustomChargeStart' -Value ([string]$oldStart) -Confirm:$false -ErrorAction Stop
            Set-Item -Path 'DellSMBIOS:\PowerManagement\CustomChargeStop' -Value ([string]$oldStop) -Confirm:$false -ErrorAction Stop
            Set-Item -Path 'DellSMBIOS:\PowerManagement\PrimaryBattChargeCfg' -Value ([string]$oldMode) -Confirm:$false -ErrorAction Stop
            if ($advWasEnabled) {
                Set-Item -Path 'DellSMBIOS:\PowerManagement\AdvBatteryChargeCfg' -Value 'Enabled' -Confirm:$false -ErrorAction Stop
            }
            $message = $message + $Text.W_DellRollbackOk
        }
        catch {
            $message = $message + $Text.W_DellRollbackFailed
        }
    }
    [pscustomobject]@{
        Success = $false
        Mode = $null
        ModeLabel = $null
        Start = 0
        Stop = 0
        LimitActive = $false
        Error = $message
    }
}
'@

$script:AsusActionScriptText = @'
param([string]$Action, [int]$Start, [int]$Stop, $Text)

$ErrorActionPreference = 'Stop'

function Get-AsusInstance {
    $instance = Get-CimInstance -Namespace 'root\WMI' -ClassName 'AsusAtkWmi_WMNB' -ErrorAction Stop | Select-Object -First 1
    if (-not $instance) { throw $Text.W_AsusMissing }
    return $instance
}

function Set-AsusBatteryLimit([int]$Limit) {
    $instance = Get-AsusInstance
    $returned = Invoke-CimMethod -InputObject $instance -MethodName 'DEVS' -Arguments @{
        Device_ID = [uint32]0x00120057
        Control_status = [uint32]$Limit
    } -ErrorAction Stop

    $resultValue = $null
    foreach ($property in $returned.PSObject.Properties) {
        if ($property.Name -eq 'result') { $resultValue = $property.Value; break }
    }
    if ($null -eq $resultValue) {
        foreach ($property in $returned.PSObject.Properties) {
            if ($property.Name -eq 'ReturnValue') { $resultValue = $property.Value; break }
        }
    }
    if ($null -eq $resultValue) { throw $Text.W_AsusNoResult }
    if ([int64]$resultValue -ne 1) { throw (($Text.W_AsusRejected -f $resultValue)) }
}

try {
    switch ($Action) {
        'Status' {
            return [pscustomobject]@{
                Success = $true
                Mode = 'WriteOnly'
                ModeLabel = $Text.W_AsusUnreadable
                Start = $null
                Stop = $null
                LimitActive = $false
                Error = $null
            }
        }
        'Apply' {
            if ($Stop -lt 40 -or $Stop -gt 99) { throw $Text.W_AsusStopRange }
            Set-AsusBatteryLimit $Stop
            return [pscustomobject]@{
                Success = $true
                Mode = 'WriteOnly'
                ModeLabel = ($Text.W_AsusSet -f $Stop)
                Start = $null
                Stop = $Stop
                LimitActive = $true
                Error = $null
            }
        }
        'Reset' {
            Set-AsusBatteryLimit 100
            return [pscustomobject]@{
                Success = $true
                Mode = 'WriteOnly'
                ModeLabel = $Text.W_AsusRemoved
                Start = $null
                Stop = $null
                LimitActive = $false
                Error = $null
            }
        }
        default {
            throw ($Text.W_UnknownAction -f $Action)
        }
    }
}
catch {
    [pscustomobject]@{
        Success = $false
        Mode = $null
        ModeLabel = $null
        Start = $null
        Stop = $null
        LimitActive = $false
        Error = $_.Exception.Message
    }
}
'@

$script:HuaweiActionScriptText = @'
param([string]$Action, [int]$Start, [int]$Stop, $Text)

$ErrorActionPreference = 'Stop'

function Invoke-HuaweiRaw {
    param([byte[]]$Command)
    $instance = Get-CimInstance -Namespace 'root\WMI' -ClassName 'OemWMIMethod' -ErrorAction Stop | Select-Object -First 1
    if (-not $instance) { throw $Text.W_HuaweiClassMissing }
    $input = [byte[]]::new(64)
    for ($i = 0; $i -lt $Command.Length -and $i -lt 64; $i++) { $input[$i] = [byte]$Command[$i] }
    $result = Invoke-CimMethod -InputObject $instance -MethodName 'OemWMIfun' -Arguments @{ u8Input = $input } -ErrorAction Stop
    $outProperty = $result.PSObject.Properties | Where-Object { $_.Name -match 'u8Output|U8Output|Output' } | Select-Object -First 1
    if (-not $outProperty) { throw $Text.W_HuaweiNoOutput }
    $out = [byte[]]$outProperty.Value
    if (-not $out -or $out.Length -lt 5) { throw $Text.W_HuaweiShortOutput }
    return [pscustomobject]@{ Bytes = $out }
}

function Get-HuaweiActionState {
    $query = [byte[]]::new(2)
    $query[0] = 0x03
    $query[1] = 0x16
    $out = (Invoke-HuaweiRaw $query).Bytes
    if ($out[0] -ne 0) { throw (($Text.W_HuaweiErrorCode -f $out[0])) }
    $mode = [int]$out[1]
    $lo = [int]$out[3]
    $hi = [int]$out[4]
    $modeLabel = $Text.W_HuaweiMode + $mode
    if ($mode -eq 1) { $modeLabel = ($Text.W_Threshold -f $lo, $hi) }
    elseif ($mode -eq 4) { $modeLabel = $Text.W_NoLimit }
    return [pscustomobject]@{
        Success = $true
        Mode = ('Huawei:' + $mode)
        RawMode = $mode
        ModeLabel = $modeLabel
        Start = $lo
        Stop = $hi
        LimitActive = ($mode -eq 1 -and $hi -lt 100)
        Error = $null
    }
}

try {
    switch ($Action) {
        'Status' {
            return (Get-HuaweiActionState)
        }
        'Apply' {
            if ($Start -lt 50 -or $Start -gt 95) { throw $Text.W_StartRange }
            if ($Stop -lt 55 -or $Stop -gt 100) { throw $Text.W_StopRange }
            if (($Stop - $Start) -lt 5) { throw $Text.W_GapRange }

            $command = [byte[]]::new(6)
            $command[0] = 0x03
            $command[1] = 0x15
            $command[2] = 0x01
            $command[3] = 0x48
            $command[4] = [byte]$Start
            $command[5] = [byte]$Stop
            $out = (Invoke-HuaweiRaw $command).Bytes
            if ($out[0] -ne 0) { throw (($Text.W_HuaweiCommandRejected -f $out[0])) }
            Start-Sleep -Milliseconds 500

            $state = Get-HuaweiActionState
            if ($state.RawMode -ne 1 -or $state.Start -ne $Start -or $state.Stop -ne $Stop) {
                throw (($Text.W_ApplyNotConfirmed -f $state.RawMode, $state.Start, $state.Stop))
            }
            return $state
        }
        'Reset' {
            $command = [byte[]]::new(6)
            $command[0] = 0x03
            $command[1] = 0x15
            $command[2] = 0x04
            $command[3] = 0x48
            $command[4] = 0x5F
            $command[5] = 0x64
            $out = (Invoke-HuaweiRaw $command).Bytes
            if ($out[0] -ne 0) { throw (($Text.W_HuaweiCommandRejected -f $out[0])) }
            Start-Sleep -Milliseconds 500

            $state = Get-HuaweiActionState
            if (-not (($state.RawMode -eq 4) -or ($state.Start -ge 95 -and $state.Stop -ge 100))) {
                throw (($Text.W_HuaweiResetFailed -f $state.RawMode, $state.Start, $state.Stop))
            }
            $state.ModeLabel = $Text.W_NoLimit
            $state.LimitActive = $false
            return $state
        }
        default {
            throw ($Text.W_UnknownAction -f $Action)
        }
    }
}
catch {
    [pscustomobject]@{
        Success = $false
        Mode = $null
        ModeLabel = $null
        Start = $null
        Stop = $null
        LimitActive = $false
        Error = $_.Exception.Message
    }
}
'@

$script:LenovoActionScriptText = @'
param([string]$Action, [int]$Start, [int]$Stop, $Text)

$ErrorActionPreference = 'Stop'

function Get-LenovoBatteryKeyPath {
    $bases = @(
        'HKLM:\SOFTWARE\WOW6432Node\Lenovo\PWRMGRV\ConfKeys\Data',
        'HKLM:\SOFTWARE\Lenovo\PWRMGRV\ConfKeys\Data'
    )
    foreach ($base in $bases) {
        if (-not (Test-Path -LiteralPath $base)) { continue }
        foreach ($key in @(Get-ChildItem -LiteralPath $base -ErrorAction SilentlyContinue)) {
            $props = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
            if ($props -and $props.PSObject.Properties['ChargeStartPercentage']) {
                return (Join-Path $base $key.PSChildName)
            }
        }
    }
    return $null
}

function Read-LenovoState {
    param([string]$KeyPath)
    $props = Get-ItemProperty -LiteralPath $KeyPath -ErrorAction Stop
    $start = 50
    $stop = 80
    if ($props.PSObject.Properties['ChargeStartPercentage']) { $start = [int]$props.ChargeStartPercentage }
    if ($props.PSObject.Properties['ChargeStopPercentage']) { $stop = [int]$props.ChargeStopPercentage }
    $startCtrl = 0
    $stopCtrl = 0
    if ($props.PSObject.Properties['ChargeStartControl']) { $startCtrl = [int]$props.ChargeStartControl }
    if ($props.PSObject.Properties['ChargeStopControl']) { $stopCtrl = [int]$props.ChargeStopControl }
    return [pscustomobject]@{
        Start = $start
        Stop = $stop
        Enabled = (($startCtrl -ne 0) -and ($stopCtrl -ne 0))
    }
}

function Set-LenovoDword {
    param([string]$KeyPath, [string]$Name, [int]$Value)
    New-ItemProperty -LiteralPath $KeyPath -Name $Name -Value $Value -PropertyType DWord -Force | Out-Null
}

function Write-LenovoConfig {
    param([string]$KeyPath, [int]$Start, [int]$Stop, [bool]$Enabled)
    $control = 0
    if ($Enabled) { $control = 1 }
    Set-LenovoDword $KeyPath 'ChargeStartPercentage' $Start
    Set-LenovoDword $KeyPath 'ChargeStopPercentage' $Stop
    Set-LenovoDword $KeyPath 'ChargeStartControl' $control
    Set-LenovoDword $KeyPath 'ChargeStopControl' $control
}

function Ensure-LenovoService {
    $service = Get-Service -Name 'IBMPMDRV' -ErrorAction Stop
    if ($service.Status -eq 'Running') { return }
    try {
        Start-Service -Name 'IBMPMDRV' -ErrorAction Stop
    }
    catch {
        try {
            Set-Service -Name 'IBMPMDRV' -StartupType Manual -ErrorAction Stop
            Start-Service -Name 'IBMPMDRV' -ErrorAction Stop
        }
        catch {
            throw ($Text.W_LenovoServiceFailed + $_.Exception.Message)
        }
    }
    Start-Sleep -Milliseconds 500
}

function New-LenovoActionState($State) {
    $label = $Text.W_NoLimit
    if ($State.Enabled) { $label = ($Text.W_Threshold -f $State.Start, $State.Stop) }
    return [pscustomobject]@{
        Success = $true
        Mode = 'LenovoPM'
        ModeLabel = $label
        Start = [int]$State.Start
        Stop = [int]$State.Stop
        LimitActive = $State.Enabled
        Error = $null
    }
}

try {
    if (-not ('LenovoBatteryNative' -as [type])) { throw $Text.W_LenovoHelperNotLoaded }
    $keyPath = Get-LenovoBatteryKeyPath
    if (-not $keyPath) { throw $Text.W_LenovoNoPwr }

    switch ($Action) {
        'Status' {
            $old = Read-LenovoState $keyPath
            return (New-LenovoActionState $old)
        }
        'Apply' {
            if ($Start -lt 40 -or $Start -gt 94) { throw $Text.W_LenovoStartRange }
            if ($Stop -lt 45 -or $Stop -gt 99) { throw $Text.W_LenovoStopRange }
            if (($Stop - $Start) -lt 5) { throw $Text.W_GapRange }

            $old = Read-LenovoState $keyPath
            Ensure-LenovoService
            [LenovoBatteryNative]::Probe()

            try {
                Write-LenovoConfig $keyPath $Start $Stop $true
                [LenovoBatteryNative]::Apply($Start, $Stop)
            }
            catch {
                $message = $_.Exception.Message
                try {
                    Write-LenovoConfig $keyPath $old.Start $old.Stop $old.Enabled
                    if ($old.Enabled) { [LenovoBatteryNative]::Apply($old.Start, $old.Stop) }
                    else { [LenovoBatteryNative]::Release() }
                }
                catch { }
                throw ($Text.W_LenovoApplyFailed + $message)
            }

            $now = Read-LenovoState $keyPath
            if (-not $now.Enabled -or $now.Start -ne $Start -or $now.Stop -ne $Stop) {
                throw (($Text.W_LenovoNotConfirmed -f $now.Start, $now.Stop, $now.Enabled))
            }
            return (New-LenovoActionState $now)
        }
        'Reset' {
            $old = Read-LenovoState $keyPath
            Ensure-LenovoService
            [LenovoBatteryNative]::Probe()

            try {
                Write-LenovoConfig $keyPath $old.Start $old.Stop $false
                [LenovoBatteryNative]::Release()
            }
            catch {
                $message = $_.Exception.Message
                try {
                    Write-LenovoConfig $keyPath $old.Start $old.Stop $old.Enabled
                    if ($old.Enabled) { [LenovoBatteryNative]::Apply($old.Start, $old.Stop) }
                    else { [LenovoBatteryNative]::Release() }
                }
                catch { }
                throw ($Text.W_LenovoResetFailed + $message)
            }

            $now = Read-LenovoState $keyPath
            if ($now.Enabled) {
                throw $Text.W_LenovoResetStillOn
            }
            return (New-LenovoActionState $now)
        }
        default {
            throw ($Text.W_UnknownAction -f $Action)
        }
    }
}
catch {
    [pscustomobject]@{
        Success = $false
        Mode = $null
        ModeLabel = $null
        Start = $null
        Stop = $null
        LimitActive = $false
        Error = $_.Exception.Message
    }
}
'@

$script:BackendActionScripts = @{
    Dell = $script:DellActionScriptText
    ASUS = $script:AsusActionScriptText
    Huawei = $script:HuaweiActionScriptText
    Lenovo = $script:LenovoActionScriptText
}

$script:Form = $null
$script:WorkerRunspace = $null
$script:PendingPs = $null
$script:PendingHandle = $null
$script:PendingKind = $null
$script:Busy = $false
$script:Loaded = $false
$script:Supported = $false
$script:BackendId = $null
$script:State = $null
$script:SupportsStart = $false
$script:SupportsRead = $false
$script:Experimental = $false
$script:Closing = $false
$script:InternalUpdate = $false
$script:TopMostTimer = $null
$script:StartCaption = $null
$script:StopCaption = $null
$script:StartPercent = $null
$script:StopPercent = $null
$script:NoteLabel = $null
$script:SubtitleLabel = $null
$script:BtnLanguage = $null

function Set-Status([string]$Message, $Color = $script:ColorMuted) {
    if ($script:StatusLabel) {
        $script:StatusLabel.ForeColor = $Color
        $script:StatusLabel.Text = $Message
    }
}

function Update-ButtonsEnabled {
    $ready = (-not $script:Busy)
    $canAct = ($ready -and $script:Supported)
    if ($script:BtnApply) {
        $script:BtnApply.Enabled = $canAct
        $script:BtnReset.Enabled = $canAct
        $script:BtnRefresh.Enabled = $ready
        if ($canAct) {
            $script:BtnApply.BackColor = $script:ColorGreen
            $script:BtnApply.ForeColor = [System.Drawing.Color]::White
            $script:BtnApply.FlatAppearance.MouseOverBackColor = $script:ColorGreenHover
            $script:BtnReset.BackColor = $script:ColorButtonSecondary
            $script:BtnReset.ForeColor = $script:ColorText
            $script:BtnReset.FlatAppearance.MouseOverBackColor = $script:ColorButtonSecondaryHover
        }
        else {
            $script:BtnApply.BackColor = $script:ColorButtonSecondary
            $script:BtnApply.ForeColor = $script:ColorMuted
            $script:BtnApply.FlatAppearance.MouseOverBackColor = $script:ColorButtonSecondary
            $script:BtnReset.BackColor = $script:ColorButtonSecondary
            $script:BtnReset.ForeColor = $script:ColorMuted
            $script:BtnReset.FlatAppearance.MouseOverBackColor = $script:ColorButtonSecondary
        }
    }
    if ($script:GroupThresholds) {
        $script:GroupThresholds.Enabled = $canAct
    }
    if ($script:StartNum) {
        $script:StartNum.Enabled = ($canAct -and $script:SupportsStart)
        if ($script:StartCaption) { $script:StartCaption.Enabled = ($canAct -and $script:SupportsStart) }
        if ($script:StartPercent) { $script:StartPercent.Enabled = ($canAct -and $script:SupportsStart) }
    }
    if ($script:StopNum) {
        $script:StopNum.Enabled = $canAct
        if ($script:StopCaption) { $script:StopCaption.Enabled = $canAct }
        if ($script:StopPercent) { $script:StopPercent.Enabled = $canAct }
    }
}

function Set-BusyState([bool]$Busy, [string]$Message, $Color = $script:ColorMuted) {
    $script:Busy = $Busy
    if ($Message) { Set-Status $Message $Color }
    if ($script:ProgressBar) { $script:ProgressBar.Visible = $Busy }
    Update-ButtonsEnabled
    if ($script:Form) {
        $script:Form.UseWaitCursor = $Busy
    }
}

function Initialize-BiosWorker {
    if ($script:WorkerRunspace) { return }
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.Open()
    $script:WorkerRunspace = $runspace
}

function Start-WorkerOperation([string]$Kind, [string]$ScriptText, [object[]]$Arguments = @()) {
    if ($script:PendingPs) { return $false }
    try {
        Initialize-BiosWorker
    }
    catch {
        throw $_.Exception.Message
    }
    $ps = [powershell]::Create()
    $ps.Runspace = $script:WorkerRunspace
    [void]$ps.AddScript($ScriptText)
    foreach ($argument in $Arguments) {
        [void]$ps.AddArgument($argument)
    }
    try {
        $handle = $ps.BeginInvoke()
    }
    catch {
        $ps.Dispose()
        throw $_.Exception.Message
    }
    $script:PendingPs = $ps
    $script:PendingHandle = $handle
    $script:PendingKind = $Kind
    if ($script:PollTimer) { $script:PollTimer.Start() }
    return $true
}

function Read-WorkerResult($PowerShell, $Handle) {
    $raw = $PowerShell.EndInvoke($Handle)
    $result = $raw | Where-Object { $null -ne $_ -and $_.PSObject.Properties['Success'] } | Select-Object -Last 1
    return $result
}

function Merge-ActionState($Result) {
    if (-not $script:State) { return }
    foreach ($name in @('Mode', 'ModeLabel', 'Start', 'Stop', 'LimitActive')) {
        if ($Result.PSObject.Properties[$name]) {
            $script:State.$name = $Result.$name
        }
    }
}

function Update-DeviceLabels {
    if (-not $script:State) { return }
    if ($script:SubtitleLabel) {
        $device = (([string]$script:State.Vendor) + ' ' + ([string]$script:State.Model)).Trim()
        $support = [string]$script:State.SupportLabel
        if ($device -and $support) { $script:SubtitleLabel.Text = $device + '  •  ' + $support }
        elseif ($device) { $script:SubtitleLabel.Text = $device }
        else { $script:SubtitleLabel.Text = $support }
    }
    if ($script:ModeLabel) {
        $label = [string]$script:State.ModeLabel
        if (-not $label) { $label = '—' }
        $script:ModeLabel.Text = $script:T.ModePrefix + $label
    }
    if ($script:NoteLabel) {
        $script:NoteLabel.Text = [string]$script:State.Note
    }
}

function Set-ThresholdLayout([bool]$ShowStart) {
    if (-not $script:StartCaption) { return }
    $script:StartCaption.Visible = $ShowStart
    $script:StartNum.Visible = $ShowStart
    $script:StartPercent.Visible = $ShowStart
    if ($ShowStart) {
        $script:StartCaption.Location = New-Object System.Drawing.Point(16, 29)
        $script:StartNum.Location = New-Object System.Drawing.Point(416, 26)
        $script:StartPercent.Location = New-Object System.Drawing.Point(478, 30)
        $script:StopCaption.Location = New-Object System.Drawing.Point(16, 63)
        $script:StopNum.Location = New-Object System.Drawing.Point(416, 60)
        $script:StopPercent.Location = New-Object System.Drawing.Point(478, 64)
    }
    else {
        $script:StopCaption.Location = New-Object System.Drawing.Point(16, 43)
        $script:StopNum.Location = New-Object System.Drawing.Point(416, 40)
        $script:StopPercent.Location = New-Object System.Drawing.Point(478, 44)
    }
}

function Update-ThresholdControlsFromState {
    if (-not $script:State) { return }
    $script:InternalUpdate = $true
    try {
        $minStart = [int]$script:State.MinStart
        $maxStart = [int]$script:State.MaxStart
        $minStop = [int]$script:State.MinStop
        $maxStop = [int]$script:State.MaxStop
        $minGap = [int]$script:State.MinGap

        $start = $null
        $stop = $null
        if ($script:State.PSObject.Properties['Start'] -and $null -ne $script:State.Start) { $start = [int]$script:State.Start }
        if ($script:State.PSObject.Properties['Stop'] -and $null -ne $script:State.Stop) { $stop = [int]$script:State.Stop }

        $curStart = [int]$script:StartNum.Value
        $curStop = [int]$script:StopNum.Value
        if ($start -ne $null) { $curStart = $start }
        if ($stop -ne $null) { $curStop = $stop }

        if ($curStart -lt $minStart) { $curStart = $minStart }
        if ($curStart -gt $maxStart) { $curStart = $maxStart }
        if ($curStop -lt $minStop) { $curStop = $minStop }
        if ($curStop -gt $maxStop) { $curStop = $maxStop }

        if ($script:SupportsStart -and (($curStop - $curStart) -lt $minGap)) {
            $curStop = [Math]::Min($maxStop, $curStart + $minGap)
            if (($curStop - $curStart) -lt $minGap) {
                $curStart = [Math]::Max($minStart, $curStop - $minGap)
            }
        }

        $script:StartNum.Minimum = $minStart
        $script:StartNum.Maximum = $maxStart
        $script:StartNum.Value = $curStart
        $script:StopNum.Minimum = $minStop
        $script:StopNum.Maximum = $maxStop
        if ($script:SupportsStart) {
            $minAllowedStop = [Math]::Min($maxStop, [Math]::Max($minStop, $curStart + $minGap))
            $script:StopNum.Minimum = $minAllowedStop
        }
        $script:StopNum.Value = $curStop
    }
    finally {
        $script:InternalUpdate = $false
    }
}

function Update-FromState {
    if (-not $script:State) { return }
    Update-DeviceLabels
    $showStart = ($script:SupportsStart -or (-not $script:Supported))
    Set-ThresholdLayout $showStart
    if ($script:GroupThresholds) {
        if ($script:Supported -and -not $script:SupportsStart) { $script:GroupThresholds.Text = $script:T.GroupThreshold }
        else { $script:GroupThresholds.Text = $script:T.GroupThresholds }
    }
    Update-ThresholdControlsFromState
    Update-PowerInfo
    Update-ButtonsEnabled
}

function Update-PowerInfo {
    if (-not $script:Form -or $script:Closing) { return }
    try {
        $percent = -1
        try {
            $battery = Get-CimInstance -ClassName Win32_Battery -ErrorAction Stop | Select-Object -First 1
            if ($battery -and $null -ne $battery.EstimatedChargeRemaining) {
                $percent = [int]$battery.EstimatedChargeRemaining
            }
        }
        catch { }

        $power = [System.Windows.Forms.SystemInformation]::PowerStatus
        if ($percent -lt 0) {
            $p = [double]$power.BatteryLifePercent
            if ($p -ge 0 -and $p -le 1) { $percent = [int][Math]::Round($p * 100) }
        }
        if ($script:BatteryPercentLabel) {
            if ($percent -ge 0) { $script:BatteryPercentLabel.Text = ("{0}%" -f $percent) }
            else { $script:BatteryPercentLabel.Text = '—%' }
        }
        if ($script:PowerLabel) {
            $chargeFlags = [int]$power.BatteryChargeStatus
            $charging = (($chargeFlags -band [int][System.Windows.Forms.BatteryChargeStatus]::Charging) -ne 0)
            $limitActive = $false
            $limitStop = $null
            if ($script:State) {
                $limitActive = [bool]$script:State.LimitActive
                if ($script:State.PSObject.Properties['Stop'] -and $null -ne $script:State.Stop) {
                    $limitStop = [int]$script:State.Stop
                }
            }
            if ($power.PowerLineStatus -eq [System.Windows.Forms.PowerLineStatus]::Online) {
                if ($charging) {
                    $script:PowerLabel.Text = $script:T.PowerOnlineCharging
                }
                elseif ($limitActive -and $percent -ge 0 -and $limitStop -ne $null -and [Math]::Abs($percent - $limitStop) -le 2) {
                    $script:PowerLabel.Text = $script:T.PowerLimitStopped
                }
                elseif ($percent -ge 99) {
                    $script:PowerLabel.Text = $script:T.PowerCharged
                }
                else {
                    $script:PowerLabel.Text = $script:T.PowerOnline
                }
            }
            elseif ($power.PowerLineStatus -eq [System.Windows.Forms.PowerLineStatus]::Offline) {
                $script:PowerLabel.Text = $script:T.PowerBattery
            }
            else {
                $script:PowerLabel.Text = $script:T.PowerUnknown
            }
        }
    }
    catch { }
}

function Start-InitialLoad {
    $script:Loaded = $false
    $script:Supported = $false
    $script:SupportsStart = $false
    $script:SupportsRead = $false
    $script:Experimental = $false
    $script:BackendId = $null
    $script:State = $null
    if ($script:SubtitleLabel) { $script:SubtitleLabel.Text = $script:T.InitialSubtitle }
    if ($script:ModeLabel) { $script:ModeLabel.Text = ($script:T.ModePrefix + $script:T.Loading) }
    if ($script:NoteLabel) { $script:NoteLabel.Text = '' }
    $script:BtnRefresh.Text = $script:T.BtnRefresh
    Set-BusyState $true $script:T.StatusInitBusy $script:ColorMuted
    try {
        $started = Start-WorkerOperation -Kind 'Init' -ScriptText $script:InitScriptText -Arguments @($script:ModulePath, $script:T)
        if (-not $started) {
            Set-BusyState $false $script:T.StatusBusy $script:ColorWarning
        }
    }
    catch {
        Set-BusyState $false ($script:T.StatusStartInitError + $_.Exception.Message) $script:ColorError
        Write-AppLog ('Start init error: ' + $_.Exception.Message)
    }
}

function Start-Refresh {
    if ($script:Busy) { return }
    if (-not $script:Loaded -or -not $script:Supported) {
        Start-InitialLoad
        return
    }
    if (-not $script:SupportsRead) {
        Update-PowerInfo
        Set-Status $script:T.StatusNoRead $script:ColorMuted
        return
    }
    $scriptText = $script:BackendActionScripts[$script:BackendId]
    if (-not $scriptText) {
        Set-Status $script:T.StatusNoRefreshHandler $script:ColorError
        return
    }
    Set-BusyState $true $script:T.StatusRefreshing $script:ColorMuted
    try {
        [void](Start-WorkerOperation -Kind 'Status' -ScriptText $scriptText -Arguments @('Status', 0, 0, $script:T))
    }
    catch {
        Set-BusyState $false ($script:T.StatusRefreshStartError + $_.Exception.Message) $script:ColorError
        Write-AppLog ('Start status error: ' + $_.Exception.Message)
    }
}

function Start-Apply {
    if ($script:Busy -or -not $script:Supported) { return }
    $scriptText = $script:BackendActionScripts[$script:BackendId]
    if (-not $scriptText) {
        Set-Status $script:T.StatusNoApplyHandler $script:ColorError
        return
    }
    $start = [int]$script:StartNum.Value
    $stop = [int]$script:StopNum.Value
    if ($script:SupportsStart) {
        $minGap = 5
        if ($script:State -and $script:State.PSObject.Properties['MinGap']) { $minGap = [int]$script:State.MinGap }
        if (($stop - $start) -lt $minGap) {
            Set-Status ($script:T.StatusMinGap -f $minGap) $script:ColorError
            return
        }
        $message = $script:T.StatusApplyingBoth -f $start, $stop
    }
    else {
        $message = $script:T.StatusApplyingStop -f $stop
    }
    Set-BusyState $true $message $script:ColorMuted
    try {
        [void](Start-WorkerOperation -Kind 'Apply' -ScriptText $scriptText -Arguments @('Apply', $start, $stop, $script:T))
    }
    catch {
        Set-BusyState $false ($script:T.StatusApplyStartError + $_.Exception.Message) $script:ColorError
        Write-AppLog ('Start apply error: ' + $_.Exception.Message)
    }
}

function Start-ResetLimit {
    if ($script:Busy -or -not $script:Supported) { return }
    $scriptText = $script:BackendActionScripts[$script:BackendId]
    if (-not $scriptText) {
        Set-Status $script:T.StatusNoResetHandler $script:ColorError
        return
    }
    Set-BusyState $true $script:T.StatusResetting $script:ColorMuted
    try {
        [void](Start-WorkerOperation -Kind 'Reset' -ScriptText $scriptText -Arguments @('Reset', 0, 0, $script:T))
    }
    catch {
        Set-BusyState $false ($script:T.StatusResetStartError + $_.Exception.Message) $script:ColorError
        Write-AppLog ('Start reset error: ' + $_.Exception.Message)
    }
}

function Complete-WorkerOperation {
    if (-not $script:PendingPs) { return }
    if (-not $script:PendingHandle.IsCompleted) { return }

    $ps = $script:PendingPs
    $handle = $script:PendingHandle
    $kind = $script:PendingKind
    $result = $null
    $errorText = $null

    try {
        $result = Read-WorkerResult $ps $handle
        if (-not $result) {
            if ($ps.Streams.Error.Count -gt 0) {
                $errorText = (($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join ' ')
            }
            else {
                $errorText = $script:T.StatusNoResult
            }
        }
        elseif (-not $result.Success) {
            $errorText = [string]$result.Error
        }
    }
    catch {
        $errorText = $_.Exception.Message
    }
    finally {
        try { $ps.Dispose() } catch { }
        $script:PendingPs = $null
        $script:PendingHandle = $null
        $script:PendingKind = $null
        if ($script:PollTimer) { $script:PollTimer.Stop() }
    }

    try {
        switch ($kind) {
            'Init' {
                if ($errorText) {
                    $script:Loaded = $false
                    $script:Supported = $false
                    $script:BtnRefresh.Text = $script:T.BtnRetry
                    Set-BusyState $false ($script:T.StatusInitError + $errorText) $script:ColorError
                    Write-AppLog ('Init error: ' + $errorText)
                    [void][System.Windows.Forms.MessageBox]::Show(
                        $script:Form,
                        ($script:T.InitErrorHead + "`n`n" + $errorText + $script:T.InitErrorTail),
                        $script:AppTitle,
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Error
                    )
                }
                else {
                    $script:State = $result
                    $script:Loaded = $true
                    $script:Supported = [bool]$result.Supported
                    $script:BackendId = [string]$result.Backend
                    $script:SupportsStart = [bool]$result.SupportsStart
                    $script:SupportsRead = [bool]$result.SupportsRead
                    $script:Experimental = [bool]$result.Experimental
                    Update-FromState
                    if ($script:Supported) {
                        $script:BtnRefresh.Text = $script:T.BtnRefresh
                        $device = (([string]$result.Vendor) + ' ' + ([string]$result.Model)).Trim()
                        if ($script:Experimental) {
                            Set-BusyState $false ($script:T.StatusConnectedExperimental -f $device) $script:ColorWarning
                        }
                        else {
                            Set-BusyState $false $script:T.StatusReadyBios $script:ColorMuted
                        }
                    }
                    else {
                        $script:BtnRefresh.Text = $script:T.BtnCheck
                        $reason = [string]$result.UnsupportedReason
                        if (-not $reason) { $reason = $script:T.StatusUnsupportedFallback }
                        Set-BusyState $false $reason $script:ColorWarning
                    }
                    Write-AppLog ("Init ok: supported=$($script:Supported) backend=$($script:BackendId) vendor=$($result.Vendor) model=$($result.Model) mode=$($result.ModeLabel)")
                }
            }
            'Status' {
                if ($errorText) {
                    Set-BusyState $false ($script:T.StatusRefreshError + $errorText) $script:ColorError
                    Write-AppLog ('Status error: ' + $errorText)
                }
                else {
                    Merge-ActionState $result
                    Update-FromState
                    Set-BusyState $false $script:T.StatusDataRefreshed $script:ColorMuted
                    Write-AppLog 'Status ok'
                }
            }
            'Apply' {
                if ($errorText) {
                    Set-BusyState $false ($script:T.StatusApplyError + $errorText) $script:ColorError
                    Write-AppLog ('Apply error: ' + $errorText)
                    [void][System.Windows.Forms.MessageBox]::Show(
                        $script:Form,
                        ($script:T.ApplyErrorHead + "`n`n" + $errorText),
                        $script:AppTitle,
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Error
                    )
                }
                else {
                    Merge-ActionState $result
                    Update-FromState
                    $stopValue = $script:State.Stop
                    if ($script:SupportsRead -and $script:SupportsStart) {
                        $message = $script:T.StatusApplySuccessBoth -f $stopValue, $script:State.Start
                        Set-BusyState $false $message $script:ColorGreen
                    }
                    elseif ($script:SupportsRead) {
                        $message = $script:T.StatusApplySuccessStop -f $stopValue
                        Set-BusyState $false $message $script:ColorGreen
                    }
                    else {
                        $message = $script:T.StatusApplyCommandSent -f $stopValue
                        Set-BusyState $false $message $script:ColorWarning
                    }
                    Write-AppLog ("Apply ok: start=$($script:State.Start) stop=$($script:State.Stop)")
                }
            }
            'Reset' {
                if ($errorText) {
                    Set-BusyState $false ($script:T.StatusResetError + $errorText) $script:ColorError
                    Write-AppLog ('Reset error: ' + $errorText)
                    [void][System.Windows.Forms.MessageBox]::Show(
                        $script:Form,
                        ($script:T.ResetErrorHead + "`n`n" + $errorText),
                        $script:AppTitle,
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Error
                    )
                }
                else {
                    Merge-ActionState $result
                    Update-FromState
                    if ($script:SupportsRead) {
                        Set-BusyState $false $script:T.StatusResetSuccess $script:ColorMuted
                    }
                    else {
                        Set-BusyState $false $script:T.StatusResetCommandSent $script:ColorMuted
                    }
                    Write-AppLog 'Reset ok'
                }
            }
        }
    }
    catch {
        Set-BusyState $false ($script:T.StatusInternalError + $_.Exception.Message) $script:ColorError
        Write-AppLog ('UI completion error: ' + $_.Exception.Message)
    }
}

function Show-SupportDialog {
    param($Owner)

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = $script:T.SupportTitle
    $dialog.ClientSize = New-Object System.Drawing.Size(420, 238)
    $dialog.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterParent
    $dialog.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.BackColor = $script:ColorBackground
    $dialog.Font = $script:FontRegular
    $dialog.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::None
    if ($script:Form -and $script:Form.Icon) { $dialog.Icon = $script:Form.Icon }

    $header = New-Object System.Windows.Forms.Panel
    $header.Dock = [System.Windows.Forms.DockStyle]::Top
    $header.Height = 62
    $header.BackColor = $script:ColorHeader
    $dialog.Controls.Add($header)

    $headerTitle = New-Object System.Windows.Forms.Label
    $headerTitle.Text = $script:T.SupportTitle
    $headerTitle.AutoSize = $true
    $headerTitle.Location = New-Object System.Drawing.Point(24, 16)
    $headerTitle.Font = $script:FontDialogTitle
    $headerTitle.ForeColor = [System.Drawing.Color]::White
    $headerTitle.BackColor = [System.Drawing.Color]::Transparent
    $headerTitle.UseMnemonic = $false
    $header.Controls.Add($headerTitle)

    $intro = New-Object System.Windows.Forms.Label
    $intro.Text = $script:T.SupportIntro
    $intro.AutoSize = $false
    $intro.Location = New-Object System.Drawing.Point(24, 82)
    $intro.Size = New-Object System.Drawing.Size(372, 86)
    $intro.Font = $script:FontRegular
    $intro.ForeColor = $script:ColorText
    $intro.BackColor = [System.Drawing.Color]::Transparent
    $intro.UseMnemonic = $false
    $dialog.Controls.Add($intro)

    $supportButton = New-Object System.Windows.Forms.Button
    $supportButton.Text = $script:T.SupportGitHubButton
    $supportButton.Location = New-Object System.Drawing.Point(24, 182)
    $supportButton.Size = New-Object System.Drawing.Size(196, 34)
    $supportButton.Font = $script:FontButton
    $supportButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $supportButton.FlatAppearance.BorderSize = 0
    $supportButton.FlatAppearance.MouseOverBackColor = $script:ColorGreenHover
    $supportButton.BackColor = $script:ColorGreen
    $supportButton.ForeColor = [System.Drawing.Color]::White
    $supportButton.UseVisualStyleBackColor = $false
    $supportButton.Cursor = [System.Windows.Forms.Cursors]::Hand
    $dialog.Controls.Add($supportButton)

    $closeButton = New-Object System.Windows.Forms.Button
    $closeButton.Text = $script:T.SupportClose
    $closeButton.Location = New-Object System.Drawing.Point(300, 182)
    $closeButton.Size = New-Object System.Drawing.Size(96, 34)
    $closeButton.Font = $script:FontButtonRegular
    $closeButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $closeButton.FlatAppearance.BorderSize = 0
    $closeButton.FlatAppearance.MouseOverBackColor = $script:ColorButtonSecondaryHover
    $closeButton.BackColor = $script:ColorButtonSecondary
    $closeButton.ForeColor = $script:ColorText
    $closeButton.UseVisualStyleBackColor = $false
    $closeButton.Cursor = [System.Windows.Forms.Cursors]::Hand
    $dialog.Controls.Add($closeButton)
    $dialog.CancelButton = $closeButton

    $supportButton.Add_Click({
        param($sender, $eventArgs)
        try {
            Start-Process -FilePath $script:SupportUrl | Out-Null
        }
        catch {
            [void][System.Windows.Forms.MessageBox]::Show(
                $sender.FindForm(),
                ($script:T.SupportGitHubError + $_.Exception.Message),
                $script:AppTitle,
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            )
        }
    })

    $closeButton.Add_Click({
        param($sender, $eventArgs)
        $sender.FindForm().Close()
    })

    try {
        if ($Owner) { [void]$dialog.ShowDialog($Owner) }
        else { [void]$dialog.ShowDialog() }
    }
    finally {
        try { $dialog.Dispose() } catch { }
    }
}

function Show-AboutDialog {
    param($Owner)

    $about = New-Object System.Windows.Forms.Form
    $about.Text = $script:T.AboutTitle
    $about.ClientSize = New-Object System.Drawing.Size(500, 354)
    $about.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterParent
    $about.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $about.MaximizeBox = $false
    $about.MinimizeBox = $false
    $about.ShowInTaskbar = $false
    $about.BackColor = $script:ColorBackground
    $about.Font = $script:FontRegular
    $about.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::None
    if ($script:Form -and $script:Form.Icon) { $about.Icon = $script:Form.Icon }

    $header = New-Object System.Windows.Forms.Panel
    $header.Dock = [System.Windows.Forms.DockStyle]::Top
    $header.Height = 84
    $header.BackColor = $script:ColorHeader
    $about.Controls.Add($header)

    $aboutIconImage = $null
    $titleX = 24
    if ($script:Form -and $script:Form.Icon) {
        try {
            $aboutIconImage = $script:Form.Icon.ToBitmap()
            $iconBox = New-Object System.Windows.Forms.PictureBox
            $iconBox.Location = New-Object System.Drawing.Point(20, 18)
            $iconBox.Size = New-Object System.Drawing.Size(48, 48)
            $iconBox.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
            $iconBox.Image = $aboutIconImage
            $iconBox.BackColor = [System.Drawing.Color]::Transparent
            $header.Controls.Add($iconBox)
            $titleX = 84
        }
        catch {
            if ($aboutIconImage) { $aboutIconImage.Dispose() }
            $aboutIconImage = $null
            $titleX = 24
        }
    }

    $title = New-Object System.Windows.Forms.Label
    $title.Text = $script:T.AppTitle
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point($titleX, 15)
    $title.Font = $script:FontDialogTitle
    $title.ForeColor = [System.Drawing.Color]::White
    $title.BackColor = [System.Drawing.Color]::Transparent
    $title.UseMnemonic = $false
    $header.Controls.Add($title)

    $subtitle = New-Object System.Windows.Forms.Label
    $subtitle.Text = $script:T.AboutSubtitle -f $script:AppVersion
    $subtitle.AutoSize = $true
    $subtitle.Location = New-Object System.Drawing.Point(($titleX + 2), 47)
    $subtitle.Font = $script:FontSubtitle
    $subtitle.ForeColor = $script:ColorHeaderSub
    $subtitle.BackColor = [System.Drawing.Color]::Transparent
    $subtitle.UseMnemonic = $false
    $header.Controls.Add($subtitle)

    $description = New-Object System.Windows.Forms.Label
    $description.Text = $script:T.AboutDescription
    $description.AutoSize = $false
    $description.Location = New-Object System.Drawing.Point(24, 102)
    $description.Size = New-Object System.Drawing.Size(452, 64)
    $description.Font = $script:FontRegular
    $description.ForeColor = $script:ColorText
    $description.BackColor = [System.Drawing.Color]::Transparent
    $description.UseMnemonic = $false
    $about.Controls.Add($description)

    $description2 = New-Object System.Windows.Forms.Label
    $description2.Text = $script:T.AboutDescription2
    $description2.AutoSize = $false
    $description2.Location = New-Object System.Drawing.Point(24, 168)
    $description2.Size = New-Object System.Drawing.Size(452, 64)
    $description2.Font = $script:FontRegular
    $description2.ForeColor = $script:ColorMuted
    $description2.BackColor = [System.Drawing.Color]::Transparent
    $description2.UseMnemonic = $false
    $about.Controls.Add($description2)

    $supportNote = New-Object System.Windows.Forms.Label
    $supportNote.Text = $script:T.AboutSupportNote
    $supportNote.AutoSize = $false
    $supportNote.Location = New-Object System.Drawing.Point(24, 240)
    $supportNote.Size = New-Object System.Drawing.Size(452, 22)
    $supportNote.Font = $script:FontRegular
    $supportNote.ForeColor = $script:ColorText
    $supportNote.BackColor = [System.Drawing.Color]::Transparent
    $supportNote.UseMnemonic = $false
    $about.Controls.Add($supportNote)

    $supportButton = New-Object System.Windows.Forms.Button
    $supportButton.Text = $script:T.AboutSupportButton
    $supportButton.Location = New-Object System.Drawing.Point(24, 300)
    $supportButton.Size = New-Object System.Drawing.Size(190, 38)
    $supportButton.Font = $script:FontButton
    $supportButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $supportButton.FlatAppearance.BorderSize = 0
    $supportButton.FlatAppearance.MouseOverBackColor = $script:ColorGreenHover
    $supportButton.BackColor = $script:ColorGreen
    $supportButton.ForeColor = [System.Drawing.Color]::White
    $supportButton.UseVisualStyleBackColor = $false
    $supportButton.Cursor = [System.Windows.Forms.Cursors]::Hand
    $about.Controls.Add($supportButton)

    $closeButton = New-Object System.Windows.Forms.Button
    $closeButton.Text = $script:T.AboutClose
    $closeButton.Location = New-Object System.Drawing.Point(380, 300)
    $closeButton.Size = New-Object System.Drawing.Size(96, 38)
    $closeButton.Font = $script:FontButtonRegular
    $closeButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $closeButton.FlatAppearance.BorderSize = 0
    $closeButton.FlatAppearance.MouseOverBackColor = $script:ColorButtonSecondaryHover
    $closeButton.BackColor = $script:ColorButtonSecondary
    $closeButton.ForeColor = $script:ColorText
    $closeButton.UseVisualStyleBackColor = $false
    $closeButton.Cursor = [System.Windows.Forms.Cursors]::Hand
    $about.Controls.Add($closeButton)
    $about.CancelButton = $closeButton

    $supportButton.Add_Click({
        param($sender, $eventArgs)
        try {
            Show-SupportDialog -Owner $sender.FindForm()
        }
        catch {
            [void][System.Windows.Forms.MessageBox]::Show(
                $sender.FindForm(),
                ($script:T.SupportOpenError + $_.Exception.Message),
                $script:T.AboutTitle,
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            )
        }
    })

    $closeButton.Add_Click({
        param($sender, $eventArgs)
        $sender.FindForm().Close()
    })

    try {
        if ($Owner) { [void]$about.ShowDialog($Owner) }
        else { [void]$about.ShowDialog() }
    }
    finally {
        try { $about.Dispose() } catch { }
        if ($aboutIconImage) { try { $aboutIconImage.Dispose() } catch { } }
    }
}

# ---------------- UI construction ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = $script:AppTitle
$form.ClientSize = New-Object System.Drawing.Size(544, 456)
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedSingle
$form.MaximizeBox = $false
$form.MinimizeBox = $true
$form.BackColor = $script:ColorBackground
$form.Font = $script:FontRegular
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::None
if (Test-Path -LiteralPath $script:IconPath) {
    try { $form.Icon = New-Object System.Drawing.Icon($script:IconPath) } catch { }
}

$header = New-Object System.Windows.Forms.Panel
$header.Dock = [System.Windows.Forms.DockStyle]::Top
$header.Height = 84
$header.BackColor = $script:ColorHeader
$form.Controls.Add($header)

$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Text = $script:T.HeaderTitle
$titleLabel.AutoSize = $true
$titleLabel.Location = New-Object System.Drawing.Point(24, 15)
$titleLabel.Font = $script:FontTitle
$titleLabel.ForeColor = [System.Drawing.Color]::White
$titleLabel.BackColor = [System.Drawing.Color]::Transparent
$titleLabel.UseMnemonic = $false
$header.Controls.Add($titleLabel)

$script:SubtitleLabel = New-Object System.Windows.Forms.Label
$script:SubtitleLabel.Text = $script:T.InitialSubtitle
$script:SubtitleLabel.AutoSize = $false
$script:SubtitleLabel.Location = New-Object System.Drawing.Point(26, 50)
$script:SubtitleLabel.Size = New-Object System.Drawing.Size(496, 20)
$script:SubtitleLabel.Font = $script:FontSubtitle
$script:SubtitleLabel.ForeColor = $script:ColorHeaderSub
$script:SubtitleLabel.BackColor = [System.Drawing.Color]::Transparent
$script:SubtitleLabel.AutoEllipsis = $true
$script:SubtitleLabel.UseMnemonic = $false
$header.Controls.Add($script:SubtitleLabel)

$script:BtnAbout = New-Object System.Windows.Forms.Button
$script:BtnAbout.Text = $script:T.BtnAbout
$script:BtnAbout.Location = New-Object System.Drawing.Point(334, 14)
$script:BtnAbout.Size = New-Object System.Drawing.Size(100, 26)
$script:BtnAbout.Font = $script:FontLink
$script:BtnAbout.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$script:BtnAbout.FlatAppearance.BorderSize = 0
$script:BtnAbout.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml('#2A609E')
$script:BtnAbout.BackColor = [System.Drawing.ColorTranslator]::FromHtml('#1C4B84')
$script:BtnAbout.ForeColor = [System.Drawing.Color]::White
$script:BtnAbout.UseVisualStyleBackColor = $false
$script:BtnAbout.Cursor = [System.Windows.Forms.Cursors]::Hand
$header.Controls.Add($script:BtnAbout)

$script:BtnSupport = New-Object System.Windows.Forms.Button
$script:BtnSupport.Text = $script:T.BtnSupport
$script:BtnSupport.Location = New-Object System.Drawing.Point(440, 14)
$script:BtnSupport.Size = New-Object System.Drawing.Size(92, 26)
$script:BtnSupport.Font = $script:FontLink
$script:BtnSupport.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$script:BtnSupport.FlatAppearance.BorderSize = 0
$script:BtnSupport.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml('#2A609E')
$script:BtnSupport.BackColor = [System.Drawing.ColorTranslator]::FromHtml('#1C4B84')
$script:BtnSupport.ForeColor = [System.Drawing.Color]::White
$script:BtnSupport.UseVisualStyleBackColor = $false
$script:BtnSupport.Cursor = [System.Windows.Forms.Cursors]::Hand
$header.Controls.Add($script:BtnSupport)

$script:BtnLanguage = New-Object System.Windows.Forms.Button
$script:BtnLanguage.Text = $script:T.LangSwitchLabel
$script:BtnLanguage.Location = New-Object System.Drawing.Point(280, 14)
$script:BtnLanguage.Size = New-Object System.Drawing.Size(48, 26)
$script:BtnLanguage.Font = $script:FontLink
$script:BtnLanguage.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$script:BtnLanguage.FlatAppearance.BorderSize = 0
$script:BtnLanguage.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml('#2A609E')
$script:BtnLanguage.BackColor = [System.Drawing.ColorTranslator]::FromHtml('#1C4B84')
$script:BtnLanguage.ForeColor = [System.Drawing.Color]::White
$script:BtnLanguage.UseVisualStyleBackColor = $false
$script:BtnLanguage.Cursor = [System.Windows.Forms.Cursors]::Hand
$header.Controls.Add($script:BtnLanguage)

$card = New-Object System.Windows.Forms.Panel
$card.Location = New-Object System.Drawing.Point(24, 102)
$card.Size = New-Object System.Drawing.Size(496, 90)
$card.BackColor = $script:ColorCard
$card.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$form.Controls.Add($card)

$script:BatteryPercentLabel = New-Object System.Windows.Forms.Label
$script:BatteryPercentLabel.Text = '—%'
$script:BatteryPercentLabel.AutoSize = $true
$script:BatteryPercentLabel.Location = New-Object System.Drawing.Point(16, 10)
$script:BatteryPercentLabel.Font = $script:FontBatteryBig
$script:BatteryPercentLabel.ForeColor = $script:ColorGreenDark
$script:BatteryPercentLabel.BackColor = $script:ColorCard
$script:BatteryPercentLabel.UseMnemonic = $false
$card.Controls.Add($script:BatteryPercentLabel)

$batteryCaption = New-Object System.Windows.Forms.Label
$batteryCaption.Text = $script:T.BatteryCaption
$batteryCaption.AutoSize = $true
$batteryCaption.Location = New-Object System.Drawing.Point(19, 64)
$batteryCaption.Font = $script:FontSmallBold
$batteryCaption.ForeColor = $script:ColorMuted
$batteryCaption.BackColor = $script:ColorCard
$batteryCaption.UseMnemonic = $false
$card.Controls.Add($batteryCaption)

$script:ModeLabel = New-Object System.Windows.Forms.Label
$script:ModeLabel.Text = ($script:T.ModePrefix + $script:T.Loading)
$script:ModeLabel.AutoSize = $false
$script:ModeLabel.Location = New-Object System.Drawing.Point(140, 20)
$script:ModeLabel.Size = New-Object System.Drawing.Size(338, 22)
$script:ModeLabel.Font = $script:FontMode
$script:ModeLabel.ForeColor = $script:ColorText
$script:ModeLabel.BackColor = $script:ColorCard
$script:ModeLabel.AutoEllipsis = $true
$script:ModeLabel.UseMnemonic = $false
$card.Controls.Add($script:ModeLabel)

$script:PowerLabel = New-Object System.Windows.Forms.Label
$script:PowerLabel.Text = $script:T.PowerInitial
$script:PowerLabel.AutoSize = $false
$script:PowerLabel.Location = New-Object System.Drawing.Point(140, 48)
$script:PowerLabel.Size = New-Object System.Drawing.Size(338, 20)
$script:PowerLabel.Font = $script:FontRegular
$script:PowerLabel.ForeColor = $script:ColorMuted
$script:PowerLabel.BackColor = $script:ColorCard
$script:PowerLabel.AutoEllipsis = $true
$script:PowerLabel.UseMnemonic = $false
$card.Controls.Add($script:PowerLabel)

$script:GroupThresholds = New-Object System.Windows.Forms.GroupBox
$script:GroupThresholds.Text = $script:T.GroupThresholds
$script:GroupThresholds.Location = New-Object System.Drawing.Point(24, 206)
$script:GroupThresholds.Size = New-Object System.Drawing.Size(496, 126)
$script:GroupThresholds.Font = $script:FontSection
$script:GroupThresholds.ForeColor = $script:ColorText
$script:GroupThresholds.BackColor = $script:ColorBackground
$form.Controls.Add($script:GroupThresholds)

$script:StartCaption = New-Object System.Windows.Forms.Label
$script:StartCaption.Text = $script:T.StartCaption
$script:StartCaption.AutoSize = $true
$script:StartCaption.Location = New-Object System.Drawing.Point(16, 29)
$script:StartCaption.Font = $script:FontRegular
$script:StartCaption.ForeColor = $script:ColorText
$script:StartCaption.BackColor = [System.Drawing.Color]::Transparent
$script:StartCaption.UseMnemonic = $false
$script:GroupThresholds.Controls.Add($script:StartCaption)

$script:StartNum = New-Object System.Windows.Forms.NumericUpDown
$script:StartNum.Location = New-Object System.Drawing.Point(416, 26)
$script:StartNum.Size = New-Object System.Drawing.Size(58, 26)
$script:StartNum.Minimum = 50
$script:StartNum.Maximum = 95
$script:StartNum.Value = 50
$script:StartNum.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Right
$script:StartNum.Font = $script:FontRegular
$script:GroupThresholds.Controls.Add($script:StartNum)

$script:StartPercent = New-Object System.Windows.Forms.Label
$script:StartPercent.Text = '%'
$script:StartPercent.AutoSize = $true
$script:StartPercent.Location = New-Object System.Drawing.Point(478, 30)
$script:StartPercent.Font = $script:FontRegular
$script:StartPercent.ForeColor = $script:ColorText
$script:StartPercent.BackColor = [System.Drawing.Color]::Transparent
$script:StartPercent.UseMnemonic = $false
$script:GroupThresholds.Controls.Add($script:StartPercent)

$script:StopCaption = New-Object System.Windows.Forms.Label
$script:StopCaption.Text = $script:T.StopCaption
$script:StopCaption.AutoSize = $true
$script:StopCaption.Location = New-Object System.Drawing.Point(16, 63)
$script:StopCaption.Font = $script:FontRegular
$script:StopCaption.ForeColor = $script:ColorText
$script:StopCaption.BackColor = [System.Drawing.Color]::Transparent
$script:StopCaption.UseMnemonic = $false
$script:GroupThresholds.Controls.Add($script:StopCaption)

$script:StopNum = New-Object System.Windows.Forms.NumericUpDown
$script:StopNum.Location = New-Object System.Drawing.Point(416, 60)
$script:StopNum.Size = New-Object System.Drawing.Size(58, 26)
$script:StopNum.Minimum = 55
$script:StopNum.Maximum = 100
$script:StopNum.Value = 80
$script:StopNum.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Right
$script:StopNum.Font = $script:FontRegular
$script:GroupThresholds.Controls.Add($script:StopNum)

$script:StopPercent = New-Object System.Windows.Forms.Label
$script:StopPercent.Text = '%'
$script:StopPercent.AutoSize = $true
$script:StopPercent.Location = New-Object System.Drawing.Point(478, 64)
$script:StopPercent.Font = $script:FontRegular
$script:StopPercent.ForeColor = $script:ColorText
$script:StopPercent.BackColor = [System.Drawing.Color]::Transparent
$script:StopPercent.UseMnemonic = $false
$script:GroupThresholds.Controls.Add($script:StopPercent)

$script:NoteLabel = New-Object System.Windows.Forms.Label
$script:NoteLabel.Text = $script:T.NoteInitial
$script:NoteLabel.AutoSize = $false
$script:NoteLabel.Location = New-Object System.Drawing.Point(16, 92)
$script:NoteLabel.Size = New-Object System.Drawing.Size(462, 20)
$script:NoteLabel.Font = $script:FontSmall
$script:NoteLabel.ForeColor = $script:ColorMuted
$script:NoteLabel.BackColor = [System.Drawing.Color]::Transparent
$script:NoteLabel.UseMnemonic = $false
$script:GroupThresholds.Controls.Add($script:NoteLabel)

$script:BtnApply = New-Object System.Windows.Forms.Button
$script:BtnApply.Text = $script:T.BtnApply
$script:BtnApply.Location = New-Object System.Drawing.Point(24, 344)
$script:BtnApply.Size = New-Object System.Drawing.Size(160, 38)
$script:BtnApply.Font = $script:FontButton
$script:BtnApply.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$script:BtnApply.FlatAppearance.BorderSize = 0
$script:BtnApply.FlatAppearance.MouseOverBackColor = $script:ColorGreenHover
$script:BtnApply.BackColor = $script:ColorGreen
$script:BtnApply.ForeColor = [System.Drawing.Color]::White
$script:BtnApply.UseVisualStyleBackColor = $false
$script:BtnApply.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($script:BtnApply)

$script:BtnReset = New-Object System.Windows.Forms.Button
$script:BtnReset.Text = $script:T.BtnReset
$script:BtnReset.Location = New-Object System.Drawing.Point(194, 344)
$script:BtnReset.Size = New-Object System.Drawing.Size(190, 38)
$script:BtnReset.Font = $script:FontButtonRegular
$script:BtnReset.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$script:BtnReset.FlatAppearance.BorderSize = 0
$script:BtnReset.FlatAppearance.MouseOverBackColor = $script:ColorButtonSecondaryHover
$script:BtnReset.BackColor = $script:ColorButtonSecondary
$script:BtnReset.ForeColor = $script:ColorText
$script:BtnReset.UseVisualStyleBackColor = $false
$script:BtnReset.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($script:BtnReset)

$script:BtnRefresh = New-Object System.Windows.Forms.Button
$script:BtnRefresh.Text = $script:T.BtnRefresh
$script:BtnRefresh.Location = New-Object System.Drawing.Point(394, 344)
$script:BtnRefresh.Size = New-Object System.Drawing.Size(100, 38)
$script:BtnRefresh.Font = $script:FontButtonRegular
$script:BtnRefresh.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$script:BtnRefresh.FlatAppearance.BorderSize = 0
$script:BtnRefresh.FlatAppearance.MouseOverBackColor = $script:ColorButtonSecondaryHover
$script:BtnRefresh.BackColor = $script:ColorButtonSecondary
$script:BtnRefresh.ForeColor = $script:ColorText
$script:BtnRefresh.UseVisualStyleBackColor = $false
$script:BtnRefresh.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($script:BtnRefresh)

$script:ProgressBar = New-Object System.Windows.Forms.ProgressBar
$script:ProgressBar.Location = New-Object System.Drawing.Point(24, 392)
$script:ProgressBar.Size = New-Object System.Drawing.Size(496, 6)
$script:ProgressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Marquee
$script:ProgressBar.MarqueeAnimationSpeed = 30
$script:ProgressBar.Visible = $false
$form.Controls.Add($script:ProgressBar)

$script:StatusLabel = New-Object System.Windows.Forms.Label
$script:StatusLabel.Text = $script:T.StatusPreparing
$script:StatusLabel.AutoSize = $false
$script:StatusLabel.Location = New-Object System.Drawing.Point(24, 402)
$script:StatusLabel.Size = New-Object System.Drawing.Size(496, 42)
$script:StatusLabel.Font = $script:FontRegular
$script:StatusLabel.ForeColor = $script:ColorMuted
$script:StatusLabel.BackColor = [System.Drawing.Color]::Transparent
$script:StatusLabel.UseMnemonic = $false
$form.Controls.Add($script:StatusLabel)

$script:ToolTip = New-Object System.Windows.Forms.ToolTip
$script:ToolTip.SetToolTip($script:StartNum, $script:T.TooltipStart)
$script:ToolTip.SetToolTip($script:StopNum, $script:T.TooltipStop)
$script:ToolTip.SetToolTip($script:BtnAbout, $script:T.TooltipAbout)
$script:ToolTip.SetToolTip($script:BtnSupport, $script:T.TooltipSupport)
$script:ToolTip.SetToolTip($script:BtnLanguage, $script:T.LangSwitchTip)

$script:PollTimer = New-Object System.Windows.Forms.Timer
$script:PollTimer.Interval = 150
$script:PollTimer.Add_Tick({ Complete-WorkerOperation })

$script:PowerTimer = New-Object System.Windows.Forms.Timer
$script:PowerTimer.Interval = 8000
$script:PowerTimer.Add_Tick({
    if (-not $script:Closing) { Update-PowerInfo }
})

$script:StartNum.Add_ValueChanged({
    if ($script:InternalUpdate -or -not $script:Loaded -or -not $script:Supported -or -not $script:SupportsStart) { return }
    if (-not $script:State) { return }
    $minGap = 5
    $maxStop = 100
    $minStop = 55
    if ($script:State.PSObject.Properties['MinGap']) { $minGap = [int]$script:State.MinGap }
    if ($script:State.PSObject.Properties['MaxStop']) { $maxStop = [int]$script:State.MaxStop }
    if ($script:State.PSObject.Properties['MinStop']) { $minStop = [int]$script:State.MinStop }
    $minimum = [Math]::Min($maxStop, [Math]::Max($minStop, [int]$script:StartNum.Value + $minGap))
    if ($script:StopNum.Minimum -ne $minimum) {
        $script:StopNum.Minimum = $minimum
    }
})

$script:BtnApply.Add_Click({
    try { Start-Apply } catch { Set-Status ($script:T.ErrorPrefix + $_.Exception.Message) $script:ColorError }
})

$script:BtnReset.Add_Click({
    try { Start-ResetLimit } catch { Set-Status ($script:T.ErrorPrefix + $_.Exception.Message) $script:ColorError }
})

$script:BtnRefresh.Add_Click({
    try { Start-Refresh } catch { Set-Status ($script:T.ErrorPrefix + $_.Exception.Message) $script:ColorError }
})

$script:BtnAbout.Add_Click({
    try { Show-AboutDialog -Owner $script:Form } catch { Set-Status ($script:T.ErrorPrefix + $_.Exception.Message) $script:ColorError }
})

$script:BtnSupport.Add_Click({
    try { Show-SupportDialog -Owner $script:Form } catch { Set-Status ($script:T.ErrorPrefix + $_.Exception.Message) $script:ColorError }
})

$script:BtnLanguage.Add_Click({
    try { Switch-AppLanguage } catch { Set-Status ($script:T.ErrorPrefix + $_.Exception.Message) $script:ColorError }
})

$script:Form = $form

$form.Add_Shown({
    $script:PowerTimer.Start()
    try {
        $script:Form.TopMost = $true
        $script:Form.Activate()
        $script:TopMostTimer = New-Object System.Windows.Forms.Timer
        $script:TopMostTimer.Interval = 500
        $script:TopMostTimer.Add_Tick({
            $script:Form.TopMost = $false
            $script:TopMostTimer.Stop()
            $script:TopMostTimer.Dispose()
        })
        $script:TopMostTimer.Start()
    }
    catch { }
    Start-InitialLoad
})

$form.Add_FormClosing({
    param($sender, $eventArgs)
    if ($script:PendingKind -in @('Apply', 'Reset')) {
        $eventArgs.Cancel = $true
        Set-Status $script:T.StatusWait $script:ColorWarning
        return
    }
    $script:Closing = $true
    if ($script:PollTimer) { $script:PollTimer.Stop() }
    if ($script:PowerTimer) { $script:PowerTimer.Stop() }
})

$exitCode = 0
try {
    [void]$form.ShowDialog()
}
catch {
    $exitCode = 1
    Write-AppLog ('Unhandled UI error: ' + $_.Exception.Message)
    try {
        [void][System.Windows.Forms.MessageBox]::Show(
            ($script:T.UnhandledErrorHead + "`n`n" + $_.Exception.Message),
            $script:AppTitle,
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
    }
    catch { }
}
finally {
    try { if ($script:PollTimer) { $script:PollTimer.Dispose() } } catch { }
    try { if ($script:PowerTimer) { $script:PowerTimer.Dispose() } } catch { }
    try {
        if ($script:PendingPs) {
            try { $script:PendingPs.Stop() } catch { }
            try { $script:PendingPs.Dispose() } catch { }
        }
    } catch { }
    try { if ($script:WorkerRunspace) { $script:WorkerRunspace.Dispose() } } catch { }
    try { $form.Dispose() } catch { }
    Write-AppLog "Exit: code=$exitCode"
}

exit $exitCode
