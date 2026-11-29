@echo off
rem Abre a praça de Ascendancy. Usa o Godot portátil de tools\ se existir; senão, "godot" do PATH.
rem Argumentos opcionais: --character=male|female (pula a escolha) --cinematic (tour de câmera) ou --ruins (começa no campo de ruínas).
rem --wilds abre o mundo gerado fora da cidade; --seed=N escolhe a semente dele.
cd /d "%~dp0"
set GODOT=tools\Godot_v4.7.2-stable_win64.exe
if not exist "%GODOT%" set GODOT=godot
set SCENE=res://features/hub/hub.tscn
echo %* | find "--wilds" >nul && set SCENE=res://features/wilds/wilds.tscn
start "" "%GODOT%" --path . %SCENE% -- %*
