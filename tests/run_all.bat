@echo off
rem Все headless-тесты: tests\run_all.bat (по каждому — ок или ПРОВАЛ, в конце итог).
rem Тесты со скоростью игры идут на 1.2 и 1.6; свои скорости: tests\run_all.bat -Speeds 1.0,1.4
rem Один тест: tests\run_all.bat -Only camera. Двойной клик — окно ждёт клавишу.
rem Godot берётся из D:\Godot\... или из переменной GODOT.
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_all.ps1" %*
set "CODE=%ERRORLEVEL%"
if "%~1"=="" pause
exit /b %CODE%
