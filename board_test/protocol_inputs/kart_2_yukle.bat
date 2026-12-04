@echo off
call C:\Xilinx\2025.1\Vivado\settings64.bat
cd /d %~dp0
call vivado -mode tcl -source program_all.tcl -nojournal -log program_all.log
pause
