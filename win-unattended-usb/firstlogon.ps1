# FirstLogon install script - Windows 10 22H2 / Windows 11. Installs apps via winget (with winget fallback install). Log: C:\setup-log.txt
$log = 'C:\setup-log.txt'
function Log($m){ ('{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) | Add-Content -Path $log -Encoding utf8 }
function Clean($t){ ($t -split "`r?`n" | Where-Object { $_.Trim().Length -gt 3 }) -join "`r`n" }
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
$os = Get-CimInstance Win32_OperatingSystem
Log ("start user=$env:USERNAME os=" + $os.Caption + " build=" + $os.BuildNumber)

# Total wait cap: 15 minutes
$deadline = (Get-Date).AddMinutes(15)
$fallbackAt = (Get-Date).AddMinutes(3)
$fallbackDone = $false

function Find-Winget {
    # refresh PATH from registry in case the App Installer was just registered/installed
    try { $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User') } catch { }
    $c = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $p = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path $p) { return $p }
    return $null
}

function Install-WingetFallback {
    $dir = Join-Path $env:TEMP 'winget'
    Log "fallback: installing winget from Microsoft sources into $dir"
    try { New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop | Out-Null } catch { Log "fallback: cannot create ${dir}: $($_.Exception.Message)"; return }
    $items = @(
        @{ Name = 'VCLibs';  Url = 'https://aka.ms/Microsoft.VCLibs.x64.14.00.Desktop.appx'; File = 'Microsoft.VCLibs.x64.14.00.Desktop.appx' },
        @{ Name = 'UI.Xaml'; Url = 'https://github.com/microsoft/microsoft-ui-xaml/releases/download/v2.8.6/Microsoft.UI.Xaml.2.8.x64.appx'; File = 'Microsoft.UI.Xaml.2.8.x64.appx' },
        @{ Name = 'winget';  Url = 'https://aka.ms/getwinget'; File = 'Microsoft.DesktopAppInstaller.msixbundle' }
    )
    foreach ($i in $items) {
        $dest = Join-Path $dir $i.File
        Log "fallback: download $($i.Name) from $($i.Url)"
        try {
            Invoke-WebRequest -Uri $i.Url -OutFile $dest -UseBasicParsing -ErrorAction Stop
            Log ("fallback: downloaded $($i.File) size=" + (Get-Item $dest).Length)
        } catch { Log "fallback: download $($i.Name) FAILED: $($_.Exception.Message)" }
    }
    foreach ($i in $items) {
        $dest = Join-Path $dir $i.File
        if (-not (Test-Path $dest)) { Log "fallback: skip install of $($i.Name), file missing"; continue }
        Log "fallback: Add-AppxPackage $($i.File)"
        try { Add-AppxPackage -Path $dest -ErrorAction Stop; Log "fallback: installed $($i.Name)" } catch { Log "fallback: install $($i.Name) FAILED: $($_.Exception.Message)" }
    }
}

$ready = $false
$wingetExe = $null
while ((Get-Date) -lt $deadline) {
    $wingetExe = Find-Winget
    if ($wingetExe) {
        try { $v = & $wingetExe --version 2>&1; Log "winget ok ($wingetExe): $v"; $ready = $true; break } catch { Log "winget run error: $_" }
    } else {
        Log 'winget not found, trying Add-AppxPackage -RegisterByFamilyName'
        try { Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe -ErrorAction Stop; Log 'register ok' } catch { Log "register failed: $($_.Exception.Message)" }
        if (-not $fallbackDone -and (Get-Date) -ge $fallbackAt -and -not (Find-Winget)) {
            $fallbackDone = $true
            Log 'winget still missing after 3 minutes; starting fallback install'
            try { Install-WingetFallback } catch { Log "fallback error: $($_.Exception.Message)" }
            continue
        }
    }
    Start-Sleep -Seconds 20
}
if (-not $ready) { Log 'winget never became ready within 15 minutes; abort'; exit 1 }

# Reduce Microsoft suggestions at sign-in (current user)
reg add HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager /v SubscribedContent-338389Enabled /t REG_DWORD /d 0 /f
reg add HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement /v ScoobeSystemSettingEnabled /t REG_DWORD /d 0 /f

# winget IDs to install
foreach ($id in 'Kakao.KakaoTalk','Google.Chrome') {
    Log "install $id"
    $out = & $wingetExe install --id $id -e --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-String
    Log ("exit=$LASTEXITCODE $id`r`n" + (Clean $out))
}
Log 'finished'
