<#
.SYNOPSIS
  PASO 5 - En la PC NUEVA (destino), en PowerShell como administrador, cuando termino todo.

.DESCRIPTION
  Deshace los cambios temporales de destino-preparar.ps1, usando lo que guardo en
  C:\ProgramData\MigracionPerfil\estado.json:
    - deja de compartir la carpeta
    - vuelve la red a su categoria anterior (normalmente "Publica")
    - vuelve a deshabilitar en el firewall las reglas que estaban deshabilitadas
    - saca la contrasena temporal (el usuario queda sin contrasena), salvo -MantenerContrasena
    - vuelve la suspension con cargador a su valor anterior, salvo -MantenerSuspension
  En la PC de origen no hay nada que revertir: solo se leyo.

.EXAMPLE
  .\destino-revertir.ps1
  .\destino-revertir.ps1 -MantenerSuspension
#>
param(
  [switch]$MantenerContrasena,
  [switch]$MantenerSuspension
)
$ErrorActionPreference = 'Stop'
$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) { throw 'Abri PowerShell como administrador.' }

$estadoPath = Join-Path $env:ProgramData 'MigracionPerfil\estado.json'
if (-not (Test-Path $estadoPath)) { throw "No encuentro $estadoPath. Sin el, revertir a mano (ver README)." }
$e = Get-Content $estadoPath -Raw | ConvertFrom-Json

if (Get-SmbShare -Name $e.Recurso -ErrorAction SilentlyContinue) {
  Remove-SmbShare -Name $e.Recurso -Force
  Write-Host "Carpeta compartida '$($e.Recurso)' eliminada."
}

if ($e.CategoriaRedAntes -in 'Public','Private') {
  Set-NetConnectionProfile -InterfaceIndex $e.InterfaceIndex -NetworkCategory $e.CategoriaRedAntes -ErrorAction Continue
  Write-Host "Red vuelta a '$($e.CategoriaRedAntes)'."
}

$aDeshabilitar = @($e.ReglasFirewallTocadas | Where-Object { $_ -notin $e.ReglasFirewallYaHabilitadas })
if ($aDeshabilitar) { Get-NetFirewallRule -Name $aDeshabilitar -ErrorAction SilentlyContinue | Disable-NetFirewallRule }
Write-Host "Firewall: $($aDeshabilitar.Count) reglas de 'Compartir archivos' vueltas a deshabilitar."

if (-not $MantenerContrasena) {
  # '""' es la forma de pasar una contrasena vacia a net.exe desde Windows PowerShell 5.1
  net user $e.Usuario '""' | Out-Null
  if ($LASTEXITCODE -eq 0) { Write-Host "Contrasena temporal de '$($e.Usuario)' eliminada (queda sin contrasena)." }
  else { Write-Warning "No pude sacar la contrasena. Hacelo en Configuracion > Cuentas > Opciones de inicio de sesion." }
} else { Write-Host "Contrasena de '$($e.Usuario)': sin cambios (queda la temporal; cambiala vos)." }

if (-not $MantenerSuspension -and $null -ne $e.SuspensionAcSegundosAntes) {
  powercfg /change standby-timeout-ac ([math]::Floor($e.SuspensionAcSegundosAntes / 60))
  Write-Host "Suspension con cargador vuelta a $([math]::Floor($e.SuspensionAcSegundosAntes / 60)) minutos (0 = nunca)."
} else { Write-Host 'Suspension con cargador: sin cambios.' }

Remove-Item (Split-Path $estadoPath) -Recurse -Force
Write-Host ''
Write-Host 'Listo. La PC quedo como antes de la migracion.' -ForegroundColor Green
