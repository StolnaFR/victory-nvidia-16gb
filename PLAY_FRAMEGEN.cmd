@echo off
rem One-click GTA VI on VIctory-NVIDIA (DLSS + frame generation), tuned for this PC:
rem Ryzen 5 5500 (12 threads), GeForce RTX 4060 8 GB VRAM, 16 GB RAM. ASCII only.
rem   PLAY_FRAMEGEN.cmd          menu
rem   PLAY_FRAMEGEN.cmd 1..6     start that mode directly
rem   PLAY_FRAMEGEN.cmd check    only show paths, this PC and what is ready
rem   PLAY_FRAMEGEN.cmd warm     build the game's shaders and pipelines first (long), then mode 2
setlocal
set "PS1=%~dp0scripts\play-gta6-framegen.ps1"
set "PSH=powershell"
where pwsh >nul 2>nul && set "PSH=pwsh"
if not exist "%PS1%" (
  echo Not found: %PS1%
  pause
  exit /b 1
)
if /i "%~1"=="check" (
  %PSH% -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Check
  pause
  exit /b 0
)
if /i "%~1"=="warm" (
  echo Preloading the game's shaders and pipelines first, once; this can take hours. Then mode 2.
  %PSH% -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Mode 2 -Warm
  pause
  exit /b 0
)
if /i "%~1"=="lowres" (
  echo Scene 960x540 pour ce lancement, menu F1 inchange.
  %PSH% -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Mode 2 -LowRes
  pause
  exit /b 0
)
if /i "%~1"=="fast" (
  echo Scene 960x540 + reglages CPU mesures, pour ce lancement.
  %PSH% -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Mode 2 -LowRes -Fast
  pause
  exit /b 0
)
if /i "%~1"=="safe" (
  echo Scene 960x540 + lumiere a un seul rebond (interieurs non surexposes).
  %PSH% -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Mode 2 -LowRes -Safe
  pause
  exit /b 0
)
set "PICK=%~1"
if not "%PICK%"=="" goto :run

echo ================================================
echo   GTA VI - VIctory-NVIDIA, DLSS + frame generation
echo   Ryzen 5 5500 / RTX 4060 8 Go / 16 Go de RAM
echo ================================================
echo   1. PREMIER DEMARRAGE: Series S + DLSS Quality, 30 fps, sans FG
echo   2. RECOMMANDE: Series S + DLSS Quality + frame gen 2x, 60 fps
echo   3. PLUS RAPIDE: Series S + DLSS Performance + frame gen 2x
echo   4. SANS PLAFOND: Series S + DLSS Quality, sans frame gen
echo   5. Series X 1440p DLSS Performance + 2x  (trop lourd: 8 Go de VRAM)
echo   6. Series X 1440p DLSS Quality + 2x      (trop lourd: 32 Go conseilles)
echo   Q. Quit
echo.
echo   Lance d'abord le 1 pour verifier que le jeu charge, puis le 2.
echo   Anti-crash : attente memoire stable, garde RAM, fichier d'echange 48 Go (SET-PAGEFILE.cmd).
echo   Si ca plante encore : PLAY_FRAMEGEN.cmd warm (une fois, long), puis le 2.
echo.
choice /c 123456Q /n /m "Choose 1-6 or Q: "
if errorlevel 7 goto :end
if errorlevel 6 (set "PICK=6") else if errorlevel 5 (set "PICK=5") else if errorlevel 4 (set "PICK=4") else if errorlevel 3 (set "PICK=3") else if errorlevel 2 (set "PICK=2") else (set "PICK=1")

:run
echo.
%PSH% -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Mode %PICK%

:end
echo.
pause
