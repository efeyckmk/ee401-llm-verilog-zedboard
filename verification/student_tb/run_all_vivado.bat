@echo off
setlocal enabledelayedexpansion
call C:\Xilinx\2025.1\Vivado\settings64.bat
cd /d "%~dp0"
if not exist build mkdir build
if not exist logs mkdir logs
echo problem,design,errors> results.csv
for %%T in (tb\tb_*.v) do (
  set "p=%%~nT"
  set "p=!p:~3!"
  for %%M in (chatgpt gemini claude) do (
    call :run "%%~fT" "%~dp0..\..\llm_designs\%%M\%%M_!p!.v" %%M_!p! !p!
  )
  call :run "%%~fT" "%~dp0..\..\student_designs\my_!p!.v" my_!p! !p!
)
echo.
echo BITTI: results.csv
pause
exit /b

:run
if not exist "%~2" exit /b
set "name=%~3"
if exist "build\%name%" rmdir /s /q "build\%name%"
mkdir "build\%name%"
pushd "build\%name%"
call xvlog "%~1" "%~2" > "..\..\logs\%name%.log" 2>&1
if errorlevel 1 (
  popd
  echo %~4,%name%,COMPILE_ERROR>> results.csv
  echo %~4,%name%,COMPILE_ERROR
  exit /b
)
call xelab -debug off --timescale 1ns/1ps tb_%~4 -s snap >> "..\..\logs\%name%.log" 2>&1
call xsim snap -R >> "..\..\logs\%name%.log" 2>&1
popd
set "e=NO_RESULT"
for /f "tokens=3" %%E in ('findstr /c:"errors = " "logs\%name%.log"') do set "e=%%E"
echo %~4,%name%,!e!>> results.csv
echo %~4,%name%,!e!
exit /b
