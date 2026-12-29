# Volt Snap · efeitos, combate e carga

27/12/2026 · `feat/magia-raio`, a partir de `5f2333ad`, revisão visual de `057be59c` com a paleta de `bf82f69c`.

## Efeitos desta revisão

O miolo branco passa por ciano e termina em azul. A cor da roda e da mira volta a (0,45, 0,73, 1). A referência orientou a sequência de concentração, clarão e dissipação. Não há material extraído dela.

- Na carga, a luz da mão pulsa sobre o herói. Partículas espiralam do corpo para a palma e outras orbitam o núcleo. As cargas II e III aplicam um véu azul-escuro de 8% e 16% atrás da interface. Ele pertence ao preparo e desaparece no cancelamento ou disparo, sem modificar a iluminação global.
- No disparo, uma luz na origem decai em 160 ms. A luz do contato acompanha a descarga. O brilho emissivo usa o bloom do Hub quando ativado nas opções. Os filamentos desenham ramificações, e o terceiro nível traz uma coluna visual de 14 m. A finalização por três toques mantém os 2,5 m.
- A trilha se desfaz em faíscas e fragmentos. A onda e as fissuras apagam em até 1,65 s. O plano acompanha a normal da superfície sob o impacto e pode ficar parcialmente oculto em terreno irregular. Não se aplica a paredes ou impactos altos.
- `volt_field.gd` compartilha uma malha de 192 partículas por emissor. `volt_dust.gdshader` calcula o movimento na GPU e `volt_echo.gdshader` desenha a onda e as fissuras. O pré-aquecimento inclui ambos. Nenhuma partícula aplica dano.

## Como jogar

Segure **Q**, aponte para a oitava fatia e clique. Um toque em **Q** repete a magia escolhida. **C** aceita toque ou carga. Para carregar pela roda, mantenha o clique na fatia e solte quando quiser disparar. Segurar Q sozinho continua abrindo a roda. Os losangos na mira mostram a carga alcançada e o limite pagável. A roda informa o próximo requisito.

## Progressão provisória

Os valores de balanceamento são propostas para teste. A tabela usa a classe FireballLevels do Opus com dados próprios em `features/magic/volt_levels.tres`. O teto considera Inteligência e saldo de mana. Sem mana para o primeiro nível de carga, ainda é possível lançar o toque por 8. Segurar além do teto não cobra outro disparo. A mana sai no golpe. Interromper o preparo não custa mana.

| Inteligência mínima | Estágio | Tempo segurado | Mana | Energia antes de atributos | Comportamento, visual e áudio |
|---|---|---|---|---|---|
| 10 | Toque | abaixo de 0,32 s | 8 | 36 | Primeiro contato. Três lançamentos próximos alternam dois arcos e um golpe descendente com estalo grave. |
| 10 | I | 0,32 s | 10 | 46,8 | Reforça o empurrão em até 0,42 m nos inimigos comuns. Anel na mão, filamentos no tronco e cauda elétrica ascendente. |
| 13 | II | 0,68 s | 14 | 59,4 | Um salto adicional de até 3,6 m. Coroa na cintura, segundo arco e estalo duplo. |
| 17 | III | 1,10 s | 20 | 73,8 | Até dois alvos secundários distintos. Descarga vertical, coroa no piso, filamentos ascendentes, impacto grave e pausa pesada. |

A energia de cada ramificação é 62% da principal. A linha de colisão termina no primeiro obstáculo. As ramificações conferem obstáculos separadamente. O raio vertical é visual e não repete o dano. O terceiro toque tem finalização própria sem conceder os saltos de uma carga III. A força aumenta também **entre** desbloqueios. Cada impacto passa uma vez por CreatureBlows.damage_of e HeroAttributes.damage_scale, com Inteligência. Nos primeiros pontos, o ganho é de 5% da base por ponto. A energia da tabela não representa dano garantido.

## Integração verificada em cópia

A pasta `magias` foi somente lida. Este ramo sozinho depende da base QuickSpell ainda em desenvolvimento. Depois de juntar a base do Opus e os arquivos do raio, aplique na árvore combinada, uma única vez, o patch que acompanha o commit.

```sh
git apply --check tools_src/volt_snap_integration.patch
git apply tools_src/volt_snap_integration.patch
```

O patch reconstruiu em uma segunda cópia os mesmos arquivos usados na validação. No Godot, importe as novidades antes de jogar. Se a base avançar, conferir os seguintes pontos.

- O patch registra a biblioteca volt em character_model.tscn, o nó VoltSnapSpell, recurso, ícone e listas de SpellWheel e QuickCast em player.tscn. O requisito vem de numbers.intelligence. A roda lê a tabela de carga e SpellCrosshair desenha o teto e as marcas.
- QuickCast mantém o comando de origem, a cobrança e a troca de gesto. SpellCaster usa a mira assistida e segura a pose durante a carga. PlayerDodge comunica o pulo aceito. BlowContact notifica a magia após dano positivo. O patch também atualiza test_quick_cast, test_spell_wheel e test_spell_wheel_input.
- Pendem a aplicação na junção definitiva, a localização e os créditos. Texto proposto para a ajuda — “Descarga. Toque para lançar um raio. Segure C ou o clique da roda para carregar. Aumente a Inteligência para atingir mais inimigos.”
- Arquivos específicos em features/magic/volt_snap_spell.gd, volt_snap.tres, volt_levels.tres e volt_arc.gd. Efeito em art/shaders/volt_arc.gdshader, animações em art/animations/volt_snap.glb, quatro WAVs em art/audio/volt_*, símbolo em art/ui/spells/volt_snap.png. Geradores em tools_src/volt_snap.py e draw_volt_snap.py. Os gestos reordenam poses do rig Quick Cast do próprio jogo. Efeitos sonoros originais do Sound, cortados e nivelados. Referência externa fora do repositório, sem áudio, música, símbolos ou personagens dela na entrega.

## Conferência do checklist

As linhas de arquivos compartilhados se referem à cópia integrada. “Feito” indica o comportamento conferido no escopo do raio. “Não verificado” identifica o limite da evidência.

| Regra | Situação | Evidência |
|---|---|---|
| Geral 1 · inspeção | Feito | Antes da edição, conferi QuickCast, SpellCaster, HitFreeze e o caminho Creature.take_world_impact → BlowContact. O flash, a reação e o dano existentes foram reaproveitados. |
| Geral 2 · ajustes e erros | Feito para o raio | volt_snap_spell.gd:16–25 expõe custos adicionais, potência, alcance do salto, fator, avanço, assistência, som e ombro. volt_snap.tres contém os tempos, energia, alcance de 12 m e raio de contato de 0,22 m. Avisos da bancada descritos abaixo. |
| Geral 3 · qualidade e 6 GB | Não verificado no notebook | Forward+ na T4, sem redução de qualidade no projeto. Não medi VRAM nem desempenho numa 3060 de 6 GB. |
| Geral 4 · ritmo e variedade | Feito | Vídeo da roda, clique, Q, C, três cargas e sequência com espada e rajada. |
| 1 · pausa local | Feito | blow_contact.gd:28 e volt_snap_spell.gd:221 chamam HitFreeze no contato. test_volt_snap.gd:124 confere o alvo, o herói, terceiro corpo livre, animação parada, tempo global intacto e câmera ativa. |
| 1 · tempos separados | Feito | hit_freeze.gd:11–16 mantém leve 35/50, espada 65/85, pesado 110/140 e bloqueio 80/90 ms. Finalização, carga III, crítico e morte usam pesado. A regra existente de escudo deixa a magia passar. test_blow_feel cobre a resistência de golpes de espada. |
| 2 · buffer | Feito | attack_windows.gd:3 define 120 ms. QuickCast recebe pedidos durante a pausa. test_volt_snap.gd:241,300 cobre pedido retido e espada no preparo. O pulo já no ar usa a regra geral de aterrissagem de 100 ms. |
| 3 · cancelamentos | Feito | quick_cast.gd:94,133,139 e player_dodge.gd:80. Troca de habilidade, pulo e esquiva cancelam a carga. Encadeamento em 0,24 s, espada liberada após o disparo. test_volt_snap.gd:208,260,300. |
| 4 · flash e reação | Feito | creature.gd:284–289, impact_tuning.gd:10–15 e test_volt_snap.gd:124. Flash emissivo de 70 ms no contato, deslocamento e reação de 100 ms. Slime comprime no vídeo. |
| 5 · direção e amortecimento | Feito | volt_snap_spell.gd:221 e camera_impulse.gd:17–63. Impulso na direção do impacto, com 60 ms de assentamento após a pausa. test_camera_impulse cobre direção e sobreposição. |
| 5 · intensidade | Feito | impact_tuning.gd:49–60. Leve 0,03 m, normal 0,055 m, pesado 1,7 vezes o normal, dano no herói 0,11 m. Prevalece a maior resposta simultânea. |
| 6 · sem trava | Feito | volt_snap_spell.gd:141, spell_caster.gd:243 e player_controller.gd:613. O inimigo mais próximo dentro de 60° orienta a interpolação. test_volt_snap.gd:227. |
| 6 · avanço | Feito | volt_snap_spell.gd:126. Passo de até 0,27 m com desaceleração quadrática e colisão, multiplicado por 1,5 no finalizador. Em movimento ou no ar mantém a locomoção do jogador. |
| 7 · transições | Feito | spell_caster.gd:172 usa entrada de 80 ms. character_model.gd:50–57 mantém as misturas de 80–150 ms de locomoção, saque, golpes, dash e stagger. |
| 7 · sincronização | Feito pelo relógio de combate | Quadro 9 a 60 Hz em tools_src/volt_snap.py, 0,15 s após iniciar o gesto. quick_cast.gd:235 dispara na física. Impacto, arco, faísca e som saem na mesma chamada em volt_snap_spell.gd:160. A espada conserva BlowTrack. Não foi adicionada uma segunda trilha de eventos para o raio. |
| 7 · SFX acima da música | Configurado, comparação em jogo não medida | Estalo na palma a −1 dB e camada de impacto a +1 dB no barramento Effects. Soundscape usa −12 dB com ajuste de batalha de −6 dB. A prévia foi gravada sem música a pedido. |
| 8 · chuva | Não alterada | Fora desta magia. A cena não usa chuva. |
| 8 · destroços | Não alterados | Nenhum modelo de destroço novo. Impact usa o sistema de destruição compartilhado. |
| 8 · SSAO e sombras | Mantidos | A gravação usa a iluminação do Hub e luzes locais sem sombras. Sem ajuste global. |
| R1 · antecipação | Feito | 0,15 s com recuo do corpo, eletricidade e extensão. O tempo de segurar é adicional. |
| R2 · arco | Feito | volt_arc.gd, _draw_arc e _channel. Canal ramificado de núcleo branco que afina e desaparece em 0,24 s. Arcos residuais até 0,52 s e faíscas até 1,26 s. |
| R3 · corpo e direção | Feito | Snap, Return e Break com rotação, mudança de altura e apoio. Em corrida usa o tronco sobre a passada. test_volt_snap.gd:99 verifica as versões livres e com broquel. |
| R4 · finalização | Feito | Terceiro gesto com largura adicional de 82%, raio de cima, som grave e pausa pesada. test_volt_snap.gd:241 e vídeo. |
| R5 · recuperação | Feito | O golpe descendente sustenta a pose, recolhe o braço e volta à guarda até 0,70 s. A espada permanece na outra mão. Recuperação cancelável. |

## Gravação dos efeitos

`../fotos/magia-raio/Volt_Snap_Efeitos.mp4` usa o Hub do jogo na estrada em (−110, −57), com horário 0,73 e câmera do jogador. O áudio vem do próprio jogo com o canal de música silenciado. O contador no canto mede o processo de captura quadro a quadro, que inclui a escrita do filme. O desempenho em tempo real foi medido separadamente.

Na primeira passagem, a luz perto do herói deixava partes da estrada quase brancas e o anel de partículas ficava de perfil. Após comparar o preparo, a descarga e os rastros com a referência, reduzi a contribuição branca, ampliei a faixa azul, orientei a órbita de partículas para a câmera e alonguei os filamentos que puxam energia para a mão. A coluna é concentrada no alvo e a câmera continua livre durante o golpe.

## Desempenho

Godot 4.7.2, Vulkan Forward+, Tesla T4 compartilhada, 1280 × 720, VSync desligado, sem gravador nem FPS fixo. A cena `tests/shots/volt_reel.tscn` aceita `-- --time-of-day=0.73 --bench`. O modo de medição seleciona Volt Snap via QuickCast.pick e carrega por C, para evitar perda do clique em quadros demorados. O filme usa a roda. O intervalo de parede entre eventos frame_post_draw inclui o mundo e a simulação. A contagem cobre carga, disparo e resíduos. O tempo de GPU cobre a viewport inteira, com atraso de leitura do renderizador. O pico de memória corresponde ao contador de vídeo do Godot durante esses quadros.

| Rodada | Quadros ativos | FPS | Pior quadro | GPU mediana / máxima | Pico de vídeo |
|---|---:|---:|---:|---:|---:|
| Hub com outra gravação na T4 | 97 | 3,26 | 570,36 ms | 13,95 / 77,94 ms | 2.950 MiB |

A medição preliminar com a magia antiga registrou 2,67 FPS em 47 quadros, pior intervalo de 4.545 ms e 4.328 MiB. Ela teve conversões de ASTC para RGBA8. A nova cópia usou texturas BC7 do projeto. Como também mudaram o aquecimento e a carga da máquina, não atribuo a diferença ao raio. Uma execução que lançou StarDart foi descartada. A T4 tem mais de 6 GB. A medição de memória não certifica a taxa de quadros de uma placa de 6 GB.

## Prova de combate anterior

A prévia de combate anterior é `../fotos/magia-raio/Volt_Snap_Combate.mp4`. O arquivo antigo Volt_Snap.mp4 é da primeira versão. Essa gravação anterior tem 17 s, 1280 × 720, 60 fps, H.264 e AAC. A trilha veio da captura do jogo com Music silenciado, sem montagem de áudio. Pico medido de −1,9 dBFS. Imagens na mesma pasta em Roda.jpg, Finalizador.jpg, Preparo.jpg, Carga_I.jpg, Carga_II.jpg e Carga_III.jpg.

Usei a cena `tests/shots/volt_reel.tscn`, derivada de SpellReel. Ela automatiza as ações do jogo, aponta a fatia com SpellWheel.point e segue os inimigos pelo yaw e pitch da câmera normal do herói. Não seleciona a magia por atribuição direta. Durante a descarga, a haste de ombro passa suavemente de 0,35 a 1,55 m e retorna. Na prévia anterior, bancada plana com piso do jogo e inimigos ativos, sem câmera lateral ou corte de cena. O roteiro altera Inteligência e repõe recursos entre demonstrações. A barra de vida ampliada é da bancada. O começo do traço pode se sobrepor à própria mão. Nos recortes conferidos, a trajetória fica visível acima ou ao lado do herói.

| Instante aproximado | O que conferir |
|---|---|
| 1,75–2,50 s | Q, ponteiro, oitava fatia e clique. A roda mostra o nível atual e o próximo requisito. |
| 2,67 / 3,03 / 3,43 s | Contatos de clique, toque em Q e C. Terceiro gesto com pausa pesada e descarga descendente. |
| 6,38 s | Carga I pelo clique segurado. Um contato. |
| 9,17 s | Carga II por C segurado. Dois contatos no mesmo quadro. |
| 11,25 / 11,60 / 12,02 s | Os três patamares da última carga. O anel permanece ativo em todos. |
| 12,48 s | Carga III. Três contatos no mesmo quadro. |
| 14,35 / 14,48 / 15,05 / 16,17 s | Raio, SLASH_DIAGONAL, raio e Gust escolhido pela roda. |

## Validação e limites

Godot 4.7.2 apenas no Colab. Cópias próprias em `/content/raio/game`. Testes na CPU. Renderização Forward+ na T4 via `/content/gpu.sh`. Sem criar ou apagar máquinas. A primeira filmagem mostrou interrupções por inimigos e perda precoce dos filamentos. A versão final mantém a interrupção por dano, inicia o combo a maior distância e usa slimes na demonstração de carga. O efeito preso à mão não executa o temporizador do raio disparado. O teste de segurar confere essa diferença.

- GUT na integração final — **92/92**, 395 verificações em oito arquivos. test_volt_snap 17, test_quick_cast 16, test_starter_spells 13, test_spell_wheel 11, test_spell_wheel_input 9, test_camera_impulse 6, test_blow_feel 17 e test_creature_flinch 3.
- Sem erro de script ou compilação de shader nos registros finais. Houve avisos de filhos não liberados em starter_spells, blow_feel e creature_flinch e um órfão no resumo. Na T4 houve conversões ASTC e avisos de recursos, shaders e RIDs ainda ativos ao fechar a bancada. A suíte completa e sessões longas não foram medidas.
- gdformat e gdlint conferidos nos scripts da entrega e nos scripts compartilhados alterados. O patch usa espaço de contexto antes de linhas GDScript indentadas por tabulação. O diff externo do arquivo .patch pode apontar esse prefixo. O conteúdo aplicado foi comparado byte a byte com os arquivos da cópia usada nos testes.
