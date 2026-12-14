@echo off
setlocal
cd /d "%~dp0"
set "PACKAGE_VERSION="
for /f %%V in ('powershell.exe -NoProfile -Command "([version]([xml](Get-Content -Raw -LiteralPath 'src\cascadia\CascadiaPackage\Package-Dev.appxmanifest')).Package.Identity.Version).ToString(4)"') do set "PACKAGE_VERSION=%%V"
if not defined PACKAGE_VERSION exit /b 1
set SIGNTOOL="C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\signtool.exe"
for %%A in (x64 ARM64) do (
    %SIGNTOOL% sign /fd SHA256 /p "" /f cert\SWETerminalDev.pfx "src\cascadia\CascadiaPackage\AppPackages\CascadiaPackage_%PACKAGE_VERSION%_%%A_Test\CascadiaPackage_%PACKAGE_VERSION%_%%A.msix"
    if errorlevel 1 exit /b 1
)
