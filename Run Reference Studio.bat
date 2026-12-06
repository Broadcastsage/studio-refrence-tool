@echo off
setlocal EnableDelayedExpansion
title Reference Studio
cd /d "%~dp0"
set "APP=%~dp0app"

rem ---- Use the local Godot, or look for another installed copy ----
set "GODOT=%~dp0godot.exe"
if not exist "!GODOT!" set "GODOT="
if not defined GODOT if exist "godot_path.txt" set /p GODOT=<"godot_path.txt"
if defined GODOT if not exist "!GODOT!" set "GODOT="

if not defined GODOT (
  for /f "delims=" %%G in ('where godot 2^>nul') do if not defined GODOT set "GODOT=%%G"
)
if not defined GODOT (
  echo Looking for Godot, this only happens once...
  for %%D in ("%USERPROFILE%\Desktop" "%OneDrive%\Desktop" "%USERPROFILE%\Downloads" "%LOCALAPPDATA%\Programs" "%ProgramFiles%\Godot" "%ProgramFiles%" "%ProgramFiles(x86)%\Steam\steamapps\common\Godot Engine" "C:\Godot") do (
    if not defined GODOT if exist "%%~D" (
      for /f "delims=" %%G in ('dir /s /b "%%~D\Godot*.exe" 2^>nul ^| findstr /i /v "console"') do if not defined GODOT set "GODOT=%%G"
    )
  )
)
if not defined GODOT (
  echo.
  echo Couldn't find Godot automatically.
  echo Drag your Godot .exe into this window and press Enter:
  set /p GODOT=
  set "GODOT=!GODOT:"=!"
)
if not exist "!GODOT!" (
  echo Godot not found at "!GODOT!". Install Godot 4.5+ from godotengine.org and try again.
  pause
  exit /b 1
)
> "godot_path.txt" echo !GODOT!

rem ---- First run (or after an update): let Godot prepare the project ----
if not exist "%APP%\.godot\global_script_class_cache.cfg" (
  echo Preparing the studio for first run...
  start "" /wait "!GODOT!" --headless --path "%APP%" --editor --import --quit
)

rem ---- Launch ----
start "" "!GODOT!" --path "%APP%"
exit /b 0
