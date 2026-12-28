# Eclipse · bot/astra-espada

- Pronto em 6a4d04fa e 161021af — modelo, aura, poses, combo, queimadura, ondas, corte fatal conforme o golpe, preto e branco, música, ícone e testes. A cena de prévia simula as poses. **Ainda não jogável pela roleta.**
- Aguardar o commit de `features/magic/conjured_weapon.gd` em `git log bot/magias-iniciais` (ainda em 15ae50c8). Trazer o commit comum sem editar o outro ramo nem duplicar a base.
- Depois, na raiz, rodar **uma vez** `python3 wip_espada/integrate.py`. Aplica rascunhos da espada, testes, roleta e gravação com controles reais. Conferir API (`is_whole`), diff, UIDs e ajustar `test_quick_cast.gd` para 6 magias, só 5 iniciais. Remover wip_espada ao concluir. Escolhi INT 16, dreno 2/s, custos 5/14/32/55 e todo o saldo no III.
- Testar só no Colab em segundo plano com `python3 ../colab/rodar.py "$PWD" astraespada res://tests/unit/test_{black_fire,eclipse_spell,quick_cast,spirit_bow,spell_wheel,spell_wheel_input}.gd > /tmp/espada.log 2>&1 &`. Antes da integração passaram 82 testes e 5 isolados. Godot avisa de recurso retido ao sair.
- Vídeo pendente. T4 existente via `../.mag/gpu.arq` pois `../.colab` deu 404. Ver prévia p1 em `/tmp/astraespada/`, ainda sem revisão. Sincronizar T4 com o mesmo rodar.py usando `COLAB_ARQ=../.mag/gpu.arq`. Depois `bash /tmp/astraespada/shoot final1 1600x900 movie` usa /content/gpu.sh. Conferir poses, mana, cortes e VRAM (alvo 6 GB). Entregar MP4 em `../fotos/astra_espada/`.
- Não criar/apagar máquinas, enviar referências ao Drive ou git, copiar personagem/roupa, fazer push ou PR.
