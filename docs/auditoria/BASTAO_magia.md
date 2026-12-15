# Passagem de bastão: Magia

Ramo: `magia/bola-de-fogo-esfera`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P16 bola de fogo esfera de 9 m; F15 toque rápido; A24 leitura das magias (explosão e cortes)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~03:20 UTC, fim da rodada 2)
Último commit de código: 2a3d4e1e (mais o commit deste bastão). Ramo com push.
- Revisão cega da v13 feita na nuvem (vista do jogador a 5 m e lateral a 12 m, carga cheia). Dois defeitos achados e consertados
  em 2a3d4e1e (números do Claude, dono não escolheu; nada de tempo de jogo, dano ou tamanho mudou):
  1. Fumaça das partículas `Burst/Smoke` (`fireball.tscn`): ficava quase opaca até ~4 s e crescendo; a 5 m tapava o alto da tela.
     Agora `lifetime` 4,0 s (era 5,5) e rampa `smoke_fade_gradient` com pico a 10% da vida e queda (0,5 a 35%, 0,1 a 80%).
     Medido (pixels com R+G+B<300): antes 22/30/31% aos 2/3/4 s; depois 25/23/12%.
  2. Lingueta de fogo solta no meio da casca cinza (~1,1–1,4 s): o miolo quente sempre encara a câmera. Shader
     `fireball_sphere.gdshader`: o topo esfria primeiro enquanto a bola se desfaz (`top_cool_age` 0,3–0,5, `top_cooling` 1,0 por
     raio acima de meio raio abaixo do meio); o último fogo fica no pé da fumaça. Conferido na lateral: sumiu.
- Comparações: `revisao/magia/2026-12-15_bola_fumaca_5m_antes_cima_depois_baixo.jpg` e `..._lateral_ultimo_fogo_antes_cima_depois_baixo.jpg`.
- O que ainda não está bom (minha opinião, revisão cega): a fumaça depois do fogo é uma bola escura borrada e lisa (partículas
  macias), destoa da bola de fogo em faixas com borda dura; parece mancha, não novelos. A poeira no chão também é borrão.
- `features/combat/fireball.gd` segue acima de 500 linhas (560; pendência antiga, não dividi por conflito com outros ramos).
- Perguntas abertas do dono (sem mudança): raio de dano 8,0 m contra 9 m visual; dano do toque 117,6 contra javali de 120;
  custo de mana do toque (F15) e bichos fugirem da explosão (A24) são balanceamento/luta.

## Próximo passo
1. (Opcional, visual) Fumaça em estilo do jogo: trocar o borrão das partículas `Burst/Smoke` por novelos com borda (recorte
   duro na textura `smoke_puff_texture` ou shader com corte de alfa e luz em faixas, como `smoke_ball.gdshader` da explosão).
   Gravar antes/depois com o roteiro abaixo; não mexer em tempos.
2. Itens P16/F15/A24 no resto esperam o dono (perguntas acima). Se nada for feito no passo 1, escrever no registro e encerrar.

Receita de gravação na nuvem (rodada 2): `apt-get update && apt-get install -y mesa-vulkan-drivers`; script:
`VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" Godot --audio-driver Dummy --path .
--write-movie <pasta>/f.png --fixed-fps 20 res://tests/shots/fireball_burst_shots.tscn -- --view=player --distance=5 --after=4`
(sai 1920x1080 mesmo pedindo menor; ~145 quadros em ~10–15 min; a cena carrega o shader no início, então dá para editar o
código enquanto grava "antes"). Folha de quadros com PIL.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026, 00:16–00:35 UTC
- Commits: 61fcdb9c (rachaduras de brasa com idade + luz do primeiro quadro, testes novos), d311e69a (gdformat/linhas longas).
- Testes (GUT headless, Godot 4.7.2 Linux): test_fireball_burst_look 6/6 (3 novos falham sem o conserto: conferido com
  stash), test_fireball_spell 17/17, test_fireball_ground 5/5, test_fireball_tiers 6/6 (1 falha só na 1ª rodada logo após
  o import, não repetiu em 3 rodadas).
- Lint: gdtoolkit 4.5; zero aviso nos arquivos tocados, exceto max-file-lines do fireball.gd (antigo).
- Gravação: script render.sh (xvfb-run + lavapipe, `--write-movie f.png --fixed-fps 20`, cena fireball_burst_shots); cobertura
  medida com numpy (fogo = R>170 e R-B>70; amostra a cada 4 px).

### Rodada 2 — 15/12/2026, 02:06–03:20 UTC
- Commit: 2a3d4e1e (fumaça das partículas some em poucos segundos; topo da bola esfria primeiro; 2 testes novos, falham sem o conserto:
  o da fumaça conferido antes de mudar a cena, o do shader com o shader antigo).
- Testes (GUT headless, Godot 4.7.2 Linux): test_fireball_burst_look 8/8, test_fireball_spell 17/17, test_fireball_ground 5/5,
  test_fireball_tiers 6/6, test_fireball_charge_look 6/6, test_fireball_trail 15/15, test_fireball_path 2/2.
- Lint: gdformat/gdlint sem aviso no teste tocado.
- Gravações: p5 (antes) e p5b (depois) na vista do jogador a 5 m; side (antes) e sideb (depois) lateral a 12 m.
