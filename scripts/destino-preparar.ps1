<#
.SYNOPSIS
  PASO 1 y 2 - Se corre en la PC NUEVA (destino), en PowerShell como administrador.

.DESCRIPTION
  Primera vez (el usuario todavia no existe): crea el usuario local y termina.
  Hay que iniciar sesion una vez con ese usuario para que Windows arme el perfil,
  cerrar esa sesion, y volver a correr este script desde una cuenta administradora.

  Segunda vez (el perfil ya existe): deja la PC lista para recibir la copia:
    - pasa a "Privada" solo la red por la que sale a Internet (Wi-Fi o cable)
    - habilita "Compartir archivos" en el firewall, solo para redes privadas
    - comparte la carpeta del perfil, solo para ese usuario
    - le pone una contrasena temporal (Windows no deja conectarse por red a cuentas sin contrasena)
    - evita que la PC se suspenda con el cargador puesto
  Guarda como estaba todo en C:\ProgramData\MigracionPerfil\estado.json para que
  destino-revertir.ps1 lo deje igual al terminar.

.EXAMPLE
  .\destino-preparar.ps1 -Usuario Operador -Administrador
#>
param(
  [Parameter(Mandatory)] [string]$Usuario,
  [switch]$Administrador,
  [string]$Recurso = 'Migracion'
)
$ErrorActionPreference = 'Stop'

$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) { throw 'Abri PowerShell como administrador (clic derecho en Inicio > Terminal (administrador)).' }

$estadoDir  = Join-Path $env:ProgramData 'MigracionPerfil'
$estadoPath = Join-Path $estadoDir 'estado.json'

# ---------- Usuario ----------
$cuenta = Get-LocalUser -Name $Usuario -ErrorAction SilentlyContinue
if (-not $cuenta) {
  if (Test-Path "C:\Users\$Usuario") {
    throw "Existe la carpeta C:\Users\$Usuario pero no el usuario. Si la creaste a mano y esta vacia, borrala: si no, Windows armara el perfil en otra carpeta (C:\Users\$Usuario.$env:COMPUTERNAME)."
  }
  New-LocalUser -Name $Usuario -NoPassword -FullName $Usuario | Out-Null
  Set-LocalUser -Name $Usuario -PasswordNeverExpires $true
  Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $Usuario   # Usuarios
  if ($Administrador) { Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $Usuario }
  Write-Host ""
  Write-Host "Usuario '$Usuario' creado." -ForegroundColor Green
  Write-Host "Ahora: cerra sesion, entra UNA vez como '$Usuario' (asi Windows arma el perfil),"
  Write-Host "cerra esa sesion, volve a una cuenta administradora y corre este script de nuevo."
  return
}
if ($Administrador -and -not (Get-LocalGroupMember -SID 'S-1-5-32-544' | Where-Object Name -like "*\$Usuario")) {
  Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $Usuario
}

$perfil = Get-CimInstance Win32_UserProfile | Where-Object SID -eq $cuenta.SID.Value
if (-not $perfil) { throw "El usuario '$Usuario' existe pero nunca inicio sesion. Entra una vez con el, cerra la sesion y volve a correr esto." }
if ($perfil.Loaded) { throw "La sesion de '$Usuario' esta abierta. Cerrala (no alcanza con bloquear) y volve a correr esto." }
$rutaPerfil = $perfil.LocalPath
if ((Split-Path $rutaPerfil -Leaf) -ne $Usuario) {
  Write-Warning "El perfil quedo en '$rutaPerfil' (no en C:\Users\$Usuario). La copia ira ahi, que es donde entra el usuario."
}

# ---------- Red: la interfaz por la que sale a Internet ----------
$ruta = Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1
if (-not $ruta) { throw 'No encuentro una red con salida a Internet. Conecta la PC al Wi-Fi.' }
$red = Get-NetConnectionProfile -InterfaceIndex $ruta.InterfaceIndex
$ip  = (Get-NetIPAddress -InterfaceIndex $ruta.InterfaceIndex -AddressFamily IPv4 | Select-Object -First 1).IPAddress

# ---------- Guardar estado previo (solo la primera vez) ----------
if (-not (Test-Path $estadoPath)) {
  $reglas = Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object { $_.Profile -match 'Private|Any' }
  $q = powercfg /q SCHEME_CURRENT SUB_SLEEP STANDBYIDLE | Select-String '0x[0-9a-fA-F]{8}' -AllMatches
  $standbyAc = if ($q.Count -ge 2) { [Convert]::ToInt32(($q[$q.Count-2].Matches[0].Value), 16) } else { $null }
  New-Item -ItemType Directory -Force -Path $estadoDir | Out-Null
  [pscustomobject]@{
    Usuario            = $Usuario
    Recurso            = $Recurso
    InterfaceIndex     = $ruta.InterfaceIndex
    CategoriaRedAntes  = "$($red.NetworkCategory)"
    ReglasFirewallYaHabilitadas = @($reglas | Where-Object Enabled -eq 'True' | ForEach-Object Name)
    ReglasFirewallTocadas       = @($reglas | ForEach-Object Name)
    SuspensionAcSegundosAntes   = $standbyAc
  } | ConvertTo-Json | Set-Content -Path $estadoPath -Encoding UTF8
}

# ---------- Cambios temporales ----------
Set-NetConnectionProfile -InterfaceIndex $ruta.InterfaceIndex -NetworkCategory Private
Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object { $_.Profile -match 'Private|Any' } | Enable-NetFirewallRule

if (-not (Get-SmbShare -Name $Recurso -ErrorAction SilentlyContinue)) {
  New-SmbShare -Name $Recurso -Path $rutaPerfil -FullAccess "$env:COMPUTERNAME\$Usuario" | Out-Null
}

Write-Host ""
Write-Host "Contrasena TEMPORAL para '$Usuario' (no se ve al escribir; anotala, se usa una sola vez en la otra PC):"
Set-LocalUser -Name $Usuario -Password (Read-Host -AsSecureString 'Contrasena temporal')

powercfg /change standby-timeout-ac 0

Write-Host ""
Write-Host "Listo. Datos para la PC de origen:" -ForegroundColor Green
Write-Host "  Equipo destino : $env:COMPUTERNAME"
Write-Host "  IP destino     : $ip"
Write-Host "  Recurso        : $Recurso  ->  $rutaPerfil"
Write-Host "  Usuario        : $Usuario"
Write-Host ""
Write-Host "No inicies sesion como '$Usuario' en esta PC hasta que termine la copia."
