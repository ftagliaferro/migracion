<#
.SYNOPSIS
  Opcional - En la PC de ORIGEN, antes o despues de la copia. No cambia nada.

.DESCRIPTION
  Los programas NO se migran copiando: hay que instalarlos de nuevo en la PC nueva.
  Este script lista los programas instalados (de todo el equipo y del usuario) en un CSV,
  para usarlo como lista de tareas. Corriendolo tambien en la PC nueva y comparando
  (parametro -Comparar) se ve que falta instalar.

.EXAMPLE
  # En la PC vieja:
  .\origen-inventario-programas.ps1
  # Copiar el CSV a la PC nueva y ahi:
  .\origen-inventario-programas.ps1 -Comparar ..\logs\programas-PC-VIEJA.csv
#>
param([string]$Comparar)

$claves = @(
  'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
$programas = Get-ItemProperty $claves -ErrorAction SilentlyContinue |
  Where-Object { $_.DisplayName -and -not $_.SystemComponent -and -not $_.ParentKeyName } |
  Select-Object @{n='Programa';e={$_.DisplayName.Trim()}}, @{n='Version';e={$_.DisplayVersion}}, @{n='Fabricante';e={$_.Publisher}} |
  Sort-Object Programa -Unique

$logs = Join-Path (Split-Path $PSScriptRoot -Parent) 'logs'
New-Item -ItemType Directory -Force -Path $logs | Out-Null

if ($Comparar) {
  $viejos = Import-Csv $Comparar
  $faltan = $viejos | Where-Object { $_.Programa -notin $programas.Programa }
  Write-Host "$($faltan.Count) programas de la PC vieja que no estan en esta:" -ForegroundColor Yellow
  $faltan | Format-Table -AutoSize
  Write-Host 'Ojo: algunos no hacen falta (drivers de la PC vieja, versiones que Windows 11 ya trae).'
} else {
  $csv = Join-Path $logs "programas-$env:COMPUTERNAME.csv"
  $programas | Export-Csv $csv -NoTypeInformation -Encoding UTF8
  Write-Host "$($programas.Count) programas guardados en $csv"
}
