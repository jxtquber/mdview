@echo off
setlocal
set DEVECO_HOME=C:\Program Files\Huawei\DevEco Studio
set HVIGOR_HOME=%DEVECO_HOME%\tools\hvigor
set DEVECO_SDK_HOME=%DEVECO_HOME%\sdk
set JAVA_HOME=%DEVECO_HOME%\jbr
set PATH=%JAVA_HOME%\bin;%HVIGOR_HOME%\bin;%DEVECO_HOME%\tools\node;%PATH%

echo === Markdown Viewer - HarmonyOS Build ===
echo DevEco Studio: %DEVECO_HOME%
echo.

cd /d "%~dp0"

echo Building debug APP...
node "%HVIGOR_HOME%\bin\hvigorw.js" --mode project -p product=default assembleApp -p buildMode=debug --no-daemon

if %ERRORLEVEL% neq 0 (
    echo.
    echo Build failed! Please check the error messages above.
    echo You can also try opening the project in DevEco Studio.
) else (
    echo.
    echo Build successful!
    echo APP output: build\outputs\default\md-viewer-ohos-default-signed.app
)

pause
