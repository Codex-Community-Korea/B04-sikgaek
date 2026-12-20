@echo off
setlocal
set "PYTHON_EXE=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
if exist "%PYTHON_EXE%" (
    "%PYTHON_EXE%" -I -B "%~dp0hasan_dialogue_server.py" --play
) else (
    python -I -B "%~dp0hasan_dialogue_server.py" --play
)
if errorlevel 1 pause
endlocal
