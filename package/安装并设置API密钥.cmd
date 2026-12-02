@echo off
chcp 65001 >nul
title Quick Translate Overlay 安装程序
echo.
echo Quick Translate Overlay - DeepSeek V4.1 Flash
echo 即将安装到 D:\QuickTranslateOverlay，并设置当前用户自己的 DeepSeek API key。
echo.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
set "INSTALL_EXIT=%ERRORLEVEL%"
echo.
if not "%INSTALL_EXIT%"=="0" echo 安装未完成，请查看上方错误信息。
if "%INSTALL_EXIT%"=="0" echo 安装完成。选中文字后按 Ctrl+Alt+Q 即可翻译。
echo.
pause
exit /b %INSTALL_EXIT%
