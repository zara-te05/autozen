# Prepara esta PC para generar el APK SIN Android Studio.
# Uso (desde la carpeta del proyecto):
#   powershell -ExecutionPolicy Bypass -File herramientas\1_preparar_android.ps1
$ErrorActionPreference = 'Stop'

function Titulo($texto) { Write-Host ''; Write-Host "== $texto" -ForegroundColor Cyan }

function Buscar-Jdk {
    $carpeta = Join-Path $env:ProgramFiles 'Eclipse Adoptium'
    if (-not (Test-Path $carpeta)) { return $null }
    $jdk = Get-ChildItem $carpeta -Directory -Filter 'jdk-17*' | Sort-Object Name -Descending | Select-Object -First 1
    if ($jdk) { return $jdk.FullName }
    return $null
}

Titulo '1 de 4: Java 17'
$jdk = Buscar-Jdk
if (-not $jdk) {
    Write-Host 'Instalando Java 17 (gratuito). Acepta el permiso de Windows si aparece...'
    winget install --id EclipseAdoptium.Temurin.17.JDK -e --accept-package-agreements --accept-source-agreements
    $jdk = Buscar-Jdk
}
if (-not $jdk) {
    Write-Host 'No se pudo instalar Java 17. Descargalo de https://adoptium.net (version 17, JDK, Windows x64) y repite.' -ForegroundColor Red
    exit 1
}
Write-Host "Java: $jdk" -ForegroundColor Green

Titulo '2 de 4: herramientas de Android'
$sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
$latest = Join-Path $sdk 'cmdline-tools\latest'
$sdkmanager = Join-Path $latest 'bin\sdkmanager.bat'
if (-not (Test-Path $sdkmanager)) {
    $descargas = Join-Path $env:USERPROFILE 'Downloads'
    $zip = Get-ChildItem $descargas -Filter 'commandlinetools-win*.zip' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $zip) {
        Write-Host 'Falta un archivo. Se abrira la pagina oficial:' -ForegroundColor Yellow
        Write-Host '  1. Baja hasta "Command line tools only".'
        Write-Host '  2. Descarga el de Windows (commandlinetools-win...zip) y dejalo en Descargas, sin descomprimir.'
        Write-Host '  3. Vuelve a ejecutar este mismo comando.'
        Start-Process 'https://developer.android.com/studio#command-line-tools-only'
        exit 1
    }
    $temporal = Join-Path ([IO.Path]::GetTempPath()) ('cmdline-' + [Guid]::NewGuid().ToString('N'))
    Expand-Archive -Path $zip.FullName -DestinationPath $temporal
    $origen = Join-Path $temporal 'cmdline-tools'
    if (-not (Test-Path (Join-Path $origen 'bin'))) {
        Write-Host "El archivo $($zip.Name) no es el esperado. Descargalo otra vez." -ForegroundColor Red
        exit 1
    }
    if (Test-Path $latest) { Rename-Item $latest ('anterior-' + (Get-Date -Format 'yyyyMMddHHmmss')) }
    New-Item -ItemType Directory -Force -Path $latest | Out-Null
    Copy-Item -Path (Join-Path $origen '*') -Destination $latest -Recurse
}
Write-Host "Android SDK: $sdk" -ForegroundColor Green

Titulo '3 de 4: conectar Flutter y aceptar licencias'
$env:JAVA_HOME = $jdk
$env:ANDROID_HOME = $sdk
flutter config --jdk-dir "$jdk"
flutter config --android-sdk "$sdk"
Write-Host 'Escribe "y" y Enter en cada licencia que aparezca.' -ForegroundColor Yellow
flutter doctor --android-licenses

Titulo '4 de 4: revision'
flutter doctor
Write-Host ''
Write-Host 'Si "Android toolchain" sale con una palomita verde, sigue con 2_crear_firma.ps1.' -ForegroundColor Green
Write-Host 'Es normal que Android Studio aparezca como no instalado.'
