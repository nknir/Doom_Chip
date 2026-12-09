@echo off
setlocal
pushd "%~dp0"
if not exist ".venv\Scripts\python.exe" (
    py -m venv .venv
    if errorlevel 1 goto failed
)
".venv\Scripts\python.exe" -m pip install -r requirements.txt
if errorlevel 1 goto failed
echo.
echo Setup complete. Open START_KEYBOARD.bat or START_FPGA.bat.
pause
popd
exit /b 0
:failed
echo.
echo Setup failed. Read the error above. Python 3.11 or newer is required.
pause
popd
exit /b 1
