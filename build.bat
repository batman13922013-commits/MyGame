@echo off
setlocal
cd /d "%~dp0"
set V=4.3-stable
set U=https://github.com/godotengine/godot/releases/download/%V%
set T=%APPDATA%\Godot\export_templates\4.3.stable
if not exist tools mkdir tools
type nul > tools\.gdignore
if not exist dist mkdir dist
if not exist "%T%" mkdir "%T%"
if not exist tools\Godot_v%V%_win64_console.exe (
  curl -fL -o tools\godot.zip %U%/Godot_v%V%_win64.exe.zip || goto fail
  tar -xf tools\godot.zip -C tools || goto fail
)
if not exist "%T%\windows_release_x86_64.exe" (
  curl -fL -o tools\tpl.zip %U%/Godot_v%V%_export_templates.tpz || goto fail
  tar -xf tools\tpl.zip -C tools templates/windows_release_x86_64.exe || goto fail
  copy /y tools\templates\windows_release_x86_64.exe "%T%\" >nul || goto fail
)
set G=tools\Godot_v%V%_win64_console.exe
%G% --headless --path . --import
%G% --headless --path . --quit-after 120 > build.log 2>&1
findstr /C:"SCRIPT ERROR" /C:"Parse Error" build.log >nul && (type build.log & goto fail)
%G% --headless --path . --export-release Windows dist/ForbiddenZone.exe
if not exist dist\ForbiddenZone.exe goto fail
tar -a -cf ForbiddenZone-windows.zip -C dist .
echo OK: dist\ForbiddenZone.exe and ForbiddenZone-windows.zip
exit /b 0
:fail
echo BUILD FAILED
exit /b 1
