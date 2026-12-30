@echo off
setlocal
where vivado >nul 2>nul
if errorlevel 1 (
  if exist "D:\Xilinx\Vivado\2022.2\settings64.bat" call "D:\Xilinx\Vivado\2022.2\settings64.bat"
)
where vivado >nul 2>nul || (echo Load Vivado settings64.bat first. & pause & exit /b 1)
cd /d "%~dp0" || exit /b 1
if exist "project\project_oledfb_ip.xpr" (
  call vivado -mode gui "project\project_oledfb_ip.xpr"
) else (
  call vivado -mode gui -source create_project.tcl
)
