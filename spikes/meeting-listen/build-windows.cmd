@echo off
setlocal
set "VC_ENV=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
if not exist "%VC_ENV%" exit /b 3
call "%VC_ENV%" >nul
if errorlevel 1 exit /b 4
cd /d "%~dp0"
if not exist target mkdir target
cl /nologo /utf-8 /std:c++17 /EHsc /W4 windows-endpoint-probe.cpp /Fo:target\windows-endpoint-probe.obj /Fe:target\windows-endpoint-probe.exe /link ole32.lib
if errorlevel 1 exit /b %errorlevel%
cl /nologo /utf-8 /std:c++17 /EHsc /W4 windows-dual-capture-probe.cpp /Fo:target\windows-dual-capture-probe.obj /Fe:target\windows-dual-capture-probe.exe /link ole32.lib
exit /b %errorlevel%
