# Migrar un perfil de Windows a otra PC por Wi-Fi

Método para pasar **un usuario entero** de una PC con Windows a otra, por la red de casa (Wi-Fi o cable), sin programas de terceros. Cuando la persona entra a la PC nueva encuentra su Escritorio, Documentos, Descargas, la configuración de sus programas y todo ordenado igual que antes.

Probado de Windows 10 Pro a Windows 11 Pro: unos 66 GB y 150.000 archivos en aproximadamente 80 minutos por Wi-Fi, a 16–19 MB/s.

## Principios

- **La PC vieja solo se lee.** No se borra ni se mueve nada, y no se cambia su red ni su firewall. La copia sale de ahí hacia la nueva.
- **Ninguna otra PC de la red participa.** Todo apunta a la IP de la PC nueva. Si hay otras computadoras en el mismo Wi-Fi, no se tocan ni se ven.
- **Todos los cambios en la PC nueva son temporales**, y un script los deshace al final.
- **Las contraseñas las escribe siempre la persona**, en la consola. No quedan guardadas en ningún archivo.

## Cómo funciona

```
 PC VIEJA (origen)                                  PC NUEVA (destino)
 ─────────────────                                  ──────────────────
                                                    1. destino-preparar.ps1  → crea el usuario
                                                       (entrar una vez con él y cerrar sesión)
                                                    2. destino-preparar.ps1  → red Privada, carpeta
                                                       compartida, contraseña temporal
 3. origen-copiar.ps1  ──── robocopy por Wi-Fi ───▶ \\IP\Migracion  (= C:\Users\<usuario>)
    origen-progreso.ps1  (opcional, en otra ventana)
 4. origen-verificar.ps1  (compara, no copia)
                                                    5. destino-revertir.ps1  → deja todo como estaba
```

**¿Por qué se copia "empujando" desde la PC vieja?** Windows no deja conectarse por red a cuentas **sin contraseña**. Si la PC vieja compartiera sus archivos, habría que ponerle contraseña o bajarle la seguridad. Así, la única que cambia es la PC nueva: su usuario recibe una contraseña temporal, que después se saca.

## Requisitos

- Las dos PC en la misma red. Wi-Fi alcanza; un cable al router es más rápido.
- Windows 10 u 11 en las dos, y acceso como administrador en la PC nueva.
- En la PC nueva, espacio libre de al menos el tamaño del perfil más un 20 %.
- Las dos PC **enchufadas y con la tapa abierta** durante la copia.

## Paso a paso

Descargá este repositorio en las **dos** PC (botón *Code → Download ZIP*, o `git clone`). Si Windows bloquea los scripts, en esa ventana de PowerShell corré antes:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

### 1. PC nueva: crear el usuario

En **PowerShell como administrador**, dentro de la carpeta `scripts`:

```powershell
.\destino-preparar.ps1 -Usuario NOMBRE -Administrador
```

> ⚠️ **No crees a mano una carpeta en `C:\Users`.** Una carpeta no es un usuario. Si ya existe `C:\Users\NOMBRE`, Windows arma el perfil en otra carpeta (`C:\Users\NOMBRE.EQUIPO`) y la copia termina en el lugar equivocado. El script frena si la encuentra.

Después: **cerrá sesión, entrá una vez con el usuario nuevo** (así Windows arma su perfil) y **cerrá esa sesión**. Si la persona usa OneDrive, es buen momento para iniciar sesión ahí, dejando la ubicación por defecto dentro de su perfil.

### 2. PC nueva: dejarla lista para recibir

Desde una cuenta administradora, con la sesión del usuario nuevo **cerrada**, corré el mismo comando otra vez:

```powershell
.\destino-preparar.ps1 -Usuario NOMBRE -Administrador
```

Te va a pedir una **contraseña temporal**: anotala, se usa una sola vez. Al final muestra el **nombre de equipo** y la **IP** de la PC nueva.

### 3. PC vieja: copiar

Con la sesión del usuario a migrar, **cerrá todos los programas** (navegadores, Office, editores; revisá también los iconos junto al reloj). Lo que esté abierto no se copia. En **PowerShell normal**, sin administrador:

```powershell
.\origen-copiar.ps1 -IpDestino 192.168.1.50 -EquipoDestino PC-NUEVA
```

Te pide la contraseña temporal y arranca. Para ver el avance, abrí otra ventana:

```powershell
.\origen-progreso.ps1
```

Si se corta el Wi-Fi o se apaga algo, **volvé a correr `origen-copiar.ps1`**: sigue donde quedó.

**Códigos de salida de robocopy:** si es menor a 8, todo bien. Si da 8 o más (por ejemplo 11), algunos archivos fallaron. Casi siempre son archivos en uso, como cookies de navegadores o caches, y no hace falta hacer nada. Si es algo importante, cerrá el programa y repetí.

### 4. PC vieja: verificar

```powershell
.\origen-verificar.ps1 -IpDestino 192.168.1.50
```

Compara las dos PC sin copiar nada y muestra qué falta o qué es distinto, agrupado por carpeta.

### 5. PC nueva: deshacer los cambios temporales

En **PowerShell como administrador**:

```powershell
.\destino-revertir.ps1
```

Deja de compartir la carpeta, vuelve la red a Pública, cierra el firewall y saca la contraseña temporal. Opciones:
- `-MantenerContrasena`: deja la contraseña temporal puesta (después cambiala).
- `-MantenerSuspension`: deja la PC sin suspenderse con el cargador.

Recién después, entrá con el usuario migrado.

### 6. Programas

**Los programas no se migran copiando: hay que instalarlos de nuevo.** Su configuración sí viaja dentro de AppData. Para armar la lista:

```powershell
# En la PC vieja
.\origen-inventario-programas.ps1
# Copiá el CSV de la carpeta logs a la PC nueva, y ahí:
.\origen-inventario-programas.ps1 -Comparar ..\logs\programas-PC-VIEJA.csv
```

Instalá todo **con la sesión del usuario migrado**, para que quede en su perfil.

## Qué se copia

Todo el perfil (`C:\Users\<usuario>`): Escritorio, Documentos, Descargas, Imágenes, Música, Videos, carpetas ocultas como `.vscode` y similares, y **AppData**, que tiene la configuración de navegadores, editores, plantillas de Office, etc.

Los archivos quedan con las mismas carpetas y fechas. Los permisos **no** se copian: heredan los del usuario nuevo, que queda como dueño de todo.

## Qué se deja afuera y por qué

Son unos pocos GB de piezas internas de Windows que romperían el perfil nuevo o generarían conflictos. Están en [`scripts/comun.ps1`](scripts/comun.ps1).

| Qué | Por qué |
|---|---|
| `NTUSER.DAT`, `UsrClass.dat` (el registro del usuario) | Copiarlos entre PC o versiones de Windows rompe el perfil |
| `AppData\Local\Packages`, `AppData\Local\Microsoft\Windows`, `WindowsApps` | Datos de las apps de la Store y del shell. Romperían el menú Inicio y la búsqueda |
| `Protect`, `Credentials`, `Vault`, `Crypto` | Claves de cifrado de la PC vieja. Pisarían las del usuario nuevo |
| `OneDrive` y su configuración | Se sincroniza solo al iniciar sesión en la PC nueva |
| `AppData\Local\Temp` | Temporales |
| "Junctions" de compatibilidad (`Mis documentos`, `Menú Inicio`…) | No son carpetas reales y harían que la copia entre en un bucle |

## Limitaciones conocidas

- **Contraseñas y sesiones guardadas en navegadores** (Chrome, Edge, Firefox) están cifradas para la PC vieja y no abren en la nueva. Se recuperan **iniciando sesión en el navegador** para que sincronice. Marcadores, extensiones e historial sí pasan.
- **Configuración de Windows** (fondo de pantalla, barra de tareas, asociaciones de archivos) no se migra: vive en el registro del usuario, que se deja afuera a propósito.
- **Programas con licencia por equipo** (antivirus, Office por volumen, etc.) hay que reactivarlos desde la cuenta o la licencia de cada uno.
- Solo cuentas **locales** de Windows. Con cuentas de dominio o Microsoft Entra el método cambia.

## Problemas comunes

| Síntoma | Causa / solución |
|---|---|
| `destino-preparar` dice que la sesión está abierta | Cerrá sesión del usuario nuevo (bloquear no alcanza) |
| `origen-copiar` no puede abrir `\\IP\Migracion` | IP equivocada, contraseña temporal mal escrita, o `destino-preparar` no terminó. Probá `Test-NetConnection IP -Port 445` |
| Error 1326 o "credenciales" | El usuario no tiene contraseña: corré de nuevo el paso 2 |
| El porcentaje se queda quieto | Está pasando un archivo grande. Fijate en "Red enviando AHORA" |
| Muchos errores en Chrome, Edge o apps | Seguían abiertos en segundo plano. Cerralos y repetí la copia |

## Seguridad

- Los scripts no descargan nada, no envían datos a Internet y no borran archivos del usuario.
- Los logs (`logs/`) tienen nombres de tus archivos: están en `.gitignore` y no se suben a GitHub.
- La carpeta compartida es **solo** para el usuario migrado, con contraseña, y existe solo mientras dura la migración.
