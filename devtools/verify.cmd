@echo off
rem One-command headless verification for Steal a Manhwa Pack.
rem Runs inspect_place.py, the Lune logic tests, and Selene.
cd /d "%~dp0"
node verify.mjs
exit /b %ERRORLEVEL%
