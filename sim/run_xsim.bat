@echo off
setlocal
where xvhdl >nul 2>nul
if errorlevel 1 (
  if exist "D:\Xilinx\Vivado\2022.2\settings64.bat" call "D:\Xilinx\Vivado\2022.2\settings64.bat"
)
where xvhdl >nul 2>nul || (echo Load Vivado settings64.bat first. & exit /b 1)
pushd "%~dp0" || exit /b 1
if not exist work mkdir work
cd work || goto fail
if exist tb_oledfb_ip.log del /q tb_oledfb_ip.log
if exist tb_oledfb_ip.log goto fail
call xvhdl --2008 "../../rtl/oledfb_ip_v1_0_S00_AXI.vhd" "../../rtl/oledfb_ip_v1_0.vhd" "../../tb/tb_oledfb_ip.vhd"
if errorlevel 1 goto fail
call xelab work.tb_oledfb_ip -s oledfb_snapshot -debug typical
if errorlevel 1 goto fail
call xsim oledfb_snapshot -runall -log tb_oledfb_ip.log
if errorlevel 1 goto fail
findstr /L /C:"PASS AXI:" tb_oledfb_ip.log >nul || goto fail
findstr /I /C:"Failure:" /C:"Fatal:" /C:"ERROR:" tb_oledfb_ip.log >nul && goto fail
echo PASS: tb_oledfb_ip
popd
exit /b 0
:fail
echo Simulation failed. Check sim\work.
popd
exit /b 1
