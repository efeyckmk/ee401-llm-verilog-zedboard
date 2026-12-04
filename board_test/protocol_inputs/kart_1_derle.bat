@echo off
call C:\Xilinx\2025.1\Vivado\settings64.bat
cd /d %~dp0
call vivado -mode batch -source build_all.tcl -nojournal -log build_all.log
echo BITTI. Sonuc: build\summary.csv
pause
