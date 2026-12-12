# Prévia do andar 1 (`previa/andar1`)

Montada em 2026-12-06 pela rotina da prévia, a partir das pontas mais novas. Ramo descartável:
é refeito do zero a cada rodada (`--force-with-lease` só nele).

## O que está dentro (ordem dos merges, ponta usada)

- `integracao/andar1` c89b377 = `combate/andar1-bichos` 2f212de + `armas/espada-kaykit` 2327e35
  + `combate/andar1` 0a1a16b (merge novo desta rodada; inclui `bichos/javali` 3ec25ed,
  `bichos/lobo` 0ed0b6d, `bichos/slime` ae58341, `bichos/goblin` 666dc99).
- `desempenho/geral` ee2bf8d (já traz `testes/conserto-suite` d0fb2e7).
- `mundo/agua-todas` 3a97d16.
- `magia/explosao-redonda` e870208.
- `ui/inventario` f6e5e00.
- `combate/queda-mula` 3f22346.

## Conflitos resolvidos nesta rodada

- `tests/shots/sword_shots.gd` (duas vezes): só o comentário dos argumentos; ficou a lista com
  todos (`dodge`, `--dodge-side`, `--front`, `inventory`, `--tab`, `--loot`).
- `tests/unit/test_render_waits.gd`: ficou a versão de `magia/explosao-redonda` (estouro com
  `Fire` e `Core`), que é a cena que a prévia tem.
- `art/animations/melee.glb`: sem conflito nesta rodada (`combate/andar1` não mexeu no script dos
  golpes de espada), então ficou o `.glb` já refeito na integração anterior. Este ambiente não tem
  Blender.

## Suíte (Linux headless, Godot 4.7.2)

1176/1179 (165 scripts, ~8 min, `--import` antes e cache do `Pine_*` refeito). As 3 falhas são
todas de `tests/unit/test_creature_balance.gd` (metas de balanço do `combate/andar1`):

- slime, com cuidado, um bando: caiu matando 4/5 (103% da vida).
- lobo ×2, com cuidado: venceu perdendo 52% (meta < 50%).
- lobo ×4, com cuidado: caiu matando 1/4 (108%).

No `combate/andar1` puro (0a1a16b) o mesmo arquivo dá 13/14: falha só "dois javalis pesam" (17%,
meta > 27%), e as três de cima passam. Não é erro de resolução de conflito: na prévia entram os
cortes de mocap do `armas/espada-kaykit` (`UnarmedFighter`: corte horizontal acerta em 0,47 s em vez
de 0,27, os três cortes duram 1,27 s em vez de 1,0–1,37), e o piloto "com cuidado" bate mais devagar.
O balanço foi medido com os tempos do KayKit. **Para a rotina do `combate/andar1`:** medir e travar as
metas contra `integracao/andar1` (cortes de mocap), e o teste do javali falha no próprio ramo.
Não mexi nos números aqui.

## Problemas conhecidos

- Balanço dos bichos com escudo (acima): na prévia slime em bando e lobos estão mais duros que a meta.
- `combate/queda-mula` não trazia os `.uid` de `test_mula_ride_repro.gd` e
  `test_mula_mount_terrain.gd`; o import gerou e entraram só na prévia (a rotina da queda deve
  commitar no ramo dela).
- Saída da suíte com avisos de vazamento no fim (ObjectDB, RIDs) e 684 órfãos: já vinham antes,
  não quebram teste.
- Nada foi visto com tela nesta rodada (nuvem sem placa): conferir no PC jogando
  `jogar.bat --wilds`.

## PRs abertos (todos rascunho e todos dentro da prévia)

| PR | Ramo | Estado |
|---|---|---|
| #168 | `magia/explosao-redonda` | explosão redonda da bola de fogo; limpo contra `main` |
| #167 | `ui/inventario` | inventário + HUD (197 arquivos); limpo; já traz `combate/andar1` |
| #166 | `combate/queda-mula` | base `combate/andar1` (não `main`): montar nunca deixa embaixo do chão; juntar depois do #165 |
| #165 | `combate/andar1` | vida, escudo, esquiva, quatro bichos e metas de balanço; limpo, mas o teste de balanço falha (ver Suíte) |
| #164 | `testes/conserto-suite` | testes da bola de fogo não vazam bolas; limpo; já entra pelo #162 |
| #163 | `armas/espada-kaykit` | espada e broquel com cortes de mocap; limpo |
| #162 | `desempenho/geral` | bola de fogo sem travada, máscara de cortes da grama; limpo |
| #161 | `mundo/agua-todas` | água de longe barata, chafarizes com `WaterPool`; limpo |
| #160 | `bichos/goblin` | modelo, esqueleto e 7 clipes; limpo |
| #159 | `bichos/slime` | modelo, esqueleto e 6 clipes; limpo |
| #158 | `bichos/lobo` | modelo, esqueleto e 6 clipes; limpo |
| #157 | `bichos/javali` | modelo, esqueleto e 6 clipes; limpo |

Ordem sugerida para juntar no `main` (menos conflito): #157–#160, #164, #162, #161, #163, #165,
#166, #168, #167. Cada um isolado está limpo contra o `main`; entre eles só houve conflito nos
dois testes acima.
