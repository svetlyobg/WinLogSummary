@echo off
rem Double-click to run. Optional argument: number of days, e.g.  Run.cmd 7
set DAYS=%1
if "%DAYS%"=="" set DAYS=1
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Get-LogSummary.ps1" -Days %DAYS%
if errorlevel 1 pause
