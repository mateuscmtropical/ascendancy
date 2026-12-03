---
name: performance
description: Técnicas para deixar o jogo mais rápido sem tirar conteúdo (thread, adiantar cálculo, espalhar por quadros, GPU, lote, sombra, overdraw, compilação de shader), o que já foi tentado e piorou, e o perfilador por função. Use ao caçar travada ou fps baixo e ao escrever qualquer coisa pesada (muitas peças, plantas, partículas, magia grande). Para só medir, `fps-bench`.
---

# Otimizar sem perder qualidade

**Regra do usuário:** nunca com menos peças, menos destroços ou efeito mais pobre. Muda-se *como* o trabalho é feito, não quanto se vê. Ganho visual perdido = não é ganho.

## Ordem de trabalho
1. **Medir primeiro** (`fps-bench`), nunca otimizar por palpite: `timeline` diz em que segundo cai, `gpu_med_ms` contra `cpu_med_ms` diz de que lado está o peso, `worst_ms` e `low1` são a travada que o jogador sente (a média esconde).
2. **Achar a função** com o perfilador (abaixo). Se a soma das nossas funções é pequena e o quadro é longo, o custo está no motor: física, envio de malha, compilação de shader.
3. Escolher a técnica, mudar **uma coisa por vez**, medir de novo na mesma pasta, alternando commits.
4. Teste que falha sem a melhoria (contar chamadas, quadros ou fatias, não milissegundos) e print antes/depois.

## Técnicas para a CPU
| Sintoma | O que fazer | Exemplo |
|---|---|---|
| Conta pesada no instante do golpe | **Adiantar** enquanto a magia carrega: numa thread, sobre uma cópia dos dados, sem tocar em nó. O golpe só aplica o resultado | `features/wilds/wilds_flora_sweep.gd`, `foresee_world_impact` em `features/wilds/wilds_breakables.gd` |
| Nó pesado que nasce no golpe (chão de cratera) | **Rascunho fora da cena**: montar o nó e fazer a conta final dele numa thread, guardar o resultado, pôr liso na cena e só trocar os vetores no estouro. Cancelar é jogar fora; nada no mundo muda antes | `features/wilds/wilds_scar_draft.gd`, `WildsScarGround.foresee_blast` / `show_blast` |
| A previsão é refeita o tempo todo porque quem joga ainda decide | **Fixar a decisão no desenho do jogo**: a mira trava no meio da carga; o alvo anda em passos; a folga perdoa o tremido do mouse. Prever o degrau de agora **e o próximo** (quem joga solta no sino) | `features/combat/blast_forecast.gd`, `ChargeCircles.AIM_CIRCLES` |
| Muitas tarefas curtas num quadro só | **Fila com orçamento** por quadro (cerca de 2 ms), de perto para longe, para o jogador ver acontecer na ordem certa | `features/wilds/frame_jobs.gd` |
| Grade, relevo ou imagem varrida ponto a ponto em GDScript | Deixar o **motor** fazer em bloco: copiar fileira inteira (`slice` + `append_array`), escalar a imagem toda. Relevo da cratera: 43 → 3 ms | `features/wilds/wilds_scar.gd` |
| Procurar vizinho percorrendo tudo | **Índice por célula** | `features/wilds/wilds_flora_index.gd` |
| `MultiMesh` mudado instância por instância | Montar o **buffer do grupo** inteiro (na thread) e trocar uma vez | `features/wilds/wilds_swept_group.gd` |
| Ligar/desligar colisão criando e soltando centenas de nós | Várias formas num corpo só (**shape owners**) | `features/wilds/wilds_obstacles.gd` |
| Ler malha de volta da GPU | Guardar uma **cópia na CPU**. Corte e cratera nas ruínas, com a cratera espalhada em quadros: 277 → 122 ms | `features/destruction/mesh_surfaces.gd` |
| O mesmo trabalho feito duas vezes | Procurar quem chama: a colisão sob uma cratera que se junta a outra era refeita inteira e depois pedaço a pedaço | `features/wilds/wilds_scars.gd` |

C++ (GDExtension) está aprovado para o que continuar pesado depois disso; até agora não precisou.

## Técnicas para a GPU
| Sintoma | O que fazer | Exemplo |
|---|---|---|
| Animar centenas de coisas pela CPU | O **shader** anima a partir do instante de início; nada é reescrito por quadro | `features/wilds/wilds_tree_falls.gd` |
| Copa, capim ou fumaça com dezenas de camadas | Cortar o **vazio** do cartão (hexágono rente ao desenho) e os cartões que nenhum ângulo vê, com a imagem igual | `tools_src/trim_leaf_cards.py` |
| Sombra de copa cara | Malha **só para a sombra**, com menos camadas, mais tronco sem teste de alfa: correndo, 62 → 79 fps | `features/wilds/wilds_thin_crown.gd` |
| Material opaco com teste de alfa | Tirar o teste; ele impede o descarte antecipado | troncos |
| Travada só na **primeira** vez do efeito | É shader compilando: desenhar uma vez no carregamento e **manter vivo**, escondido. Se o material é solto, o shader vai junto e compila de novo | `features/destruction/effect_prewarm.gd` |

## Armadilhas que já custaram tempo
- **Adiantou e não usou.** A previsão era jogada fora calada: comparação exata de `float` (usar `is_equal_approx`) e um raio da tempestade que tomava o lugar dela. Todo cálculo adiantado precisa de teste que prove que foi **usado**, e de um dono por quem lança.
- **Rascunho com dado velho.** O que a thread usa muda enquanto ela trabalha: copiar na thread principal o que vem da cena, entrar na **mesma fila** do estrago (senão copia um buraco meio cavado), guardar a hora do último estrago e refazer quando ela muda. O teste compara o chão previsto com o não previsto, amostra por amostra, também com um raio caindo no meio.
- **Rascunho pronto atrás da fila.** O que já está calculado aparece **direto no golpe**; se for para o fim da fila, espera o trabalho miúdo (na explosão cheia, 137 tarefas: a cratera aparecia segundos depois). E o que o golpe vai refazer (acertar as plantas) não se faz também ao abrir.
- **Adiantar não é baratear.** Medir o pior segundo por função antes de adiantar mais: no da explosão, criar as peças é ~2 ms de um quadro de 24 ms (com o perfil ligado); o resto é a física e o desenho delas voando, que é o efeito.
- **Nó fora da árvore não tem transformação global**: `to_local` e `global_position` devolvem zero com erro. Guardar o canto no mundo e contar a partir dele.
- **Nó solto com a fila ainda apontando para ele.** Tarefa com argumento tipado já solto dá erro de script e custou cerca de 30 ms. Tirar da cena na hora e só soltar quando a fila esvaziar.
- **Um lote único para o mundo todo** piorou: perde o corte por distância e o LOD. Lote por pedaço do mundo.
- **Aquecer shader que lê a tela** (`hint_screen_texture`): com ele no aquecimento, parado, o jogo ficou 3 a 4 fps mais lento em duas de três rodadas (cerca de 0,2 ms de GPU). Ficou fora do aquecimento. Suspeita ainda não medida: o primeiro corte de verdade cobrar o mesmo.
- **Desenho numa thread separada** (`--render-thread separate`): parado ficou um pouco mais rápido, mas o estouro da explosão caiu de ~25 para ~10 fps por 12 segundos, nas duas rodadas. Causa não procurada.
- **Cortes pequenos na mata densa que não pagam o código** (medidos com `--toggle`): lâmina de um triângulo nos tufos de 36 a 64 m 0,12 ms; sombra das frutas nada; o horizonte inteiro 0,23 ms. O peso está nas árvores (3,2 ms), no capim (1,8) e no SSAO (1,3).
- **Adiar tudo** também falha: a árvore caía 8 s depois da explosão. O que o jogador olha vai na frente da fila.

## Medir direito
- Comparar na **mesma pasta**: o mesmo commit em duas pastas deu números diferentes.
- Fixar o sorteio (raios da tempestade) nos dois lados; senão um raio a mais decide o resultado.
- Três ou mais rodadas, alternando os commits, com a GPU sozinha. Diferença menor que a variação entre rodadas não é resultado.
- Medir também **parado**: melhoria no estouro pode custar fps no resto do jogo.

```
# fps limpo, alternando dois commits numa worktree descartável (com a junction tools)
bash .claude/skills/performance/scripts/bench_ab.sh <worktree> 3 <base> <mudança>
# tempo por função e por fase do quadro
env PROFILE=1 OUT=<pasta> bash .claude/skills/performance/scripts/bench_ab.sh <worktree> 1 <commit>
python .claude/skills/performance/scripts/phases.py <pasta>/*.txt
```
No registro com `PROFILE=1`: `BENCH PROF` = ms por função em cada segundo (`MAX` = pior chamada), `BENCH SLOW` e `BENCH FRAME` = o que havia em cada quadro lento, com shaders compilados (`pipe_*`) e nós criados, `BENCH PHASE` = física, processo e desenho. As funções medidas ficam em `TARGETS`, no começo de `scripts/profile_functions.py`: acrescentar ali as da mudança nova (linha `no <arquivo> <função>` na saída = nome que mudou). O perfilador pesa; serve para achar, não para comparar.
