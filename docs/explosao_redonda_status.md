# Explosão redonda da bola de fogo: status

Branch `magia/explosao-redonda` (base `origin/main` f96af6a).

## Feito
- Volta a bola de fogo redonda do estouro (flipbook `fireball_burst_material.tres`, nó `Burst/Fire`,
  tweens de escala, `age` e `frame_progress`), igual ao commit 937d698.
- Fica o que o dono pediu depois: bola de poder segura ~1,5 s, pulsa e some devagar, fumaça só no
  fim, som de bomba, raio da tempestade e rastro limpo.
- O quad do fogo se esconde no fim do flipbook (`BURST_SECONDS`): antes ficava visível e
  transparente na tela até a bola sair (~2,3 s a mais de desenho). Teste em
  `test_fireball_trail.gd`.

- Nos prints de 937d698 e da branch, a fumaça marrom em que o flipbook redondo esfria (de ~0,2 s
  a 1,3 s depois do estouro) ficava por cima da bola de poder e a escondia na espera de 1,5 s.
  O flipbook agora é desenhado atrás da bola de poder e das espirais (`render_priority` 3 -> 1);
  teste `test_the_round_fire_cools_behind_the_ball_of_power` (falha sem a correção).
- Com a bola de poder por cima, o primeiro instante perdia o miolo branco do clarão (núcleo
  laranja na frente). Ela agora surge de dentro do clarão de 0,1 a 0,3 s (`CORE_EMERGE_SECONDS`);
  teste `test_the_ball_of_power_rises_out_of_the_white_flash`.

## Suíte (Linux headless, Godot 4.7.2)
- 1033/1035. As 2 falhas (`test_fireball_trail.gd`: "no hole between pieces" e "65% leaves no
  trail") vêm do `main`: `test_fireball_spell.gd` deixa bolas voando no teste seguinte. O PR #164
  conserta; não dupliquei aqui. Sozinho, `test_fireball_trail.gd` passa 15/15.

## PR
- Rascunho #168 (sobrepõe o teste de `test_render_waits.gd` do #164).

## Prints (feito)
- Folhas 937d698 / branch / main nas vistas do jogador, de lado e de longe em
  `revisao/noite:revisao/explosao/bola_redonda_*` (Vulkan por software, 960x540, 10 quadros/s).
- Primeiro instante: a mesma bola redonda branco-amarela de 937d698. De +0,25 s a +2 s a bola de
  poder pulsa por cima da fumaça do flipbook (em 937d698 a fumaça cobria tudo) e some até +2,8 s.
- De lado, no primeiro quadro, as espirais (aditivas) tingem um pouco de laranja a borda do branco;
  não mexi.

## Custo por quadro
- Nenhum nó nem partícula nova; o quad do fogo já é aquecido pelo `EffectPrewarm` e agora só é
  desenhado por 1,3 s.

## Como renderizar na nuvem
- Ver `docs/explosao_lendaria_progresso.md`. Para comparar versões sem reimportar: copiar o
  projeto já importado (sem `.git`) e trocar só os arquivos da bola de fogo
  (`fireball.gd`, `fireball.tscn`, `fireball_orb.gdshader`, `fireball_swirl.gdshader`); na cópia
  de 937d698 é preciso pôr `var is_bolt: bool = false` (o `LightningStrikes` usa).
- Cada execução leva ~7 min (a explosão cai a ~3,4 s, `--shot-times` de 3,2 a 6,2).

## Falta
- Dono conferir no PC (GPU de verdade) se a bola de poder por cima da fumaça agrada.
