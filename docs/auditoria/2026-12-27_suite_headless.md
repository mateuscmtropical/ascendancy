# Suíte CPU da main de 27/12/2026

Base: `5f2333ad5a889173b7a28a9d72812e79be0bcf6c`. Godot `4.7.2.stable.official.ed1daf0bf`, GUT 9.7.1, Linux, renderer e áudio dummy. O projeto foi importado antes de executar os testes. Os 439 arquivos `tests/unit/test_*.gd` são executados sem filtros de caso, um processo por arquivo, com diretórios de dados de usuário independentes. Os **439/439** arquivos da main terminaram: **3.195 casos, 3.189 passaram, seis falharam, zero pendentes, 196.661 de 196.674 asserções passaram no console**. [Manifesto por arquivo](2026-12-27_suite_main.tsv), conferido contra todos os nomes de `tests/unit/test_*.gd`. A rodada da base levou **29 min 45 s** com três processos por vez. No candidato com os consertos do jogo, o [manifesto da execução canônica](2026-12-27_suite_candidato.tsv) cobre **439/439 arquivos, 3.199/3.200 testes passaram, somente um falhou, zero pendentes**; **196.698/196.699 asserções** no console. O projeto não está totalmente verde. As colunas de asserções dos TSV vêm do campo por caso do JUnit, que soma uma asserção a menos que o console em cada execução.

Doze trilhas foram substituídas só no checkout de teste por silêncio local (um segundo de Ogg Vorbis, com os mesmos caminhos e parâmetros de importação). O áudio original e a duração das músicas não foram verificados. Nenhuma trilha ou substituição é distribuída neste ramo. Não houve GPU, avaliação visual, medida de FPS ou de VRAM.

## Escudo e esquiva contra cinco slimes

Comando de uma luta: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/shots/creature_fight.tscn -- --creature=slime --tactic=guard --pack=5 --seed=4000`.

As seis sementes oficiais (1000–6000, passo 1000) vencem na base; as perdas arredondadas são 30%, 30%, 62%, **8%**, 44% e 47%. A asserção que falha exige que **cada** vitória custe mais de 15%. Identificar variabilidade não autoriza trocar a semente ou reduzir a meta.

Na 4000 a main anterior ao #293 (`3b548e57`) sofreu dez contatos: sete bloqueios e três fora do ângulo da guarda; 45,184/200 de vida perdida (22,592%), cinco derrotados em 6,35 s. Na base atual houve nove tentativas de contato: uma ficou fora do alcance e as outras oito encontraram o escudo pressionado, ativo e virado para o agressor. Foram bloqueios comuns, não aparos perfeitos nem esquivas. Somaram 15,616/200 (7,808%) em 7 s. O primeiro corte do jogador atingiu cinco slimes agrupados, o segundo atingiu três. Instrumentar as cenas localmente reproduziu os placares sem mudar os resultados. Nenhum limiar de teste, semente, dano, alcance ou defesa foi modificado.

## Correções comprovadas

**Título do aviso de nível.** `features/ui/level_up_banner.gd` escrevia `spacing_glyph=8` na fonte compartilhada do inventário. A fonte personalizada do título agora é uma cópia; o título mantém 8 px de espaçamento e as linhas comuns permanecem em 0 px. O texto “99 → 100” passou de 164 para 108 px, sem diminuir o texto de 24 px nem alargar a coluna de 112 px. Regressão em `tests/unit/test_level_point_rows.gd`. Os mesmos dois arquivos de teste de aviso/linhas: antes, 22/24 com o teste novo; depois, 24/24 (256 asserções). Diagnósticos de liberação final do motor idênticos nos dois ensaios.

**Primeira bola de fogo.** A cena do projétil carrega a classe `Fireball`, que usa `FireballSpell.charge_for`. O `preload` de volta para a própria cena em `FireballSpell` podia guardar um `PackedScene` sem nós. Três testes da base falharam com referências nulas. Em `features/combat/fireball_spell.gd`, a magia resolve a cena na preparação do nó uma vez e continua pré-aquecendo o efeito antes de jogar. Nenhum carregamento adicional por disparo. Carga, dano, velocidade, áudio e partículas mantidos. Regressão direta em `tests/unit/test_fireball_tiers.gd`; três arquivos de teste somaram 28/28 (136 asserções). Um processo Godot frio fora do GUT carregou primeiro a cena do projétil e iniciou uma carga verdadeira: na base, não nasceu projétil (exit 2); na correção, segurou uma bola, carregou por 0,4 s e lançou a instância na árvore da cena (exit 0).

**Estocada do bandido.** Na estocada `Driving_Thrust`, o clipe já leva o quadril à frente. A correção procedural extra, puxada pelo pé de trás, tornava inalcançável a âncora do pé da frente antes do avanço. Na base, o teste original mediu 68,185 mm de deslizamento num quadro (limite: 30 mm). A correção não muda o clipe nem o avanço do corpo. Em `features/player/footwork.gd` a compensação antiga é o padrão; apenas `BANDIT + lunge` a desativa em `features/mobs/arts/creature_feet.gd`, e a saída do golpe a restaura. `tests/unit/test_creature_feet.gd` mantém a sonda original **e** verifica o clipe e o golpe no mesmo ritmo em três sementes. Numa varredura separada de nove sementes e dois modos de relógio, o pior deslizamento medido passou de 69,509 para 0,02486 mm; o maior erro de contato após a correção foi 4,378 mm (limite preservado: 30). Sem mudança de geometria, IA, dano, alcance ou propriedades das armaduras.


**Limpeza das fixtures do herói.** Em `tests/unit/test_hero_motion.gd`, `tests/unit/test_hero_stride.gd` e `tests/unit/test_shield_on_back.gd`, o último resultado podia voltar de `Skeleton3D.skeleton_updated` e o GUT desalocava o próprio emissor durante o sinal. As fixtures agora agendam a liberação do jogador para depois do sinal; nenhuma alteração no jogador ou nas asserções. Antes e depois: 29/29 testes (84 asserções); quatro erros do motor ao sair dos testes antes, zero nos retestes.

Os cinco arquivos que comparam pés, passos e estocada passaram 41/41 no candidato integrado (154 asserções). As dez alterações de fonte/testes passam por `gdlint` e `gdformat --check`.

Não houve alteração nos testes de dificuldade. As três falhas originais de `test_fireball_tiers` foram `test_the_throw_sound_is_picked_by_the_charge`, `test_reaching_full_charge_cues_once_per_charge` e `test_a_charge_that_never_fills_never_cues`. As outras foram `test_the_label_fits_the_plan_up_to_the_top`, `test_the_bandit_lunges_on_his_feet` e `test_shield_and_dodge_cut_through_a_slime_group_with_real_effort`.

## Reprodução e limitações

A execução integral no candidato usou o comando do README, com o XML JUnit como saída, Godot **4.7.2** e dados de usuário separados. Os arquivos de código/teste nesta execução são os de `923a43450466e32b6bda31c79b71894694fbc458`. Duração: **46 min 29 s** de parede (46 min 14,505 s do GUT), exit **1** devido à única meta não atingida. A única mudança posterior em código/testes foi o teardown da fixture de escudo (`6a58e024`): rerodada isoladamente, 2/2 testes e 6 asserções, sem os dois erros de sinal vistos na execução integral. Os outros commits posteriores são apenas documentação.

~~~sh
godot --headless --render-thread safe --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit -gjunit_xml_file=/tmp/ascendancy-gut.xml
~~~

A execução integral não registrou `SCRIPT ERROR`, mas **não** foi livre de avisos: GUT listou 54 warnings, 57 usos obsoletos e 2.212 nós órfãos. No descarte de `test_dual_pairs`, o renderer dummy informou 132 vezes material nulo (168 na execução isolada da base); a limpeza diferida dos inimigos não resolveu em ensaio separado e não foi mantida. Os testes de bagagem ausente ou saves/PNG intencionalmente corrompidos também produzem diagnósticos esperados. No encerramento o motor comunicou 321.302 instâncias ObjectDB, 5.744 recursos e RIDs ainda alocados; não foram atribuídos a uma única alteração, nem demonstram isoladamente um vazamento com o jogo em uso. Não se modificou o motor ou a coleta de erros para suprimi-los.

A base e o candidato foram executados estritamente em CPU. Não foram medidos visual, FPS, VRAM, trilhas originais ou comportamento em Windows. A reprodução manual longa da mula em `tests/repro` é externa à suíte do README e não está contada. PR de armaduras, masmorras, main e regras de dificuldade não foram alterados.
