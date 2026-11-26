@echo off
setlocal
set "VC_ENV=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
if not exist "%VC_ENV%" exit /b 3
call "%VC_ENV%" >nul
if errorlevel 1 exit /b 4
cd /d "%~dp0"
set "ASR=target\asr\sherpa-onnx-v2.0.1-win-x64-shared-MD-Release-no-tts"
if not exist "%ASR%\include\sherpa-onnx\c-api\c-api.h" exit /b 5
cl /nologo /utf-8 /std:c++17 /EHsc /W4 /I "%ASR%\include" windows-dual-public-asr.cpp /Fo:target\asr\windows-dual-public-asr.obj /Fe:"%ASR%\lib\windows-dual-public-asr.exe" /link /LIBPATH:"%ASR%\lib" sherpa-onnx-c-api.lib bcrypt.lib
exit /b %errorlevel%
