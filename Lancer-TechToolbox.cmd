@echo off
rem Lance le menu TechToolbox en administrateur, directement depuis ce dossier (sans installation)
set "TT_MODULE=%~dp0TechToolbox\TechToolbox.psd1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$c = 'Import-Module ''' + $env:TT_MODULE + '''; Start-TechToolbox'; $b = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($c)); Start-Process powershell.exe -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -NoExit -EncodedCommand ' + $b)"
