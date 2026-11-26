# Copiar y restaurar la base de datos PostgreSQL

Esta guía sirve para guardar una copia de `hp_dispositivos` en un archivo y restaurarla en otro equipo o servidor Windows. El respaldo incluye la estructura y los datos de la base de datos, pero no incluye el proyecto, `backend\.env` ni los archivos de PostgreSQL.

## Requisitos

- PostgreSQL instalado y en ejecución en el equipo de origen y en el de destino.
- Las herramientas `pg_dump.exe`, `pg_restore.exe`, `psql.exe`, `createdb.exe` y `dropdb.exe`. Normalmente están en `C:\Program Files\PostgreSQL\<versión>\bin`.
- Acceso a la base de datos y permisos para respaldarla. En los ejemplos se usa el usuario administrador `postgres`.

Usa herramientas de la misma versión mayor que el servidor o de una versión posterior compatible. Si PostgreSQL está instalado en otra ruta, cambia `$PgBin` en los ejemplos.

## 1. Crear el respaldo en el equipo de origen

Abre PowerShell y ejecuta:

```powershell
$PgBin = "C:\Program Files\PostgreSQL\18\bin"
$Backup = Join-Path (Get-Location) ("hp_dispositivos_{0}.dump" -f (Get-Date -Format "yyyyMMdd_HHmm"))

& "$PgBin\pg_dump.exe" -h localhost -p 5432 -U postgres -W -F c -d hp_dispositivos -f $Backup
if ($LASTEXITCODE -ne 0) { throw "No se pudo crear el respaldo." }

Write-Host "Respaldo creado en: $Backup"
```

`-W` solicita la contraseña sin guardarla en el comando. El archivo `.dump` usa el formato personalizado de PostgreSQL, adecuado para `pg_restore`.

## 2. Copiar el archivo al equipo de destino

Transfiere el `.dump` mediante una carpeta compartida, USB u otro medio seguro. Comprueba que el archivo llegó completo y anota su ruta, por ejemplo:

```text
D:\Respaldos\hp_dispositivos_20261126_1637.dump
```

## 3. Preparar PostgreSQL en el equipo de destino

Instala/inicia PostgreSQL y asegúrate de que `backend\.env` vaya a apuntar a este servidor y base de datos.

Si el rol `hp_app` aún no existe, créalo y asígnale una contraseña desde `psql`:

```powershell
$PgBin = "C:\Program Files\PostgreSQL\18\bin"
& "$PgBin\psql.exe" -h localhost -p 5432 -U postgres -W -d postgres
```

En la consola interactiva de `psql`, ejecuta:

```sql
CREATE ROLE hp_app LOGIN;
\password hp_app
\q
```

Si el rol ya existe, no ejecutes `CREATE ROLE`; entra a `psql` y ejecuta `\password hp_app` para establecer su contraseña. Usa esa misma contraseña en `backend\.env` como `DB_PASSWORD`.

Crea una base de datos vacía propiedad de la aplicación:

```powershell
& "$PgBin\createdb.exe" -h localhost -p 5432 -U postgres -W -O hp_app hp_dispositivos
if ($LASTEXITCODE -ne 0) { throw "No se pudo crear la base de datos." }
```

Si el nombre de la base ya existe, no restaures encima sin revisar la sección **Reemplazar una base existente**.

## 4. Restaurar el respaldo

Define la ruta real del archivo transferido y restáuralo en la base vacía:

```powershell
$PgBin = "C:\Program Files\PostgreSQL\18\bin"
$Backup = "D:\Respaldos\hp_dispositivos_20261126_1637.dump"

& "$PgBin\pg_restore.exe" -h localhost -p 5432 -U hp_app -W --no-owner --dbname=hp_dispositivos $Backup
if ($LASTEXITCODE -ne 0) { throw "La restauración terminó con errores." }
```

## 5. Configurar y comprobar la aplicación

En el equipo de destino, verifica estos valores en `backend\.env`:

```ini
DB_NAME=hp_dispositivos
DB_USER=hp_app
DB_PASSWORD=la_contraseña_del_rol_hp_app
DB_HOST=localhost
DB_PORT=5432
```

Desde la raíz del proyecto, comprueba la conexión:

```powershell
.\venv\Scripts\python.exe backend\manage.py check
.\venv\Scripts\python.exe backend\manage.py showmigrations
```

Luego inicia o reinicia el backend y comprueba la aplicación. El respaldo ya contiene las tablas y migraciones registradas; no es necesario ejecutar `migrate` para completar la restauración. Ejecútalo solo si la versión del código desplegado requiere migraciones pendientes.

## Reemplazar una base existente

Restaurar sobre una base que ya tiene tablas puede provocar conflictos. La opción recomendada es hacer primero un respaldo de la base destino y restaurar en una base nueva. Si necesitas reemplazar `hp_dispositivos`, detén la aplicación, confirma que tienes una copia válida y que puedes perder los datos actuales antes de borrar o recrear esa base.

## Errores frecuentes

- **`pg_dump` o `pg_restore` no se reconoce:** usa la ruta completa a `...\PostgreSQL\<versión>\bin\...exe`, como en los ejemplos.
- **Contraseña/autenticación fallida:** confirma usuario, contraseña, host y puerto; `-W` hace que la herramienta vuelva a solicitarla.
- **No se puede conectar:** verifica que el servicio PostgreSQL esté iniciado y que `DB_HOST` y `DB_PORT` correspondan al servidor destino.
- **La base no existe o no está vacía:** créala con `createdb` antes de restaurar; para reemplazar una existente, sigue la advertencia anterior.
