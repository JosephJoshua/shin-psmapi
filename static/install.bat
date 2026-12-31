<# : install.bat — Service Manager Installer
@echo off
title Service Manager Installer
cd /d "%~dp0"
powershell -ExecutionPolicy Bypass -NoProfile -Command "iex (gc '%~f0' -Raw)"
pause
exit /b
#>

# ============================================================================
#  Service Manager Installer
#  Targets: PowerShell 3.0+ / .NET Framework 4.5+ (Windows 8.1, 10, 11)
# ============================================================================

$ErrorActionPreference = "Stop"
$scriptDir = $PWD.Path
$baseUrl = "https://pointsc.xyz"

# ── Helpers ──────────────────────────────────────────────────────────────────

function Write-Header {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "   Service Manager - Instalasi" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
}

function Write-Step {
    param([string]$Message)
    Write-Host ""
    Write-Host "  >> $Message" -ForegroundColor Yellow
}

function Write-Ok {
    param([string]$Message)
    Write-Host "  [OK] $Message" -ForegroundColor Green
}

function Write-Err {
    param([string]$Message)
    Write-Host "  [!] $Message" -ForegroundColor Red
}

function Write-Info {
    param([string]$Message)
    Write-Host "  $Message" -ForegroundColor Gray
}

function Prompt-YesNo {
    param([string]$Question)
    do {
        Write-Host ""
        Write-Host "  $Question (Y/N): " -ForegroundColor White -NoNewline
        $answer = Read-Host
    } while ($answer -notmatch '^[ynYN]$')
    return $answer -match '^[yY]$'
}

# ── Phase A: Prerequisites ──────────────────────────────────────────────────

Write-Header
Write-Step "Memeriksa persyaratan sistem..."

# A1: Check .NET Framework 4.7.2
$ndpKey = "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full"
$netInstalled = $false
if (Test-Path $ndpKey) {
    $release = (Get-ItemProperty $ndpKey -Name Release -ErrorAction SilentlyContinue).Release
    if ($release -ge 461808) {
        $netInstalled = $true
    }
}
if (-not $netInstalled) {
    Write-Err ".NET Framework 4.7.2 atau lebih baru tidak ditemukan."
    Write-Host ""
    Write-Info "Silakan download dan install dari:"
    Write-Info "https://dotnet.microsoft.com/download/dotnet-framework/net472"
    Write-Host ""
    return
}
Write-Ok ".NET Framework 4.7.2+ terdeteksi"

# A2: Check Crystal Reports Runtime
$crInstalled = $false
$crRegPaths = @(
    "HKLM:\SOFTWARE\WOW6432Node\SAP BusinessObjects\Crystal Reports for .NET Framework 4.0",
    "HKLM:\SOFTWARE\SAP BusinessObjects\Crystal Reports for .NET Framework 4.0"
)
foreach ($regPath in $crRegPaths) {
    if (Test-Path $regPath) {
        $crInstalled = $true
        break
    }
}

if (-not $crInstalled) {
    Write-Err "Crystal Reports Runtime tidak terdeteksi."
    Write-Info "Diperlukan untuk mencetak invoice."

    $msiPath = Join-Path $scriptDir "CRRuntime.msi"
    $crUrl = "https://origin.softwaredownloads.sap.com/public/file/0020000001649922022"

    if (-not (Test-Path $msiPath)) {
        # Offer to download
        if (Prompt-YesNo "Download Crystal Reports Runtime (~74MB)?") {
            Write-Step "Mendownload Crystal Reports Runtime..."
            Write-Info "Ini mungkin memakan waktu beberapa menit..."
            try {
                $webClient = New-Object System.Net.WebClient
                $webClient.DownloadFile($crUrl, $msiPath)
                Write-Ok "Download selesai"
            }
            catch {
                Write-Err "Download gagal: $($_.Exception.Message)"
                Write-Info "Silakan download manual dari:"
                Write-Info $crUrl
                Write-Info "Simpan sebagai CRRuntime.msi di folder ini, lalu jalankan ulang."
                if (-not (Prompt-YesNo "Lanjutkan tanpa Crystal Reports? (cetak invoice tidak akan berfungsi)")) {
                    return
                }
                $msiPath = $null
            }
        }
        else {
            if (-not (Prompt-YesNo "Lanjutkan tanpa Crystal Reports? (cetak invoice tidak akan berfungsi)")) {
                return
            }
            $msiPath = $null
        }
    }

    # Install if we have the MSI
    if ($msiPath -and (Test-Path $msiPath)) {
        if (Prompt-YesNo "Install Crystal Reports Runtime? (memerlukan hak administrator)") {
            Write-Step "Menginstall Crystal Reports Runtime..."
            Write-Info "Jendela UAC mungkin muncul. Silakan klik 'Yes'."
            try {
                $proc = Start-Process msiexec.exe -ArgumentList '/i', "`"$msiPath`"", '/passive' -Verb RunAs -Wait -PassThru
                if ($proc.ExitCode -eq 0) {
                    Write-Ok "Crystal Reports Runtime berhasil diinstall"
                }
                else {
                    Write-Err "Instalasi Crystal Reports gagal (exit code: $($proc.ExitCode))"
                    Write-Info "Cetak invoice mungkin tidak berfungsi."
                }
            }
            catch {
                Write-Err "Instalasi Crystal Reports gagal: $($_.Exception.Message)"
                Write-Info "Cetak invoice mungkin tidak berfungsi."
            }
        }
        else {
            Write-Info "Crystal Reports dilewati. Cetak invoice tidak akan berfungsi."
        }
    }
}
else {
    Write-Ok "Crystal Reports Runtime terdeteksi"
}

# ── Phase B: Business Selection ──────────────────────────────────────────────

do {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "   Service Manager - Instalasi" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  Pilih toko:" -ForegroundColor White
    Write-Host ""
    Write-Host "  [1] Point Service Center" -ForegroundColor White
    Write-Host "  [2] Otto Sparepart" -ForegroundColor White
    Write-Host "  [3] OneCare" -ForegroundColor White
    Write-Host ""
    Write-Host "  [Q] Keluar" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  Pilihan: " -ForegroundColor White -NoNewline
    $choice = Read-Host

    if ($choice -eq 'Q' -or $choice -eq 'q') {
        Write-Host ""
        Write-Info "Instalasi dibatalkan."
        Write-Host ""
        return
    }
} while ($choice -notmatch '^[123]$')

# Set business configuration
$year = (Get-Date).Year

switch ($choice) {
    '1' {
        $businessName  = "Point Service Center"
        $apiPrefix     = "psc-api"
        $namaToko      = "Point Service Center"
        $noHpToko      = "082398200020"
        $alamatToko    = "Jl. Pendidikan\nSorong, Papua Barat Daya"
    }
    '2' {
        $businessName  = "Otto Sparepart"
        $apiPrefix     = "otto-api"
        $namaToko      = "Otto Sparepart"
        $noHpToko      = "082123662366"
        $alamatToko    = "Jl. Menceng Raya\nKalideres, Jakarta Barat"
    }
    '3' {
        $businessName  = "OneCare"
        $apiPrefix     = "onecare-api"
        $namaToko      = "OneCare"

        # ── Phase C: OneCare Custom Prompts ──────────────────────────────────
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host "   OneCare - Konfigurasi" -ForegroundColor Cyan
        Write-Host "========================================" -ForegroundColor Cyan

        # Street name
        Write-Host ""
        Write-Host "  Nama jalan (kosongkan untuk: Jl. Pendidikan): " -ForegroundColor White -NoNewline
        $street = Read-Host
        if ([string]::IsNullOrWhiteSpace($street)) {
            $street = "Jl. Pendidikan"
        }
        $alamatToko = "$street\nSorong, Papua Barat Daya"

        # Phone
        Write-Host "  No. HP (kosongkan untuk: 082123662366): " -ForegroundColor White -NoNewline
        $phone = Read-Host
        if ([string]::IsNullOrWhiteSpace($phone)) {
            $phone = "082123662366"
        }
        $noHpToko = $phone

        # Confirmation
        Write-Host ""
        Write-Host "  ── Konfirmasi ──" -ForegroundColor Yellow
        Write-Host "  Toko     : $namaToko" -ForegroundColor White
        Write-Host "  Alamat   : $street, Sorong, Papua Barat Daya" -ForegroundColor White
        Write-Host "  No. HP   : $noHpToko" -ForegroundColor White
        Write-Host ""
        if (-not (Prompt-YesNo "Lanjutkan instalasi?")) {
            Write-Info "Instalasi dibatalkan."
            Write-Host ""
            return
        }
    }
}

$folderName = "$businessName $year"

# ── Phase D: Download, Extract & Install ─────────────────────────────────────

Write-Step "Menginstall $folderName..."

$targetDir = Join-Path ([Environment]::GetFolderPath("Desktop")) $folderName

# Check if target exists
if (Test-Path $targetDir) {
    Write-Info "Folder '$folderName' sudah ada di Desktop."
    if (Prompt-YesNo "Timpa folder yang sudah ada?") {
        Remove-Item $targetDir -Recurse -Force
    }
    else {
        Write-Info "Instalasi dibatalkan."
        Write-Host ""
        return
    }
}

# Download Release.zip
$zipPath = Join-Path $scriptDir "Release.zip"
if (-not (Test-Path $zipPath)) {
    Write-Step "Mendownload aplikasi (~37MB)..."
    try {
        $webClient = New-Object System.Net.WebClient
        $webClient.DownloadFile("$baseUrl/download/Release.zip", $zipPath)
        Write-Ok "Download selesai"
    }
    catch {
        Write-Err "Download gagal: $($_.Exception.Message)"
        Write-Info "Pastikan koneksi internet aktif dan coba lagi."
        return
    }
}
else {
    Write-Ok "Release.zip ditemukan"
}

# Load ZIP assembly (required for PS 3.0 / .NET 4.5+)
Add-Type -AssemblyName System.IO.Compression.FileSystem

# Extract to temp directory first (to handle Release/ subdirectory)
$tempDir = Join-Path $env:TEMP "ServiceManager_Install_$(Get-Random)"
try {
    Write-Info "Mengekstrak file..."
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $tempDir)

    # Move Release/ subdirectory contents to target
    $releaseSubDir = Join-Path $tempDir "Release"
    if (Test-Path $releaseSubDir) {
        Copy-Item $releaseSubDir $targetDir -Recurse
    }
    else {
        Copy-Item $tempDir $targetDir -Recurse
    }

    Write-Ok "File berhasil diekstrak"
}
catch {
    Write-Err "Gagal mengekstrak file: $($_.Exception.Message)"
    return
}
finally {
    if (Test-Path $tempDir) {
        Remove-Item $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# Write settings.json
Write-Info "Menulis konfigurasi..."

$settingsJson = @"
{
  "ApiUrl": "$baseUrl",
  "ApiRequestPrefix": "$apiPrefix",
  "ReportPath": "Reports/ServiceInvoice.rpt",
  "NamaToko": "$namaToko",
  "NoHpToko": "$noHpToko",
  "AlamatToko": "$alamatToko"
}
"@

$settingsPath = Join-Path $targetDir "settings.json"
[System.IO.File]::WriteAllText($settingsPath, $settingsJson, [System.Text.Encoding]::UTF8)
Write-Ok "settings.json berhasil ditulis"

# ── Phase E: Create Shortcuts ────────────────────────────────────────────────

Write-Step "Membuat shortcut..."

$exePath = Join-Path $targetDir "ServiceManager.exe"
$WshShell = New-Object -ComObject WScript.Shell

# Desktop shortcut
$desktopLnk = Join-Path ([Environment]::GetFolderPath("Desktop")) "$folderName.lnk"
$shortcut = $WshShell.CreateShortcut($desktopLnk)
$shortcut.TargetPath = $exePath
$shortcut.WorkingDirectory = $targetDir
$shortcut.Description = $folderName
$shortcut.Save()
Write-Ok "Shortcut Desktop: $folderName.lnk"

# Start Menu shortcut
$startMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
$startMenuLnk = Join-Path $startMenuDir "$folderName.lnk"
$shortcut2 = $WshShell.CreateShortcut($startMenuLnk)
$shortcut2.TargetPath = $exePath
$shortcut2.WorkingDirectory = $targetDir
$shortcut2.Description = $folderName
$shortcut2.Save()
Write-Ok "Shortcut Start Menu: $folderName.lnk"

# ── Phase F: Completion ──────────────────────────────────────────────────────

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "   Instalasi Selesai!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Toko       : $namaToko" -ForegroundColor White
Write-Host "  Lokasi     : $targetDir" -ForegroundColor White
Write-Host "  Shortcut   : Desktop & Start Menu" -ForegroundColor White
Write-Host ""
Write-Host "  Klik shortcut '$folderName' untuk menjalankan aplikasi." -ForegroundColor Cyan
Write-Host ""
