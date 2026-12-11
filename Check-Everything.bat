@echo off
rem Runs every HUMANMON test and writes check_report.txt (about 30 minutes).
rem Add --quick to skip the slowest animation tests.
cd /d "%~dp0"
python tools\check_everything.py %*
echo.
pause
