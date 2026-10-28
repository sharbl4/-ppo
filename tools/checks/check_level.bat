@echo off
rem Проверка уровня: tools\checks\check_level.bat levels\sandbox\level_sandbox.tscn
rem Без аргументов (двойной клик) — все уровни levels\**\level_*.tscn (кроме шаблона), окно ждёт клавишу.
rem Godot берётся из D:\Godot\... или из переменной GODOT.
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0check_level.ps1" %*
set "CODE=%ERRORLEVEL%"
if "%~1"=="" pause
exit /b %CODE%
