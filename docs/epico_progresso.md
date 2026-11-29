# Tudo épico: fila e diário

Pedido do dono (2026-11-29): o jogo inteiro tem de ser épico e detalhado (músicas, gestos, sons,
ambientes, partículas, efeitos). Referência de qualidade: Small Magic (sem copiar). Tema e luta
em orquestra heroica épica.

## Fila

- [x] Trilha por clima (`features/audio/soundscape.gd`): vila, mundo aberto (tema épico), noite,
  luta épica depois de magia; ambiente vila/campo/grilos; pólen e vaga-lumes (`air_motes.gd`).
- [ ] Ramos locais ainda abertos: `feat/gestos-magia`, `feat/mundo-destrutivel-3`,
  `feat/flores-detalhe` (ver regra das 2 horas no prompt da rotina).
- [ ] Áudio vivo: vento, água 3D, coruja, cantos soltos (`bird_calls` vazio), passos por chão,
  estrondo orquestral na explosão máxima.
- [ ] Magias: rastros, faíscas, brasas, clarão, chão queimado, tremor; cogumelo sem névoa pálida.
- [x] Vida no mundo, parte 1 (`features/life/`, `WorldLife`): borboletas de dia, revoadas em V
  cruzando o céu, folhas e pétalas caindo das copas mais perto (vila e mundo gerado).
- [ ] Vida no mundo, parte 2: capim que abre em volta do jogador (esperar `feat/flores-detalhe`,
  que mexe no `grass_blades.gdshader`) e fumaça de chaminé (precisa de marcador `Chimney` nas
  casas: `draw_chimney` em `build_town_houses.py` + Blender no Windows para regerar).
- [ ] Gestos: NPCs com ociosos variados, jogador com trejeitos, peso no pouso e na curva.
- [ ] Polimento: fps, orçamento de partículas testado, CLAUDE.md.

## Diário

- 2026-11-29 (sessão local): trilha e ambiente, tema principal e luta épica do Flow Music,
  partículas no ar. 4 rotinas na nuvem agendadas (20:30, 23:30, 02:30, 05:30 UTC).
- 2026-11-29 20:30 UTC (rotina na nuvem 1/4): os quatro ramos locais tinham menos de 2 h (não
  mexi; PR #110 aberto). Itens 1 e 2 dependem do `soundscape.gd` (#110) e do
  `mushroom_cloud.gd` (`feat/mundo-destrutivel-3`), então peguei o item 3: `feat/vida-no-mundo`
  (borboletas, revoadas, folhas caindo; 11 testes). Ficou: capim que abre e fumaça de chaminé.
