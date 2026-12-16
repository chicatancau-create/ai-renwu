@echo off
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul 2>&1
set VSLANG=1033
cl /c /nologo "%~dp0bad.cpp" > "%~dp0logB.txt" 2>&1
