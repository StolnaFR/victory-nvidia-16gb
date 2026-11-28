@echo off
rem Sets a fixed 48 GB page file on C: for GTA VI on this 16 GB PC. Run ONCE, as administrator, then reboot.
rem Why: with 16 GB of RAM the layer maps ~22 GB of the title's data. At the 2026-11-28 crashes Windows had
rem ~611 MB of RAM free and 96 percent of its committed memory used: the layer could not allocate upload
rem buffers (0x8007000E) and then the graphics driver faulted (nvwgf2umx.dll+0x332113). The page file is
rem what raises that committed-memory limit; 24576 MB was not enough.
setlocal
net session >nul 2>&1
if errorlevel 1 (
  echo This needs administrator rights: right-click SET-PAGEFILE.cmd, then "Run as administrator".
  pause
  exit /b 1
)
echo Setting a fixed 49152 MB page file on C: ...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $cs=Get-CimInstance Win32_ComputerSystem; if ($cs.AutomaticManagedPagefile) { $cs | Set-CimInstance -Property @{AutomaticManagedPagefile=$false} }; $s=Get-CimInstance Win32_PageFileSetting | Where-Object { $_.Name -like 'C:*' } | Select-Object -First 1; if ($s) { $s | Set-CimInstance -Property @{InitialSize=49152; MaximumSize=49152} } else { New-CimInstance -ClassName Win32_PageFileSetting -Property @{Name='C:\pagefile.sys'; InitialSize=49152; MaximumSize=49152} | Out-Null }; Get-CimInstance Win32_PageFileSetting | Format-Table Name,InitialSize,MaximumSize -AutoSize"
if errorlevel 1 (
  echo Could not change the page file automatically. Do it by hand: sysdm.cpl, Advanced,
  echo Performance Settings, Advanced, Virtual memory Change, custom size 49152 MB on C:.
  pause
  exit /b 1
)
echo.
echo Done. Restart Windows, then run: PLAY_FRAMEGEN.cmd check   (it should show 49152 Mo)
pause
