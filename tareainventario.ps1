param(
    [switch]$InstallTask
)

$ErrorActionPreference = 'Stop'
 
$projectRoot = $PSScriptRoot
$backendDirectory = Join-Path $projectRoot 'backend'
$frontendDirectory = Join-Path $projectRoot 'frontend'
$pythonExecutable = Join-Path $projectRoot 'venv\Scripts\python.exe'
$commandProcessor = Join-Path $env:SystemRoot 'System32\cmd.exe'
$logDirectory = Join-Path $projectRoot 'logs'
New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null

function Get-EnvValue {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [string]$Name,
        [AllowEmptyString()]
        [string]$Default
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return $Default
    }

    foreach ($line in Get-Content -LiteralPath $Path) {
        $trimmed = $line.Trim()
        if ($trimmed -and -not $trimmed.StartsWith('#') -and $trimmed.StartsWith("$Name=")) {
            return $trimmed.Substring($Name.Length + 1).Trim()
        }
    }

    return $Default
}

$backendEnv = Join-Path $backendDirectory '.env'
$frontendEnv = Join-Path $frontendDirectory '.env'
$backendBindHost = Get-EnvValue -Path $backendEnv -Name 'BACKEND_BIND_HOST' -Default '0.0.0.0'
$backendPort = [int](Get-EnvValue -Path $backendEnv -Name 'BACKEND_PORT' -Default '8001')
$frontendPort = [int](Get-EnvValue -Path $frontendEnv -Name 'VITE_FRONTEND_PORT' -Default '5173')

$pythonExecutable = Get-EnvValue -Path $backendEnv -Name 'PYTHON_EXECUTABLE' -Default $pythonExecutable
$npmCommand = Get-EnvValue -Path $backendEnv -Name 'NPM_COMMAND' -Default ''
if (-not $npmCommand) {
    $npmCommand = (Get-Command npm.cmd -ErrorAction SilentlyContinue | Select-Object -First 1).Source
}

if (-not (Test-Path -LiteralPath $pythonExecutable -PathType Leaf)) {
    throw "No se encontro el ejecutable de Python: $pythonExecutable"
}

if (-not (Test-Path -LiteralPath $npmCommand -PathType Leaf)) {
    throw "No se encontro npm: $npmCommand"
}

if ($InstallTask) {
    $scheduledTaskName = 'HP Inventario - Servidores de desarrollo'
    $currentIdentity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $currentPrincipal = New-Object System.Security.Principal.WindowsPrincipal($currentIdentity)
    if (-not $currentPrincipal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Abre PowerShell como administrador para registrar una tarea que se ejecute como SYSTEM.'
    }

    $powershellExecutable = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

    if (-not (Test-Path -LiteralPath $powershellExecutable -PathType Leaf)) {
        throw "No se encontro Windows PowerShell: $powershellExecutable"
    }

    $action = New-ScheduledTaskAction `
        -Execute $powershellExecutable `
        -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" `
        -WorkingDirectory $projectRoot
    $trigger = New-ScheduledTaskTrigger -AtStartup
    $principal = New-ScheduledTaskPrincipal `
        -UserId 'SYSTEM' `
        -LogonType ServiceAccount `
        -RunLevel Highest
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew

    Register-ScheduledTask `
        -TaskName $scheduledTaskName `
        -Action $action `
        -Trigger $trigger `
        -Principal $principal `
        -Settings $settings `
        -Description 'Inicia los servidores de desarrollo Django y Vite al arrancar Windows como SYSTEM.' `
        -Force | Out-Null

    Start-ScheduledTask -TaskName $scheduledTaskName
    Write-Host "Tarea '$scheduledTaskName' registrada para iniciar Windows como SYSTEM y ejecutada ahora."
    return
}
 
function Test-PortInUse {
    param([int]$Port)
    return [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
}
 
if (-not (Test-PortInUse -Port $backendPort)) {
    Start-Process -FilePath $pythonExecutable `
        -ArgumentList @('manage.py', 'runserver', "${backendBindHost}:$backendPort", '--noreload') `
        -WorkingDirectory $backendDirectory -WindowStyle Hidden `
        -RedirectStandardOutput (Join-Path $logDirectory 'backend.log') `
        -RedirectStandardError (Join-Path $logDirectory 'backend.err.log')
}
 
if (-not (Test-PortInUse -Port $frontendPort)) {
    Start-Process -FilePath $commandProcessor `
        -ArgumentList @('/c', "`"$npmCommand`" run dev") `
        -WorkingDirectory $frontendDirectory -WindowStyle Hidden `
        -RedirectStandardOutput (Join-Path $logDirectory 'frontend.log') `
        -RedirectStandardError (Join-Path $logDirectory 'frontend.err.log')
}