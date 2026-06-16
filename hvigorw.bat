@echo off
setlocal
set DEVECO_HOME=C:\Program Files\Huawei\DevEco Studio
set HVIGOR_HOME=%DEVECO_HOME%\tools\hvigor
set DEVECO_SDK_HOME=%DEVECO_HOME%\sdk
set JAVA_HOME=%DEVECO_HOME%\jbr
set PATH=%JAVA_HOME%\bin;%HVIGOR_HOME%\bin;%DEVECO_HOME%\tools\node;%PATH%

cd /d "%~dp0"

node "%HVIGOR_HOME%\bin\hvigorw.js" %*
