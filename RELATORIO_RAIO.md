# Volt Snap · Descarga

27/12/2026 · `feat/magia-raio` a partir de `5f2333ad`. Uma magia inicial. Todos os arquivos são novos. A pasta do Opus ficou intacta.

## Experiência

O herói recolhe a mão esquerda e dispara um raio curto. O segundo lançamento volta pelo outro lado. O golpe sai durante a extensão do braço. O canal violeta com núcleo branco muda de traçado, se apaga e deixa faíscas. Há luz local e um estalo curto, sem trovão, clarão de tela ou explosão de área.

A mira travada tem preferência. Sem trava, o raio procura um alvo perto da linha de mira. O primeiro contato de `FireballPath.first_hit` recebe um único `Impact` marcado como magia. A curvatura e as bifurcações são visuais. O dano segue o sistema de impacto do jogo, com um pequeno raio de contato. Não há salto de alvo, atordoamento elétrico extra nem dano contínuo. Um erro de mira termina no limite de alcance sem impacto.

## Ajustes provisórios

Todos os valores de balanceamento são propostas para teste. Em `features/magic/volt_snap.tres`, Inteligência 10, mana 8, energia 36 antes dos modificadores, alcance 12 m, raio de impacto 0,22 m, disparo em 0,15 s, repetição após 0,40 s, gesto de 0,70 s, recuo 0,14 e impulso aéreo 0,9. Em `volt_snap_spell.gd`, cone total de assistência de 15° e raio de varredura de 0,055 m. Avaliar sobretudo o custo por acerto imediato contra os três dardos.

## Integração

O ramo isolado depende da base das magias iniciais. Juntar primeiro o trabalho do Opus com `QuickSpell`, `QuickSpellNumbers`, `QuickCast`, `SpellTouch` e `Impact.is_spell`. Depois de trazer este commit, conferir e aplicar o patch opcional a partir da raiz da árvore combinada.

```sh
git apply --check tools_src/volt_snap_integration.patch
git apply tools_src/volt_snap_integration.patch
```

O patch foi preparado sobre a versão em andamento de 27/12. Se as cenas mudarem, conferir os seguintes pontos.

- Em `features/player/character_model.tscn`, registrar `art/animations/volt_snap.glb` como biblioteca `volt` do AnimationPlayer.
- Em `features/player/player.tscn`, acrescentar o nó VoltSnapSpell com o script e o recurso de números, apontar model e aim_from para CharacterModel. Adicionar a QuickCast.spells e ao fim das quatro listas de SpellWheel, com `art/ui/spells/volt_snap.png`. Preservar a ordem das outras sete fatias.
- A roda lê título, cor, mana e Inteligência pelo recurso. A base consultada já usa `numbers.intelligence` em SpellWheel. Evitar duplicar o requisito. Conferir o painel de atributos se o requisito passar do nível inicial.
- Atualizar as contagens e direções nos testes da roda e de QuickCast. O patch inclui esses ajustes.
- Pendem a escolha final do nome, os textos de ajuda, README e créditos na junção. Sugestão em português — **Descarga**. “Dispara um raio da palma até o primeiro obstáculo. Pode ser usado em movimento.” Em inglês — **Volt Snap**. “Fire a lightning bolt from your palm. It strikes the first obstacle in its path.”

## Origem

Gesto próprio com quatro clipes, dois movimentos com e sem broquel. `python3 tools_src/volt_snap.py` reamostra poses do rig e dos clipes Quick Cast do projeto, com nova sequência e tempos. O gerador aceita o caminho do GLB de origem como argumento. `python3 tools_src/draw_volt_snap.py` desenha o símbolo com a moldura compartilhada de draw_starter_icons. Dependências de geração incluem NumPy e Pillow. O efeito usa geometria procedural e shader próprio. Estalo original gerado com Sound, filtrado, recortado e convertido para WAV mono. Nenhum trecho de áudio ou imagem da referência foi incorporado.

## Validação e prévia

Godot 4.7.2 no Colab, cópias privadas em `/content/raio/game`. CPU para o GUT, T4 pelo `/content/gpu.sh` para desenhar. O lançador não existia na T4 e foi instalado sem sobrescrita a partir de `../colab/gpu.sh`. Nenhuma máquina criada ou apagada.

- A rodada do raio, QuickCast e demais iniciais passou em 34/34. O teste de mana lê o valor logo após a descarga para separar custo e regeneração.
- Com o patch aplicado na cópia e a versão atual de spell_crosshair.gd do Opus, 54/54 testes e 239 verificações em test_volt_snap, test_quick_cast, test_starter_spells, test_spell_wheel e test_spell_wheel_input. A cópia anterior da mira falhava no tamanho do controle. O GUT apontou filhos não liberados na suíte das iniciais e um órfão grass_fire_ring no teste da roda. Não rodei a suíte inteira.
- O teste novo cobre bloqueio por criatura ou parede, limite de alcance, remoção do efeito, custo, dois disparos e quatro clipes. gdformat e gdlint passaram. O patch passou em git apply --check sobre a base consultada.
- Em `../fotos/magia-raio/`, Volt_Snap.mp4 (7,87 s, 1280 × 720 a 60 fps), Jogador.jpg e Lateral.jpg. A bancada plana do SpellReel usou temporariamente a primeira posição para disparar o raio. A visão lateral usa piso mais escuro. A visão de jogo ainda encobre parte do arco quando o alvo está alinhado com o herói. A curva visual à esquerda e a borda violeta melhoraram a leitura. O vídeo mostra as duas câmeras e uma repetição a 25% da velocidade. O som isolado foi sincronizado aos quadros de disparo na montagem, com a repetição muda. A mixagem completa do jogo fica para a integração.
- Houve conversões de textura ASTC e avisos de recursos e shaders não liberados ao fechar a bancada. Sem medição de desempenho ou validação no mundo aberto.
