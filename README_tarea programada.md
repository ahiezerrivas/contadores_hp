# Iniciar el proyecto con el Programador de tareas de Windows

Esta guía configura el inicio automático del backend Django y del frontend Vite
usando `tareainventario.ps1`, ubicado en la raíz del proyecto. El script toma
las rutas del proyecto desde su propia ubicación y lee los puertos y hosts de
`backend\.env` y `frontend\.env`.

> Este flujo es para desarrollo o uso interno. Inicia Django con `runserver`
> y Vite con `npm run dev`; no es un despliegue de producción. Para IIS y
> Waitress, consulta `README_IIS_NSSM.md`.

## Requisitos

- Python y las dependencias del backend instaladas en `venv`.
- Node.js y npm instalados y disponibles en `PATH`.
- PostgreSQL y SQL Server HP Web Jetadmin accesibles según los valores de
  `backend\.env`.
- Los archivos `backend\.env` y `frontend\.env` configurados. Como referencia,
  el proyecto incluye `backend\.env.example` y `frontend\.env.example`.

En `backend\.env`, revisa especialmente:

```ini
DEBUG=True
APP_HOST=localhost
BACKEND_BIND_HOST=0.0.0.0
BACKEND_PORT=8001
FRONTEND_PORT=5173
DB_HOST=localhost
DB_PORT=5432
HPWJA_SERVER=localhost\HPWJA
```

En `frontend\.env`:

```ini
VITE_API_URL=/api
VITE_API_HOST=127.0.0.1
VITE_API_PORT=8001
VITE_FRONTEND_HOST=0.0.0.0
VITE_FRONTEND_PORT=5173
```

Al mover el proyecto a otro equipo, ajusta las direcciones, puertos y datos de
conexión que correspondan en esos `.env`. El script también admite
`PYTHON_EXECUTABLE` y `NPM_COMMAND` en `backend\.env` si los ejecutables no
están en las ubicaciones habituales o en `PATH`.

Las líneas deben tener el formato `NOMBRE=valor` (sin espacios alrededor de
`=` ni comentarios al final de la línea), porque el lanzador de PowerShell
lee directamente esos valores.

## Probar el lanzador manualmente

Abre PowerShell con la misma cuenta que usarás para la tarea y ejecuta desde
cualquier directorio:

```powershell
& "C:\ruta\al\proyecto\tareainventario.ps1"
```

Reemplaza la ruta por la ubicación real del proyecto. El script comprueba que
Python y npm existan, y lanza los servidores en segundo plano si sus puertos
están libres. Los registros se guardan en `logs\backend.log`,
`logs\backend.err.log`, `logs\frontend.log` y `logs\frontend.err.log`, dentro
de la raíz del proyecto.

Comprueba el frontend en `http://localhost:5173` y la API a través de
`http://localhost:5173/api/`. Si cambiaste los puertos en los `.env`, usa los
valores configurados.

> Si un puerto ya está ocupado, el script omite el servidor correspondiente;
> no comprueba si el proceso que ocupa ese puerto pertenece a este proyecto.
> Revisa el proceso antes de detenerlo o liberar el puerto.

## Crear la tarea programada

1. Abre **Programador de tareas** de Windows y selecciona **Crear tarea**.
2. En **General**:
   - Nombre: `HP Inventario - Servidores de desarrollo`.
   - Selecciona la cuenta de Windows que tiene acceso al proyecto y a las
     bases de datos.
   - Para ejecutarla al iniciar Windows sin iniciar sesión, selecciona
     **Ejecutar tanto si el usuario inició sesión como si no**.
   - No uses `SYSTEM` salvo que hayas configurado y probado explícitamente el
     acceso de esa cuenta al proyecto, Python, npm y las bases de datos.
3. En **Desencadenadores**, crea uno **Al iniciar el sistema**. También puedes
   agregar uno **Al iniciar sesión** si ese comportamiento se ajusta mejor.
4. En **Acciones**, crea una acción **Iniciar un programa**:
   - Programa o script:
     `C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`
   - Agregar argumentos:
     `-NoProfile -ExecutionPolicy Bypass -File "C:\ruta\al\proyecto\tareainventario.ps1"`
   - Iniciar en:
     `C:\ruta\al\proyecto`
5. Guarda la tarea. Si Windows lo solicita, ingresa la contraseña de la cuenta.
6. Haz clic derecho en la tarea y selecciona **Ejecutar** para probarla.

Sustituye `C:\ruta\al\proyecto` en los argumentos y en **Iniciar en** por la
ruta real. La cuenta de la tarea necesita permisos de lectura y ejecución en
el proyecto, además de escritura en la carpeta `logs`.

## Consultar el estado

```powershell
Get-ScheduledTask -TaskName 'HP Inventario - Servidores de desarrollo' |
  Select-Object TaskName, State,
    @{Name='Usuario'; Expression={$_.Principal.UserId}}

Get-ScheduledTaskInfo -TaskName 'HP Inventario - Servidores de desarrollo' |
  Select-Object LastRunTime, LastTaskResult
```

La tarea solo lanza los procesos y luego puede aparecer como `Ready`; eso no
significa que los servidores se hayan detenido. Un `LastTaskResult` igual a
`0` indica que la acción terminó correctamente, pero confirma también los
registros y que la aplicación responda.

## Pausar el inicio automático

Deshabilitar la tarea impide futuros inicios, pero no detiene los procesos que
ya están ejecutándose:

```powershell
Disable-ScheduledTask -TaskName 'HP Inventario - Servidores de desarrollo'
```

Para detener manualmente un servidor, primero identifica el proceso que ocupa
el puerto configurado y verifica su ruta y línea de comandos:

```powershell
$ports = 8001, 5173
Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
  Where-Object { $_.LocalPort -in $ports } |
  ForEach-Object {
    Get-CimInstance Win32_Process -Filter "ProcessId = $($_.OwningProcess)" |
      Select-Object ProcessId, Name, ExecutablePath, CommandLine
  } |
  Sort-Object ProcessId -Unique
```

Si confirmas que un proceso corresponde a este proyecto, detenlo por su PID:

```powershell
Stop-Process -Id 1234
```

Reemplaza `1234` por el PID confirmado. No detengas un proceso solo porque
ocupa el puerto: podría pertenecer a otra aplicación.

## Volver a iniciar

Habilita la tarea para futuros inicios de Windows:

```powershell
Enable-ScheduledTask -TaskName 'HP Inventario - Servidores de desarrollo'
```

Para iniciarla inmediatamente sin reiniciar:

```powershell
Start-ScheduledTask -TaskName 'HP Inventario - Servidores de desarrollo'
```
