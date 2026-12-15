# Passagem de bastão: Magia

Ramo: `magia/bola-de-fogo-esfera`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P16 bola de fogo esfera de 9 m; F15 toque rápido; A24 leitura das magias (explosão e cortes)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~05:10 UTC, fim da rodada 3 — ÚLTIMA rodada na nuvem)
Último commit de código: 7322c933 (mais o commit deste bastão). Ramo com push.
A frente terminou o que dava para fazer sem o dono. Resumo para o dono:

FEITO neste ramo (rodadas 1 a 3, todos com teste GUT que falha sem o conserto):
- P16 bola de fogo esfera de 9 m na carga cheia (já vinha de 13/12) e, nas rodadas de 15/12:
  1. rodada 1 (61fcdb9c): brasas das rachaduras apagam junto com o fogo; luz do primeiro quadro na força da carga.
  2. rodada 2 (2a3d4e1e): fumaça das partículas some em poucos segundos (não tapa mais a tela a 5 m); o último fogo fica no pé da
     fumaça (sem lingueta solta no meio da bola cinza).
  3. rodada 3 (7322c933): fumaça e poeira das partículas desenhadas como novelos de borda dura, com contorno escuro e luz em
     faixas de cima (shader novo `art/shaders/smoke_puff.gdshader`, usado por `Burst/Smoke` e `Burst/Dust` em `fireball.tscn`);
     ao sumir o recorte sobe e as beiradas se desfazem em pedaços, em vez de ficar translúcido. Poeira com material próprio,
     tom de terra mais claro. Tempos, tamanhos, quantidades e rampas de cor das partículas não mudaram. Números do Claude,
     dono não escolheu: raio dos caroços 0,62, profundidade 0,16, erosão 0,3, opacidade 0,9, contorno 0,08, sombra
     (0,55; 0,4; 0,52), tom da poeira (0,6; 0,5; 0,4). Medido (vista do jogador, estouro a 5 m, pixels escuros aos 2/3/4 s):
     antes 23/21/13%, depois 27/22/14%. Uma primeira versão com novelos maiores cobria 31/31/27% e foi descartada.
- Quadros: `revisao/magia/2026-12-15_fumaca_novelos_5m_antes_cima_depois_baixo.jpg` (vista do jogador) e
  `..._fumaca_novelos_lateral_poeira_escura_cima_clara_baixo.jpg` (lateral a 12 m; em cima a poeira com o tom escuro da
  primeira versão, que parecia pedra; embaixo o tom claro que ficou).

FALTA NO PC DO DONO (não dá na nuvem: render por software, sem som, sem fps):
- Gravar a bola de fogo de verdade (60 fps, GPU) e fazer a revisão cega da fumaça nova ao lado do Small Magic; conferir se a
  poeira clara ainda lembra pedra voando e se os novelos sobrepostos (opacidade 0,9) mostram a borda de trás.
- Medir fps (`fps-bench`): o shader novo é um cartão por partícula como antes (30 de fumaça + 20 de poeira), com um pouco mais
  de conta no fragmento e sem textura; não deve pesar, mas não foi medido.
- `features/combat/fireball.gd` segue com 560 linhas (acima do limite de 500 do gdlint; pendência antiga, não dividi para não
  brigar com outros ramos).

PERGUNTAS AO DONO (balanceamento, não mexi):
1. Raio de DANO da carga cheia: fica 8,0 m (16 m de diâmetro) ou acompanha a bola de 9 m (4,5 m)?
2. Dano do toque rápido: 117,6 contra o javali de 120 de vida (quase mata num toque). Fica assim?
3. F15 toque rápido: quanto de mana ele deve custar?
4. A24: os bichos devem fugir da explosão (carga sendo feita perto deles)?
5. Gostou dos novelos com borda ou prefere a fumaça macia de antes? (é só reverter 7322c933)

## Próximo passo
Nenhuma rodada automática a mais. Quando o dono responder: (1)–(4) mexem em `features/combat/fireball.gd`/`fireball_spell.gd`
e nos testes de balanceamento; (5) se não gostar, `git revert 7322c933`. Depois, revisão no PC e PR deste ramo.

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

### Rodada 3 — 15/12/2026, 03:56–05:10 UTC
- Commit: 7322c933 (fumaça e poeira em novelos de borda dura; teste novo `test_the_smoke_and_dust_puffs_have_a_hard_lumpy_edge`,
  falha sem o conserto: conferido com o `fireball.tscn` antigo, 8/9).
- Testes (GUT headless, Godot 4.7.2 Linux): test_fireball_burst_look 9/9, test_fireball_spell 17/17, test_fireball_ground 5/5,
  test_fireball_tiers 6/6, test_fireball_charge_look 6/6, test_fireball_trail 15/15, test_fireball_path 2/2.
- Lint: gdformat (reformatou também um teste da rodada 2, só quebra de linha) e gdlint sem aviso no teste tocado.
- Gravações (10 fps, lavapipe): before/after/after2/final na vista do jogador a 5 m, after_side/final_side na lateral.
