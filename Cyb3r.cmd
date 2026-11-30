@echo off
setlocal DisableDelayedExpansion

if not "%~3"=="" goto usage
set "cyb3r_language=auto"
if "%~2"=="" goto check_command
if /I "%~2"=="en" set "cyb3r_language=en"
if /I "%~2"=="ru" set "cyb3r_language=ru"
if "%cyb3r_language%"=="auto" goto usage

:check_command
if "%~1"=="" goto check_powershell
if /I "%~1"=="play" goto check_powershell
if /I "%~1"=="drive" goto check_powershell
if /I "%~1"=="setup" goto check_powershell
if /I "%~1"=="warm" goto check_powershell
if /I "%~1"=="warm-play" goto check_powershell
if /I "%~1"=="build" goto check_powershell
if /I "%~1"=="controls" goto check_powershell
goto usage

:check_powershell
where.exe pwsh.exe >nul 2>&1
if errorlevel 1 goto missing_powershell
set "cyb3r_mode="
if /I "%~1"=="play" set "cyb3r_mode=-Play"
if /I "%~1"=="drive" set "cyb3r_mode=-Play -StartDriving"
if /I "%~1"=="setup" set "cyb3r_mode=-Setup"
if /I "%~1"=="warm" set "cyb3r_mode=-WarmOnly"
if /I "%~1"=="warm-play" set "cyb3r_mode=-WarmAndPlay"
if /I "%~1"=="build" set "cyb3r_mode=-Build"
if /I "%~1"=="controls" goto controls
pwsh.exe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0scripts\start-cyb3r.ps1" -ChooseFiles %cyb3r_mode% -Language %cyb3r_language%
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
echo Usage: Cyb3r.cmd [play^|drive^|setup^|warm^|warm-play^|build^|controls] [en^|ru] 1>&2
set "cyb3r_exit=2"

:pause_and_exit
pause
exit /b %cyb3r_exit%
