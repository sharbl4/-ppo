# Запуск всех headless-тестов (tests/test_*.gd). Запускается из run_all.bat.
# Тесты, которые принимают скорость игры, идут на каждой скорости из -Speeds (по умолчанию 1.2 и 1.6),
# остальные — один раз. По каждому запуску — «ок» или «ПРОВАЛ», в конце итог.
# Код выхода 0 — всё зелёное, 1 — есть провалы.
# Тесты физики идут с --fixed-fps 60: кадры без ожидания настоящего времени, результат тот же, но быстрее.
# Тесты, которые смотрят на настоящие часы (заставка, проявление строк, пульс кольца бонуса), идут в реальном времени.
# Если Godot висит дольше $TimeoutSeconds, завершается только его процесс (по PID).
param([string[]]$Speeds = @('1.2', '1.6'), [string]$Only = '')

$TimeoutSeconds = 180
$godot = 'D:\Godot\Godot_v4.4.1-stable_win64_console.exe'
if ($env:GODOT) { $godot = $env:GODOT }
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

if (-not (Test-Path $godot)) {
    Write-Host "Не найден Godot: $godot (можно указать путь в переменной GODOT)"
    exit 2
}

$log = Join-Path ([System.IO.Path]::GetTempPath()) 'try_to_leave_omsk_tests.txt'
$passed = 0
$failed = 0
$tests = Get-ChildItem (Join-Path $PSScriptRoot 'test_*.gd') | Sort-Object Name
if ($Only) { $tests = $tests | Where-Object { $_.BaseName -like "*$Only*" } }

foreach ($test in $tests) {
    $text = Get-Content $test.FullName -Raw -Encoding UTF8
    $runs = @('')
    if ($text.Contains('get_cmdline_user_args')) { $runs = $Speeds }
    $realTime = $text.Contains('Time.get_ticks_msec') -or $test.BaseName -eq 'test_settings'
    foreach ($speed in $runs) {
        $arguments = @('--headless', '--path', "`"$project`"")
        if (-not $realTime) { $arguments += @('--fixed-fps', '60') }
        $arguments += @('-s', "tests/$($test.Name)")
        if ($speed) { $arguments += @('--', $speed) }
        $label = $test.BaseName
        if ($speed) { $label = "$label $speed" }
        $process = Start-Process -FilePath $godot -ArgumentList $arguments -NoNewWindow -PassThru `
            -RedirectStandardOutput $log -RedirectStandardError "$log.err"
        # Без этого PowerShell 5.1 не отдаёт ExitCode у процесса из Start-Process
        $null = $process.Handle
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            # Завершаем только свой процесс и его дочерний (console.exe запускает Godot.exe)
            & taskkill.exe /PID $process.Id /T /F | Out-Null
            Write-Host "ПРОВАЛ  $label — завис дольше $TimeoutSeconds с"
            $failed += 1
            continue
        }
        $output = Get-Content $log -Encoding UTF8
        $scriptErrors = $output | Where-Object { $_ -match 'SCRIPT ERROR' }
        if ($process.ExitCode -eq 0 -and -not $scriptErrors) {
            Write-Host "ок      $label"
            $passed += 1
        } else {
            Write-Host "ПРОВАЛ  $label (код $($process.ExitCode))"
            $output | Where-Object { $_ -match 'ПРОВАЛ|SCRIPT ERROR' } | Select-Object -First 10 |
                ForEach-Object { Write-Host "        $_" }
            $failed += 1
        }
    }
}

Write-Host ''
Write-Host "Итого: ок $passed, провалов $failed"
if ($failed -gt 0) { exit 1 }
exit 0
