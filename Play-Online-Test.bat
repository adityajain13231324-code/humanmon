@echo off
setlocal EnableExtensions
rem Try online play on one PC: starts the HUMANMON room server, then two game windows that use it.
rem The second window plays from its own save (online_friend.json), so your real save is never touched by it.
rem Needs Node.js (nodejs.org). Close the "HUMANMON room server" window when you're done.
for %%D in ("%~dp0.") do set "PROJECT=%%~fD"
where node >nul 2>nul
if errorlevel 1 goto no_node
if not exist "%PROJECT%\tools\online_server\node_modules\ws" (
  pushd "%PROJECT%\tools\online_server"
  call npm install --no-audit --no-fund
  popd
)
start "HUMANMON room server" /d "%PROJECT%\tools\online_server" cmd /k node server.js
timeout /t 2 /nobreak >nul
call "%PROJECT%\Play-Humanmon.bat" -- --online-server=http://localhost:8080
timeout /t 3 /nobreak >nul
call "%PROJECT%\Play-Humanmon.bat" -- --online-server=http://localhost:8080 --save-file=online_friend
exit /b 0

:no_node
echo Node.js is needed to run the room server on this PC.
echo Install it from https://nodejs.org (the LTS version), then run this again.
pause
exit /b 1
