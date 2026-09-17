@echo off
rem TMessage PostgreSQL (данные в server\pgdata)
set PG=%~dp0pg
set PDATA=%~dp0pgdata
if exist "%PDATA%\postmaster.pid" del /q "%PDATA%\postmaster.pid"
start "TMessage PG" /min "%PG%\bin\postgres.exe" -D "%PDATA%" -p 5433
echo TMessage PostgreSQL запускается на порту 5433...
