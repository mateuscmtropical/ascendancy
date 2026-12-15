# Passagem de bastão: Sistemas de combate

Ramo: `combate/roda-aggro-bloqueio`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- F16 roda de itens (desacelerar, animação de curar); F18 aviso de perseguição; A09 bloqueio com escudo recebendo golpe; A10 formas chatas rosa/amarelas na vila; A11 goblin maltrapilho cápsula verde; A12 slime grande em T; A23 lança usada como espada
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~01:00 UTC, fim da rodada 1 da nuvem)
Último commit da rodada: 8f4c7f9f (passo dos bichos pela velocidade real) + este bastão.
Situação de cada item, conferida no código do ramo:
- F16 roda de itens: tempo a 20% com a roda aberta, cura espalhada em ~0,7 s, mão à boca com o item e partículas (f49a43b8, fc9cd41b). Falta gravar e revisão cega no PC. Resta só número de luta (mordida do lobo 0,17 s depois de soltar a roda) → pergunta ao dono abaixo.
- F18 aviso de perseguição: 0,6 s de alerta, "!" com tamanho fixo na tela (~7% da altura) e por cima do capim (56bbd818, fc9cd41b). Falta gravar a 20 m no PC.
- A09 bloqueio: braço do escudo cede com o clipe Shield_Hit no tranco do bloqueio (b26ba826, 99d8111c); recuo, faísca e parada já existiam. Falta gravar e revisão cega no PC.
- A10 formas chatas na vila: sem mudança; só se resolve vendo a vila gravada (não dá na nuvem). Falta gravar uma volta na praça e procurar as formas.
- A11 goblin maltrapilho: FEITO o "desliza em pé" (8f4c7f9f): causa = modelo do goblin escalado a 71% com o clipe no ritmo do goblin inteiro (pé 0,92 m/s contra corpo 1,4 m/s andando; 3,53 contra 5,2 correndo). Novo `features/mobs/creature_stride.gd` (CreatureStride: tabela da velocidade do pé de apoio por modelo e clipe, medida por `tools_src/creature_stride.gd`) e `CreatureBody._pace` põe `speed_scale` = velocidade do chão / velocidade do pé na escala (limites 0,5..2,0, número do Claude, dono não escolheu); golpe e morte voltam a 1,0. Vale para todo bicho (tamanho sorteado 70–130%). Gosma pequena e corrida do slime grande ficam sem ritmo (pulam, sem pé plantado). Falta gravar no PC: `tests/shots/creature_fight.tscn -- --creature=goblin_ragged` e conferir os pés. O resto do A11 (pequeno, some atrás do boneco) é câmera/tamanho = outra frente ou dono.
- A12 slime grande: preparo com um braço erguido e balanço de gelatina no golpe já existem (CreatureFlinch, TRANS_ELASTIC). O que falta é número de luta → pergunta ao dono.
- A23 lança: estocadas já existem (sword_moves.py THRUST_*). "Haste colada à barriga no recuo" só se vê em vídeo; mudar a pose exige Blender + refazer melee.glb no PC. Falta gravar de lado em câmera lenta.
Observação: `features/mobs/creature_body.gd` já passava do limite de 500 linhas do gdlint antes desta rodada (568, agora 577); dividir o arquivo é trabalho à parte.

## Perguntas ao dono (números de luta, não mexi)
1. F16: a mordida do lobo entra 0,17 s depois de soltar a roda (44,8 de dano) e a cura de 25 não paga. Quer que usar item dê uma janela sem golpe, ou fica assim (estilo Elden Ring: o jogador escolhe a hora)?
2. A12: o slime grande tem um ataque só, a cada 2,57 s, e nunca leva tranco (0 quadro atordoado). Quer tranco curto (0,4 s) depois de 4 golpes seguidos e um segundo ataque?
3. A23: alcance da estocada da lança continua 2,4 m (proposta da auditoria: 3,0 m).
4. test_creature_balance: com escudo e esquiva contra um grupo de slimes o piloto morre aos 42,8 s depois de matar 4 de 5 (a meta pede vencer). Falha já no ramo antes desta rodada. Ajustar o slime ou a meta?

## Próximo passo
Rodada 2: na nuvem não resta código seguro nos itens desta frente sem gravação; tudo o que falta é gravar no PC ou decisão do dono. Sugestão: (a) se houver tempo, dividir `creature_body.gd` abaixo de 500 linhas sem mudar comportamento (ex.: barra/cristal/susto para um nó próprio), rodando test_creature_feel, test_creature_flinch, test_creature_leap, test_creature_models, test_creature_stride, test_blow_mark; (b) senão, escrever uma linha no registro e terminar.
Ferramentas na nuvem: Godot 4.7.2 Linux baixado em /home/user/tools_godot (some com o contêiner); import leva ~20 min; depois de criar class_name novo, rodar `--import` de novo para o cache de classes.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026 00:20–01:00 UTC (nuvem)
- Commit 8f4c7f9f: passo dos bichos pela velocidade real (A11 "desliza em pé"), CreatureStride + teste + ferramenta de medida.
- Testes (Godot 4.7.2 headless): test_creature_stride 3/3 (sem o conserto: 2/3, falha o do goblin pequeno), test_creature_feel 10/10, test_creature_flinch 3/3, test_creature_leap 6/6, test_creature_models 13/13, test_blow_mark 8/8, test_creature_balance 16/17: falha `test_shield_and_dodge_cut_through_a_slime_group_with_real_effort` ("slime guard 4/5 caiu em 42.8 s vida perdida 200 (100%)", linha 63) — falha IGUAL sem o conserto (creature_body.gd de e3a46b14), então já vinha de antes; é meta de dificuldade, não mexi (pergunta 4 ao dono).
- gdformat/gdlint zerados nos arquivos novos; creature_body.gd segue com o aviso antigo de tamanho (já existia).
- Nada pela metade.
