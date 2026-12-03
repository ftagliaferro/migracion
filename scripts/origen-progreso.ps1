<#
.SYNOPSIS
  Opcional - En la PC de ORIGEN, en otra ventana, mientras corre origen-copiar.ps1.

.DESCRIPTION
  Muestra cada 30 segundos: GB copiados, porcentaje, errores, velocidad real de la placa de red
  y el ultimo archivo terminado. Ctrl+C cierra la ventana sin cortar la copia.

  Los GB avanzan "a saltos": robocopy anota cada archivo recien cuando lo termina, asi que
  un video grande puede dejar el numero quieto varios minutos. El dato confiable para saber
  si la copia avanza es "Red enviando AHORA".

.EXAMPLE
  .\origen-progreso.ps1
  .\origen-progreso.ps1 -TotalGB 66
#>
param(
  [double]$TotalGB = 0,
  [string]$Origen = $env:USERPROFILE
)
. (Join-Path $PSScriptRoot 'comun.ps1')

if ($TotalGB -le 0) {
  Write-Host 'Calculando el tamano total del perfil (puede tardar un par de minutos)...'
  $excl = Get-CarpetasExcluidas $Origen
  $bytesTotal = (Get-ChildItem $Origen -Recurse -File -Force -Attributes !ReparsePoint -ErrorAction SilentlyContinue |
    Where-Object { $f = $_.FullName; -not ($excl | Where-Object { $f.StartsWith($_ + '\', 'OrdinalIgnoreCase') }) } |
    Measure-Object Length -Sum).Sum
} else { $bytesTotal = $TotalGB * 1GB }

$ifIndex = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object RouteMetric | Select-Object -First 1).InterfaceIndex
$placa   = (Get-NetAdapter -InterfaceIndex $ifIndex).Name

while ($true) {
  $l = Get-ChildItem (Join-Path (Get-CarpetaLogs) 'robocopy-migracion*.log') -ErrorAction SilentlyContinue |
       Sort-Object LastWriteTime | Select-Object -Last 1
  if (-not $l) { 'Todavia no hay log. Arranca origen-copiar.ps1.'; Start-Sleep 10; continue }
  $lineas = Get-Content $l.FullName -Encoding Unicode
  $bytes = 0; $n = 0
  foreach ($x in $lineas) {
    # Linea de archivo con /BYTES:  <tab> estado <tab> tamano <tab> ruta
    if ($x -match '^\s+[^\t]+\t+\s*(\d+)\t') { $bytes += [double]$matches[1]; $n++ }
  }
  $errores = ($lineas | Select-String ' ERROR ').Count
  $termino = -not (Get-Process robocopy -ErrorAction SilentlyContinue)
  $min = ((Get-Date) - $l.CreationTime).TotalMinutes
  $vel = if ($min -gt 0) { $bytes / ($min * 60) } else { 0 }
  $s1 = (Get-NetAdapterStatistics -Name $placa).SentBytes; Start-Sleep 3
  $s2 = (Get-NetAdapterStatistics -Name $placa).SentBytes

  ''; '--------------------------------------------'
  "=== $(Get-Date -Format HH:mm:ss) ==="
  '{0:N1} GB de ~{1:N1} GB  ({2:N0}%)' -f ($bytes/1GB), ($bytesTotal/1GB), [math]::Min(100, $bytes / [math]::Max(1,$bytesTotal) * 100)
  '{0:N0} archivos  |  errores: {1}  |  {2:N1} MB/s promedio  |  {3:N0} min' -f $n, $errores, ($vel/1MB), $min
  'Red enviando AHORA: {0:N1} MB/s' -f (($s2 - $s1) / 3 / 1MB)
  'Ultimo: ' + (($lineas | Select-Object -Last 1) -replace '^\s+[^\t]+\t+\s*\d+\t', '')
  if ($termino) { ''; '>>> LA COPIA TERMINO. Mira el resumen en la ventana de origen-copiar.ps1 <<<'; break }
  '(Ctrl+C para cerrar esta ventana; la copia sigue igual)'
  Start-Sleep 30
}
