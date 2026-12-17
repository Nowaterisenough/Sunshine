# Used by the Windows installer and the local Qt panel. Status is read-only.
[CmdletBinding()]
param(
    [ValidateSet('Status','Install','Repair','Remove')][string]$Action = 'Status',
    [ValidateSet('vdd','gamepad','vmouse','cable','ds5')][string]$Component
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Split-Path -Parent $PSScriptRoot
$tools = Join-Path $root 'tools'
$ds5Root = Join-Path $tools 'sunshine-ds5-component'
$packagePath = Join-Path $tools 'ds5-sidecar-package.json'
$registry = 'HKLM:\SOFTWARE\AlkaidLab\Sunshine\Components'
$env:PATH = "$env:SystemRoot\System32;$env:SystemRoot;$env:SystemRoot\System32\Wbem;$PSHOME"
$env:PSModulePath = "$PSHOME\Modules;$env:ProgramFiles\WindowsPowerShell\Modules"

function Read-Json($Path) {
    Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-Digest($Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-SidecarManifest($Directory) {
    $runtime = Read-Json (Join-Path $Directory 'runtime.json')
    $compat = Read-Json (Join-Path $Directory 'component-compatibility.json')
    if ($runtime.protocol -ne 1 -or $runtime.target -ne 'win-x64-self-contained' -or
        $compat.schema -ne 1 -or !$compat.component_version -or !$compat.usbip.version -or
        $compat.component_version -ne $runtime.component_version -or
        $compat.usbip.policy -ne 'externally-managed-v1' -or $runtime.usbip_policy -ne $compat.usbip.policy -or
        $runtime.usbip_version -ne $compat.usbip.version) { throw 'Incompatible DualSense runtime' }
    return [ordered]@{
        component_version = $compat.component_version
        protocol = $runtime.protocol
        usbip_policy = $compat.usbip.policy
        usbip_version = $compat.usbip.version
        sidecar_file = 'Sunshine.Ds5Sidecar.exe'
        sidecar_sha256 = Get-Digest (Join-Path $Directory 'Sunshine.Ds5Sidecar.exe')
        sha256 = Get-Digest (Join-Path $Directory 'HIDMaestro.Core.dll')
        compatibility_sha256 = Get-Digest (Join-Path $Directory 'component-compatibility.json')
    }
}

function Get-SidecarStatus {
    $directory = Join-Path $ds5Root 'active'
    if (!(Test-Path -LiteralPath $directory)) { return @{state='missing'} }
    try {
        $expected = Get-SidecarManifest $directory
        $actual = Read-Json (Join-Path $directory 'component.json')
        foreach ($key in $expected.Keys) {
            if ($actual.$key -ne $expected[$key]) { return @{state='broken'} }
        }
        $state = 'ready'
        if (Test-Path -LiteralPath $packagePath) {
            $package = Read-Json $packagePath
            if ($package.component_version -ne $actual.component_version -or
                ($actual.sidecar_package_sha256 -and $package.sha256 -ne $actual.sidecar_package_sha256)) { $state = 'update' }
        }
        return @{state=$state; version=$actual.component_version}
    } catch { return @{state='broken'} }
}

function Get-Inventory {
    $items = @{ds5 = Get-SidecarStatus}
    $ids = @{
        vdd = @('Root\ZakoVDD','ZakoVDD')
        gamepad = @('Root\ViGEmBus','Nefarius\ViGEmBus\Gen1','Nefarius\ViGEmBus\Gen2')
        vmouse = @('Root\ZakoVirtualMouse')
        cable = @('VBAudioVACWDM','Root\VBAudioVACWDM')
    }
    try {
        $devices = Get-CimInstance Win32_PnPEntity -Filter 'Present = TRUE' -Property HardwareID,DeviceID,Name,Service,ConfigManagerErrorCode
        $drivers = Get-CimInstance Win32_PnPSignedDriver -Property DeviceID,DriverVersion,DeviceName,DriverProviderName
        foreach ($id in $ids.Keys) {
            $items[$id] = @{state='missing'}
            foreach ($device in $devices) {
                $matching = $false
                foreach ($hw in $device.HardwareID) { if ($hw -in $ids[$id]) { $matching = $true; break } }
                if (!$matching -and !($id -eq 'gamepad' -and $device.Service -eq 'ViGEmBus') -and
                    !($id -eq 'cable' -and $device.Name -eq 'VB-Audio Virtual Cable')) { continue }
                $driver = $drivers | Where-Object DeviceID -eq $device.DeviceID | Select-Object -First 1
                $state = switch ($device.ConfigManagerErrorCode) { 0 { 'ready' } 14 { 'restart' } default { 'broken' } }
                $items[$id] = @{state=$state; version=$driver.DriverVersion}
                if ($state -eq 'ready') { break }
            }
        }
    } catch {
        foreach ($id in $ids.Keys) { $items[$id] = @{state='unknown'} }
    }
    if ([Environment]::OSVersion.Version.Build -lt 22000) { $items.vmouse.state = 'unsupported' }
    return $items
}

function Install-Archive($Name) {
    if ($Name -eq 'ds5') {
        $package = Read-Json $packagePath
        if ($package.schema -ne 1 -or $package.protocol -ne 1 -or $package.target -ne 'win-x64-self-contained' -or
            $package.download_url -notmatch '^https://github\.com/[\w.-]+/[\w.-]+/releases/download/[^/]+/Sunshine\.Ds5Sidecar\.x64\.zip$') {
            throw 'Missing or invalid release manifest'
        }
        $url = $package.download_url
        $digest = $package.sha256
    } else {
        $url = 'https://download.vb-audio.com/Download_CABLE/VBCABLE_Driver_Pack43.zip'
        $digest = '66fd0a4d9f4896ff41632b7e3d53892c085c4561f53e8ae8d0f0bc10eedd1cdd'
    }
    $stage = Join-Path $tools ('.component-' + [guid]::NewGuid().ToString('N'))
    $archive = Join-Path $stage 'download.zip'
    $payload = Join-Path $stage 'payload'
    New-Item -ItemType Directory -Path $stage | Out-Null
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $archive -TimeoutSec 300
        if ((Get-Digest $archive) -ne $digest) { throw 'SHA-256 verification failed' }
        Expand-Archive -LiteralPath $archive -DestinationPath $payload
        if ($Name -eq 'cable') {
            $installer = Join-Path $payload 'VBCABLE_Setup_x64.exe'
            return (Start-Process -FilePath $installer -ArgumentList '/S' -WindowStyle Hidden -PassThru -Wait).ExitCode
        }
        $manifest = Get-SidecarManifest $payload
        if ($manifest.component_version -ne $package.component_version) { throw 'DualSense version mismatch' }
        $manifest.sidecar_package_sha256 = $digest
        [IO.File]::WriteAllText((Join-Path $payload 'component.json'), ($manifest | ConvertTo-Json))
        $active = Join-Path $ds5Root 'active'
        $previous = Join-Path $ds5Root 'previous'
        if (!(Test-Path -LiteralPath $ds5Root)) { New-Item -ItemType Directory -Path $ds5Root | Out-Null }
        if (Test-Path -LiteralPath $previous) { Remove-Item -LiteralPath $previous -Recurse -Force }
        if (Test-Path -LiteralPath $active) { [IO.Directory]::Move($active, $previous) }
        try { [IO.Directory]::Move($payload, $active) }
        catch {
            if (Test-Path -LiteralPath $previous) { [IO.Directory]::Move($previous, $active) }
            throw
        }
        return 0
    } finally { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
}

function Invoke-Component {
    if ($Action -eq 'Remove') {
        switch ($Component) {
            'ds5' {
                foreach ($name in 'active','previous') {
                    $path = Join-Path $ds5Root $name
                    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
                }
                return 0
            }
            'cable' { & "$PSHOME\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PSScriptRoot\uninstall-vsink.ps1" | Out-Host }
            'vmouse' { & "$PSScriptRoot\vmouse\uninstall-vmouse.bat" | Out-Host }
            'gamepad' { & "$PSScriptRoot\uninstall-gamepad.bat" | Out-Host }
            'vdd' { & "$PSScriptRoot\uninstall-vdd.bat" | Out-Host }
        }
    } else {
        switch ($Component) {
            'ds5' { return Install-Archive $Component }
            'cable' { return Install-Archive $Component }
            'vdd' { & "$PSScriptRoot\install-vdd.bat" --preserve-healthy-existing | Out-Host }
            'vmouse' { & "$PSScriptRoot\vmouse\install-vmouse.bat" | Out-Host }
            'gamepad' {
                if ($Action -eq 'Repair') { & "$PSScriptRoot\install-gamepad.bat" force | Out-Host }
                else { & "$PSScriptRoot\install-gamepad.bat" | Out-Host }
            }
        }
    }
    return $LASTEXITCODE
}

if ($Action -eq 'Status') {
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    Get-Inventory | ConvertTo-Json -Depth 4 -Compress
    exit 0
}
if (!$Component -or !([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator')) { exit 5 }
$lock = [Threading.Mutex]::new($false, 'Global\SunshineComponentMaintenance')
try {
    try { $acquired = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired = $true }
    if (!$acquired) { exit 1618 }
    $before = (Get-Inventory)[$Component].state
    if ($before -eq 'unsupported') { exit 50 }
    if ($before -eq 'unknown') { exit 13 }
    if ($Action -eq 'Install' -and $before -eq 'ready') { exit 0 }
    if ($Action -eq 'Remove' -and $before -eq 'missing') { exit 0 }
    $code = Invoke-Component
    if ($code -notin 0,3010) { exit $code }
    if ($code -eq 0) {
        $after = (Get-Inventory)[$Component].state
        if ($after -eq 'restart') { $code = 3010 }
        elseif ($Action -eq 'Remove' -and $after -ne 'missing') { exit 13 }
        elseif ($Action -ne 'Remove' -and $after -ne 'ready') { exit 13 }
    }
    if (!(Test-Path -LiteralPath $registry)) { New-Item -Path $registry | Out-Null }
    Set-ItemProperty -Path $registry -Name $Component -Value ([int]($Action -ne 'Remove')) -Type DWord
    exit $code
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
} finally {
    if ($acquired) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
