<#
.SYNOPSIS
  PASO 3 - Se corre en la PC VIEJA (origen), con la sesion del usuario a migrar, en PowerShell normal.

.DESCRIPTION
  Copia el perfil del usuario a la carpeta compartida de la PC nueva con robocopy.
  - Del lado de origen SOLO LEE: no borra, no mueve, no cambia la red ni el firewall.
  - Siempre apunta a la IP que le pasas: ninguna otra PC de la red participa.
  - Se puede volver a correr si se corta: sigue donde quedo y no repite lo ya copiado.
  - Deja un log en ..\logs\

  Antes, cerra todos los programas (navegadores, Office, editores): lo que este abierto no se copia.

.EXAMPLE
  .\origen-copiar.ps1 -IpDestino 192.168.1.50 -EquipoDestino PC-NUEVA
#>
param(
  [Parameter(Mandatory)] [string]$IpDestino,
  [Parameter(Mandatory)] [string]$EquipoDestino,
  [string]$Usuario = $env:USERNAME,
  [string]$Origen  = $env:USERPROFILE,
  [string]$Recurso = 'Migracion',
  [ValidateRange(1,128)] [int]$Hilos = 16
)
. (Join-Path $PSScriptRoot 'comun.ps1')

$destino = Get-RutaDestino $IpDestino $Recurso

# Conexion a la PC nueva. La contrasena temporal la escribe la persona en la consola; no queda guardada.
if (-not (Test-Path $destino)) {
  Write-Host "Conectando a $destino como $EquipoDestino\$Usuario. Escribi la contrasena temporal y Enter:"
  net use $destino "/user:$EquipoDestino\$Usuario" '*' /persistent:no
  if (-not (Test-Path $destino)) { throw "No pude abrir $destino. Revisa la IP, la contrasena temporal y que destino-preparar.ps1 haya terminado bien." }
}

$log = Join-Path (Get-CarpetaLogs) ("robocopy-migracion-{0:yyyyMMdd-HHmm}.log" -f (Get-Date))

# Evita que esta PC se suspenda mientras corre (solo este proceso; no cambia la configuracion de energia).
Add-Type -Namespace MigPerfil -Name Energia -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
[MigPerfil.Energia]::SetThreadExecutionState([uint32]2147483649) | Out-Null   # ES_CONTINUOUS | ES_SYSTEM_REQUIRED

try {
  Write-Host "Copiando $Origen -> $destino. Log: $log"
  Write-Host "Para ver el avance, en otra ventana: .\origen-progreso.ps1"
  robocopy $Origen $destino @OpcionesRobocopy "/MT:$Hilos" `
    /XD @(Get-CarpetasExcluidas $Origen) /XF @ArchivosExcluidos "/UNILOG:$log"
  $codigo = $LASTEXITCODE
}
finally {
  [MigPerfil.Energia]::SetThreadExecutionState([uint32]2147483648) | Out-Null
}

Write-Host ""
Get-Content $log -Encoding Unicode -Tail 14
Write-Host ""
switch ($codigo) {
  { $_ -lt 8 } { Write-Host "Codigo robocopy $codigo : copia completa." -ForegroundColor Green }
  default      { Write-Host "Codigo robocopy $codigo : algunos archivos fallaron (casi siempre, archivos en uso). Busca ' ERROR ' en el log y, si importan, cerra el programa y volve a correr este script." -ForegroundColor Yellow }
}
