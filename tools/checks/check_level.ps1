# Проверка уровней для Windows без bash. Запускается из check_level.bat.
# Аргументы: пути к уровням (levels\sandbox\level_sandbox.tscn, .json или res://...).
# Без аргументов проверяет все levels\**\level_*.tscn и level_*.json, кроме папки levels\template
# (шаблон и хост JSON-уровней level_runtime.tscn — это не уровни).
# Если Godot висит дольше $TimeoutSeconds, завершается только его процесс (по PID).
param([string[]]$Levels)

$TimeoutSeconds = 90
if ($env:CHECK_LEVEL_TIMEOUT) { $TimeoutSeconds = [int]$env:CHECK_LEVEL_TIMEOUT }
$godot = 'D:\Godot\Godot_v4.4.1-stable_win64_console.exe'
if ($env:GODOT) { $godot = $env:GODOT }
$project = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

if (-not (Test-Path $godot)) {
    Write-Host "Не найден Godot: $godot (можно указать путь в переменной GODOT)"
    exit 2
}

if (-not $Levels) {
    $Levels = Get-ChildItem (Join-Path $project 'levels') -Include 'level_*.tscn', 'level_*.json' -Recurse |
        Where-Object { $_.Directory.Name -ne 'template' } |
        ForEach-Object { 'res://' + $_.FullName.Substring($project.Length).TrimStart('\').Replace('\', '/') }
}

# Путь к уровню -> res://...
function ConvertTo-ResPath([string]$path) {
    if ($path.StartsWith('res://')) { return $path }
    $full = $path
    if (Test-Path $path) { $full = (Resolve-Path $path).Path }
    elseif (Test-Path (Join-Path $project $path)) { $full = (Resolve-Path (Join-Path $project $path)).Path }
    if ($full.StartsWith($project, [StringComparison]::OrdinalIgnoreCase)) {
        return 'res://' + $full.Substring($project.Length).TrimStart('\', '/').Replace('\', '/')
    }
    return $full.Replace('\', '/')
}

$result = 0
foreach ($level in $Levels) {
    $res = ConvertTo-ResPath $level
    $arguments = @('--headless', '--path', "`"$project`"", '-s', 'tools/checks/check_level.gd', '--', "`"$res`"")
    $process = Start-Process -FilePath $godot -ArgumentList $arguments -NoNewWindow -PassThru
    # Без этого PowerShell 5.1 не отдаёт ExitCode у процесса из Start-Process
    $null = $process.Handle
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        # Завершаем только свой процесс и его дочерний (console.exe запускает Godot.exe)
        & taskkill.exe /PID $process.Id /T /F | Out-Null
        Write-Host "ОШИБКА: проверка $res зависла дольше $TimeoutSeconds с, процесс $($process.Id) завершён"
        $result = 1
        continue
    }
    if ($process.ExitCode -ne 0) { $result = 1 }
    Write-Host ''
}
exit $result
