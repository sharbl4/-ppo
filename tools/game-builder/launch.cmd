@echo off
where pyw >nul 2>nul
if not errorlevel 1 (
    start "" pyw -3 "%~dp0app.py" %*
    exit /b
)
where pythonw >nul 2>nul
if not errorlevel 1 (
    start "" pythonw "%~dp0app.py" %*
    exit /b
)
echo Install Python 3.10+ with Tcl/Tk and add it to PATH.
pause
