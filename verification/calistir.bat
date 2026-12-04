@echo off
call C:\Xilinx\2025.1\Vivado\settings64.bat
cd /d %~dp0
echo === 1/2 Simulasyon testleri (xsim) ===
python run_all.py C:\llm_codes --tool xsim
echo === 2/2 PPA (Vivado sentez + place/route) ===
call vivado -mode batch -source vivado_ppa.tcl -tclargs C:/llm_codes
echo.
echo BITTI. Sonuclar: C:\llm_bench\results.csv ve C:\llm_codes\ppa_results.csv
pause
