@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"
title Set up picture-to-pose (free, one time)
echo This installs Google's free MediaPipe pose reader for the studio's Beta tab.
echo.
set "PY="
rem MediaPipe needs Python 3.9 - 3.12. Prefer 3.12, then 3.11, 3.10.
for %%V in (3.12 3.11 3.10 3.9) do (
  if not defined PY (
    py -%%V -c "import sys" >nul 2>nul && set "PY=%%V"
  )
)
if not defined PY (
  echo Couldn't find Python 3.9 - 3.12.
  echo Install Python 3.12 from https://www.python.org/downloads/  ^(tick "Add python.exe to PATH"^), then run this again.
  pause
  exit /b 1
)
echo Using Python !PY!
py -!PY! -m pip install --upgrade pip
py -!PY! -m pip install --upgrade mediapipe pillow numpy
if errorlevel 1 (
  echo.
  echo The install failed - see the messages above.
  pause
  exit /b 1
)
py -!PY! -c "import sys; print(sys.executable)" > python_path.txt
py -!PY! "%~dp0pose_from_picture.py" --setup
if errorlevel 1 (
  echo Setup didn't finish - see above.
  pause
  exit /b 1
)
echo.
echo Done. In the studio: Beta tab ^> Choose a picture...
pause
