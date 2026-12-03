# Configuracion compartida por los scripts que corren en la PC de ORIGEN.
# No se ejecuta solo: lo cargan origen-copiar.ps1, origen-verificar.ps1 y origen-progreso.ps1.

# Carpetas del perfil que NO se copian (relativas a la carpeta del usuario).
# Motivo de cada una en el README, seccion "Que se deja afuera y por que".
$CarpetasExcluidas = @(
  'OneDrive',                              # se sincroniza solo al iniciar sesion en la PC nueva
  'AppData\Local\Temp',                    # temporales
  'AppData\Local\Packages',                # apps de la Microsoft Store: rompen el menu Inicio si se pisan
  'AppData\Local\Microsoft\Windows',       # incluye UsrClass.dat y datos del shell
  'AppData\Local\Microsoft\WindowsApps',   # accesos de ejecucion de apps de la Store
  'AppData\Local\Microsoft\OneDrive',      # configuracion del cliente de OneDrive
  'AppData\Local\Microsoft\Credentials',   # credenciales cifradas para la PC de origen
  'AppData\Local\Microsoft\Vault',
  'AppData\Roaming\Microsoft\Protect',     # claves DPAPI de la PC de origen
  'AppData\Roaming\Microsoft\Credentials',
  'AppData\Roaming\Microsoft\Crypto',
  'AppData\Roaming\Microsoft\Vault'
)

# Archivos que NO se copian, en cualquier carpeta.
$ArchivosExcluidos = @(
  'NTUSER.DAT*',   # registro del usuario: copiarlo entre versiones de Windows rompe el perfil
  'ntuser.ini',
  'UsrClass.dat*',
  'robocopy-migracion*.log'
)

# Opciones de robocopy comunes a la copia y a la verificacion.
#  /E       todas las subcarpetas, incluso vacias
#  /XJ      no sigue "junctions" (Mis documentos, Menu Inicio...): evita bucles infinitos
#  /COPY:DAT /DCOPY:DAT  datos, atributos y fechas; SIN permisos, asi heredan los del usuario nuevo
#  /R:2 /W:5  dos reintentos, cinco segundos entre cada uno
#  /BYTES   tamanos en bytes en el log (lo usa origen-progreso.ps1)
$OpcionesRobocopy = @('/E', '/XJ', '/COPY:DAT', '/DCOPY:DAT', '/R:2', '/W:5', '/BYTES', '/NP', '/NDL')

function Get-RutaDestino([string]$IpDestino, [string]$Recurso) { "\\$IpDestino\$Recurso" }

function Get-CarpetasExcluidas([string]$Origen) {
  $CarpetasExcluidas | ForEach-Object { Join-Path $Origen $_ }
}

function Get-CarpetaLogs {
  $d = Join-Path (Split-Path $PSScriptRoot -Parent) 'logs'
  if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d | Out-Null }
  $d
}
