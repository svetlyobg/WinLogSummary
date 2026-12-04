@echo off
rem Double-click to run. Optional arguments: days and language (en or bg), e.g.  Run.cmd 7 bg
set DAYS=%1
if "%DAYS%"=="" set DAYS=1
set REPORTLANG=%2
if "%REPORTLANG%"=="" set REPORTLANG=en
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Get-LogSummary.ps1" -Days %DAYS% -Language %REPORTLANG%
if errorlevel 1 pause
