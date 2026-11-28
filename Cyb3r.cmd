@echo off
setlocal DisableDelayedExpansion

if not "%~3"=="" goto usage
set "cyb3r_language=auto"
if "%~2"=="" goto check_command
if /I not "%~1"=="setup" if /I not "%~1"=="controls" goto usage
if /I "%~2"=="en" set "cyb3r_language=en"
if /I "%~2"=="ru" set "cyb3r_language=ru"
if "%cyb3r_language%"=="auto" goto usage

:check_command
if "%~1"=="" goto check_powershell
if /I "%~1"=="setup" goto check_powershell
if /I "%~1"=="warm" goto check_powershell
if /I "%~1"=="controls" goto check_powershell
goto usage

:check_powershell
where.exe pwsh.exe >nul 2>&1
if errorlevel 1 goto missing_powershell
if /I "%~1"=="setup" goto setup
if /I "%~1"=="warm" goto warm
if /I "%~1"=="controls" goto controls
pwsh.exe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0scripts\start-cyb3r.ps1" -ChooseFiles
goto finished

:setup
pwsh.exe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0scripts\start-cyb3r.ps1" -Setup -ChooseFiles -Language %cyb3r_language%
goto finished

:warm
pwsh.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0scripts\start-cyb3r.ps1" -WarmOnly
goto finished

:controls
pwsh.exe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0scripts\edit-cyb3r-controls.ps1" -Language %cyb3r_language%

:finished
set "cyb3r_exit=%errorlevel%"
if not "%cyb3r_exit%"=="0" goto pause_and_exit
exit /b 0

:missing_powershell
echo PowerShell 7 is required. Install it and make pwsh.exe available on PATH. 1>&2
set "cyb3r_exit=1"
goto pause_and_exit

:usage
echo Usage: Cyb3r.cmd [setup [en^|ru]^|warm^|controls [en^|ru]] 1>&2
set "cyb3r_exit=2"

:pause_and_exit
pause
exit /b %cyb3r_exit%
