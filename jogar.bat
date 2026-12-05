@echo off
rem Abre o primeiro andar de Ascendancy (vila no centro, mundo gerado em volta). Usa o Godot portátil de tools\ se existir; senão, "godot" do PATH.
rem Argumentos opcionais: --character=male|female (pula a escolha), --cinematic (tour de câmera), --ruins (começa no campo de ruínas) ou --seed=N (semente do mundo).
rem --wilds abre o modo só mundo gerado (sem a vila); --seed=N escolhe a semente dele.
cd /d "%~dp0"
set GODOT=tools\Godot_v4.7.2-stable_win64.exe
if not exist "%GODOT%" set GODOT=godot
set SCENE=res://features/hub/hub.tscn
echo %* | find "--wilds" >nul && set SCENE=res://features/wilds/wilds.tscn
rem O Godot usa a escala do monitor principal em todos: com o principal em 150%%, um externo de 1920x1080 virava 2880x1620 e o jogo desenhava 2,25 vezes mais pontos do que a tela mostra.
set __COMPAT_LAYER=HIGHDPIAWARE
start "" "%GODOT%" --path . %SCENE% -- %*
