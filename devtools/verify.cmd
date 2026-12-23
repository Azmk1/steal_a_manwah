@echo off
rem One-command headless verification gate for Steal a Manhwa Pack.
rem Runs verify.mjs: freshness, inspect_place.py, check_r15.mjs, check_spec_match.mjs, Lune tests, gate negative test,
rem Selene, luau-lsp type check and stylua --check. Flags: --fix, --only <check,...>
cd /d "%~dp0"
node verify.mjs %*
exit /b %ERRORLEVEL%
