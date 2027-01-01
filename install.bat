@echo off
rem Installs or updates everything. Double-click it: Windows asks for an administrator.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\install\install.ps1"
