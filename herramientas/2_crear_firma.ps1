# Crea la firma definitiva de la app. Se hace UNA sola vez.
# Uso (desde la carpeta del proyecto):
#   powershell -ExecutionPolicy Bypass -File herramientas\2_crear_firma.ps1
$ErrorActionPreference = 'Stop'
$android = Join-Path (Split-Path $PSScriptRoot -Parent) 'android'
$llave = Join-Path $android 'autosen-release.jks'
$datos = Join-Path $android 'key.properties'

if ((Test-Path $llave) -or (Test-Path $datos)) {
    Write-Host 'Ya existe una firma. No se toca: si se reemplaza, los telefonos no podrian actualizar la app.' -ForegroundColor Yellow
    exit 1
}

$keytool = $null
$adoptium = Join-Path "$env:ProgramFiles" 'Eclipse Adoptium'
if (Test-Path $adoptium) {
    $jdk = Get-ChildItem $adoptium -Directory -Filter 'jdk-17*' | Sort-Object Name -Descending | Select-Object -First 1
    if ($jdk) { $keytool = Join-Path $jdk.FullName 'bin\keytool.exe' }
}
if (-not $keytool -and (Get-Command keytool -ErrorAction SilentlyContinue)) { $keytool = 'keytool' }
if (-not $keytool) { Write-Host 'No se encontro Java. Ejecuta primero 1_preparar_android.ps1.' -ForegroundColor Red; exit 1 }

function Leer-Oculto($mensaje) {
    $segura = Read-Host $mensaje -AsSecureString
    return (New-Object System.Net.NetworkCredential('', $segura)).Password
}

Write-Host 'Elige una contrasena para la firma: solo letras y numeros, minimo 10.'
$clave = Leer-Oculto 'Contrasena'
if ($clave -notmatch '^[A-Za-z0-9]{10,64}$') { Write-Host 'Solo letras y numeros, de 10 a 64 caracteres. Repite el comando.' -ForegroundColor Red; exit 1 }
if ($clave -cne (Leer-Oculto 'Repitela')) { Write-Host 'No coinciden. Repite el comando.' -ForegroundColor Red; exit 1 }

$env:AUTOSEN_CLAVE = $clave
# keytool escribe avisos normales en la salida de errores: no deben detener el script
$ErrorActionPreference = 'Continue'
& $keytool -genkeypair -keystore $llave -storetype PKCS12 -alias autosen -keyalg RSA -keysize 2048 -validity 10950 -dname 'CN=Autosen' -storepass:env AUTOSEN_CLAVE -keypass:env AUTOSEN_CLAVE
$resultado = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
Remove-Item Env:AUTOSEN_CLAVE
if ($resultado -ne 0 -or -not (Test-Path $llave)) { Write-Host 'No se pudo crear la firma.' -ForegroundColor Red; exit 1 }

$lineas = @('storeFile=autosen-release.jks', "storePassword=$clave", 'keyAlias=autosen', "keyPassword=$clave")
[IO.File]::WriteAllLines($datos, $lineas)

Write-Host ''
Write-Host 'Firma creada.' -ForegroundColor Green
Write-Host 'GUARDA UNA COPIA fuera de esta PC (USB o administrador de contrasenas) de:' -ForegroundColor Yellow
Write-Host "  $llave"
Write-Host "  $datos"
Write-Host 'Si los pierdes, para actualizar la app habra que desinstalarla en cada telefono.'
Write-Host 'No los compartas ni los subas a GitHub (ya estan excluidos).'
