<#
.SYNOPSIS
  PASO 4 - En la PC de ORIGEN, despues de la copia. No copia nada.

.DESCRIPTION
  Compara origen y destino con robocopy /L (modo "solo listar") usando las mismas exclusiones,
  y muestra que archivos faltan o son distintos en la PC nueva, agrupados por carpeta.
  Si lo que aparece son cosas en uso (cookies de navegadores, caches), se puede ignorar.

.EXAMPLE
  .\origen-verificar.ps1 -IpDestino 192.168.1.50
#>
param(
  [Parameter(Mandatory)] [string]$IpDestino,
  [string]$Origen  = $env:USERPROFILE,
  [string]$Recurso = 'Migracion'
)
. (Join-Path $PSScriptRoot 'comun.ps1')

$destino = Get-RutaDestino $IpDestino $Recurso
if (-not (Test-Path $destino)) { throw "No veo $destino. Volve a conectarte como en origen-copiar.ps1." }

$log = Join-Path (Get-CarpetaLogs) ("verificacion-{0:yyyyMMdd-HHmm}.log" -f (Get-Date))
robocopy $Origen $destino @OpcionesRobocopy /L /FP /NJH /XD @(Get-CarpetasExcluidas $Origen) /XF @ArchivosExcluidos "/UNILOG:$log" | Out-Null

$pendientes = Get-Content $log -Encoding Unicode | Where-Object { $_ -match '^\s+[^\t]+\t+\s*\d+\t(.+)$' } | ForEach-Object { $matches[1] }
if (-not $pendientes) { Write-Host 'Origen y destino coinciden. No falta nada.' -ForegroundColor Green; return }

Write-Host "$($pendientes.Count) archivos distintos o faltantes en destino. Por carpeta:" -ForegroundColor Yellow
$pendientes | ForEach-Object {
  $rel = $_.Substring($Origen.Length).TrimStart('\')
  ($rel -split '\\' | Select-Object -First 3) -join '\'
} | Group-Object | Sort-Object Count -Descending | Select-Object Count, Name | Format-Table -AutoSize
Write-Host "Detalle completo: $log"
