# Andar 1: passagem para a sessão na nuvem

Ramo `andar1/completo`. Atualizado em 22/12 (rodada 1). Quem lê isto só tem o GitHub: sem o PC do dono, sem Colab, sem
as imagens de referência. O desenho completo está em `docs/review/andar1_completo.md` (leia inteiro antes de
começar); aqui está a ordem, o estado e o que não cabe lá.

## 1. O que o dono pediu, nas palavras dele

- "Eu quero que mande um agente fazer o resto do andar. Tipo, ser criativo dentro da premissa e sabendo que esse é o
  andar 1, quero que ele bole tudo que está faltando, mobs, estradas, cidades, tipo um Riders of Icarus 2, Sword
  Art Online (anime), Overlord (anime) como inspirações, Dragon's Dogma 2. Quero que ele me surpreenda e seja
  criativo." "O objetivo dele é finalizar o andar, não jogando e sim criando o que falta."
- "Não precisa depender de mim, vai fazendo. Só tem que ser bonito o mapa, e tem que ser legal. Não deve ser aqueles
  3D vagabundos que tu já fez na versão das cidades."
- "Lembra que se for decidir, usar outros jogos como referência."
- As cidades geradas de hoje ele já chamou de "ridículas", por serem genéricas e vazias.

Regras que valem sempre:

- `world/floors/floor1_layout.json` é a planta dele: posição de cidade, vila, posto, bandido e chefe não muda.
- A régua de beleza é a vila inicial. A maquete vale como posição e escala, nunca como qualidade. Casa das cidades
  atuais não se reaproveita sem refazer.
- Inspiração é clima e ideia de sistema: nada de nome, personagem, mapa ou arte de outro jogo. Nome de cidade real,
  foto de referência e material de terceiro nunca entram no repositório nem em commit.
- Modelo só por código/Blender ou pacote CC0 que já está no projeto. Baixar modelo, gastar dinheiro e publicar
  precisam do sim do dono.
- Número escolhido por nós é marcado "número do Claude". Texto dentro do jogo em inglês.
- fps não pode piorar: peça repetida em lote, distância de visão, malha simples de longe. Medir antes e depois.
- Commit e push só neste ramo, nunca na main, nunca force. Quem junta na main é o coordenador.
- Não mexer no que é de outra frente: masmorra das armaduras (`masmorra/armaduras`), cavaleiro
  (`arte/cavaleiro-azul`, `chefe/cavaleiro-fases`), golpes, duas armas, inventário.

## 2. As duas imagens de exemplo dele, em palavras

São exemplo de nível, não planta para copiar.

1. **Cidade e aqueduto.** Vista alta, em voo, das costas de uma criatura alada. Cidade murada que sobe uma encosta,
   telhado vermelho aparecendo por cima do muro, castelo no topo. Aqueduto de dois andares de arcos cruza a água
   até a cidade; em primeiro plano, outro trecho dele quebrado. Torre de pedra sozinha num penhasco. Rio verde
   entre falésias até o mar. Campo de trigo dourado. Montanha azulada ao fundo.
2. **Vila sob a muralha.** Caminho de terra que sobe até uma vila de casas de pedra embaixo e enxaimel em cima, em
   níveis na rocha. Atrás dela, uma muralha antiga gigantesca talhada na montanha, com estandartes compridos; as
   casas ficam minúsculas ao pé. Torre redonda e arcos em ruína na subida. Fumaça de chaminé e neblina.

O que as duas têm em comum e nós devemos ter: vários marcos altos com silhueta própria por vista; coisa enorme ao
lado de casa pequena; cidade que segue o relevo em níveis; ruína antiga ligando lugares; água, falésia, plantação e
estrada no mesmo quadro.

## 3. Estado em 22/12 (rodada 1)

O dono delegou as decisões e revisa depois. **Tudo abaixo é escolha e número do Claude; o dono não escolheu nenhum.**

### 3.1 A rua de Glasshaven: montada, espera o olho do dono

Está no jogo, no portão sul da cidade grande (3650, -3304). Fotos: `docs/review/glasshaven/`.

- **Rua** de uns 110 m que sobe 14 m em duas curvas, do portão ao largo; mirante na segunda curva.
- **14 casas**, nenhuma repetida: as quatro do plano (padaria, sobrado de balanço, casa-torre, casa-arco) e dez
  da mesma oficina com planta, telhado, cor e enfeite próprios. Telha, pedra e viga são peças de verdade.
- **Muro novo** com portão de duas torres, no lugar de 100 m do antigo. **Oficina de vidro** com forno aceso.
- **Largo** com chafariz do globo de vidro preso por correntes, duas bancas, bancos, pombas que levantam com quem corre.
- **Caminhos:** a rua; a escada da padaria, direto ao largo; e o de cima: escada por fora da casa-torre, ponte,
  canal do aqueduto, quarto do guarda da comporta, pulo na carroça de feno.
- **Segredo:** baú no quarto, uma vez só: 1 Mana Crystal, 2 Health Potion e 80 moedas.
- **Gente:** 18 pessoas (sentinelas, padeira que vende, vidreiro, vendedora de poções, conversas, a menina da pipa,
  três que andam pela rua). De noite as lanternas acendem uma a uma, rua acima.
- **Entra-se só na padaria e no quarto.** As outras portas são fechadas (o plano pedia térreo oco em todas).

### 3.2 Os Arcos Longos: primeiro trecho

Uns 750 m de aqueduto, da quebra ao lado da cidade até a boca da nascente na serra, por cima da garganta, com
dois andares de arcos onde é fundo. Sobe-se pela boca e anda-se no canal até a quebra, de frente para a cidade.
Falta: rio na garganta, o ramo partido até o posto do meio, o resto até a vila leste (há serra de até 170 m no
caminho reto) e a missão da água.

### 3.3 De que jogo saiu cada decisão nova

| Decisão | Jogo | O que peguei |
|---|---|---|
| Casas empilhadas à vista do portão | Skyrim, Whiterun | níveis, com marco no alto |
| Telha vermelha com alguns telhados verde-água, pedra fria | Genshin Impact, Mondstadt | cor quente contra pedra |
| Andares que avançam, enxaimel, placas de ofício | The Witcher 3, Novigrad | cada casa diz quem mora |
| Escada, telhado, canal, quarto, descida sem volta | Elden Ring, Stormveil | subir é escolha e paga |
| Quarto com cama feita e baú | Zelda Breath of the Wild | história sem texto |
| Cair no feno | Assassin's Creed | descida segura |
| Pombas que levantam | Assassin's Creed II | o herói mexe na praça |
| Arcos que se veem de longe e se andam por cima | imagem 1 do dono; Elden Ring | a obra é o caminho |

São de memória: não havia as fotos oficiais nesta sessão para pôr ao lado.

### 3.4 O que foi conferido

- **A pé, no jogo inteiro sem tela, com o herói de verdade** (`haven_walk.tscn`): rua em 23 s, escada da padaria em
  14 s, caminho de cima com o pulo no feno em 22 s, arcos em 177 s.
- **Testes novos:** `test_glasshaven` 11/11, `test_long_arches` 5/5.
- **As 5 falhas herdadas das estradas:** resolvidas. Uma era defeito de verdade: a estrada rebaixava a margem do rio
  (17 pontos abaixo da água); agora ela passa a vau. As outras quatro eram teste antigo e foram atualizadas com motivo.
- **Suíte inteira:** 293 arquivos, um processo por arquivo, 2.171 testes, 2.166 passaram na primeira passada. Das 5 falhas,
  uma era o teste do muro da cidade esperando o portão sul antigo (atualizado, 11/11). As outras quatro
  (`test_blast_ground`, `test_scar_flora_areas`, `test_sword_and_shield`, `test_village_folk`) são erro interno do
  motor sem tela, com três testes ao mesmo tempo ("Parameter t is null" e parecidos); as quatro passam sozinhas. Não
  conferi se a main tem a mesma oscilação.
- **Desenho por vista** (software, 960x540, sombras incluídas): portão 782 desenhos e 2,15 milhões de triângulos; rua 794 e 2,45;
  largo 533 e 1,84; canal 661 e 2,27; mirante 386 e 1,18. Sem a malha de longe eram 3 a 6 milhões,
  ainda sem o chão do mundo na conta. Não dá fps.
- **Old Barrow:** 13/13. A copa nova foi vista na sonda e lê como árvore. O embarque pelo cesto falhava **só no
  roteiro**: o herói nascia antes de o chão ter colisão, caía e voltava à praça. Consertado: 2 de 2 embarques.
- `GENERATOR_VERSION` segue 12 (a main está em 10 e o 12 ainda não foi lançado).

### 3.5 O que ainda está feio ou por provar

1. **O resto da cidade é o antigo.** Do largo e do canal se vê o campo marrom com as casas de caixa.
2. **O muro novo não combina com o velho**, bem mais claro, que continua dos dois lados.
3. **fps não medido.** O trecho é pesado (1,7 milhão de triângulos de perto, trocados por malha simples a uns 50 m).
   Precisa do PC: `fps-bench` na rua, no largo e no canal, contra a main.
4. `art/glasshaven` tem 48 MB (20 MB comprimidos). Regerar tudo reescreve os arquivos: juntar mudanças antes.
5. **Só o portão foi fotografado no jogo completo** (`jogo_completo_portao.jpg`: levou 14 min e 11,5 GB). As outras
   fotos são do palco leve, com a luz e o chão do jogo, mas sem relva alta, serra ao longe nem bichos.
6. Magia não quebra nada da rua: parede, telha e muro não reagem, e pelo código a cratera abre por baixo do
   calçamento (não testado).
7. A gente nova não tem voz própria. O lago, os postos e as vilas não mudaram.
8. Fora desta frente, visto uma vez num roteiro em que o herói morreu: `player_combat.gd:404` (`drop_at_fall`)
   recebeu um objeto já apagado e deu erro de script. Não investiguei nem mexi.

### 3.6 Perguntas para o dono

1. A rua está no nível que você quer? Se sim, o resto da cidade segue este molde.
2. O prêmio do baú (1 cristal, 2 poções, 80 moedas) está bom?

## 4. Próximo passo

1. No PC: abrir a rua, olhar de dia e de noite, medir fps.
2. Quarteirões antigos trocados (sim do dono em 23/12/2026): `WildsHavenPlan` (`world/`) põe as dez casas da rua
   em fileiras sobre ruas novas, com feiras, quintais e bandeirolas; três malhas por casa (perto, longe, massa) em
   lote. Falta levar o muro novo à volta toda, dar gente aos quarteirões e medir fps no PC.
3. O rio da garganta e o ramo partido dos arcos.

## 5. Depois da rua, em ordem

A tabela com o critério de pronto de cada item é a §12 do plano.

1. Glasshaven inteira, com estufa no topo.
2. The Long Arches e o rio da garganta.
3. Anchor Wall e Anchorfoot (§9.2), a imagem 2 do dono.
4. Vida na estrada: carroça, pedágio, viajantes.
5. Bichos novos, um por vez: Thresher, Linkmite, Shelltick, Goblin Carter, Lantern Heron.
6. Tower Roc e as elo-torres.
7. Lugares de chefe que faltam.
8. Spirewick, postos, lago.
9. Missões, segredos e o mapa do jogador (`art/map/floor1.webp` ainda não mostra as estradas novas).

No fim o ramo recebe as outras frentes; o coordenador diz quando cada uma está pronta.

## 6. Comandos

Godot 4.7.2 estável, Linux, e Blender 5.2.3; rodar da raiz do repositório.

```bash
# importar (sempre antes de qualquer teste; sem isso o modelo novo sai branco)
godot --headless --audio-driver Dummy --path . --import
# um teste
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_old_barrow.gd -gexit
# formato e lint (gdtoolkit 4), linha até 100
gdformat --check <arquivos> ; gdlint <arquivos>
# modelo
blender -b --factory-startup -P tools_src/build_old_barrow.py -- --preview <pasta>
# passeio da Old Barrow com o herói de verdade, sem tela
godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/shots/barrow_day.tscn -- --ride=ramp,board,raid
# modelos da rua e dos arcos (com `pip install bpy==5.2.3` dispensa o Blender; todos ou só os nomes dados)
python3 tools_src/build_glasshaven.py [peça ...]
# fotos leves da rua (Vulkan por software, uns 25 s por vista)
xvfb-run godot --path . --resolution 960x540 res://tests/shots/haven_shots.tscn -- --shot-out=/tmp/rua.png --eyes="largo:2.5,68.5,15.6,-8,82,15.6" --time-of-day=0.62
# o herói de verdade a pé, sem tela
godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/shots/haven_walk.tscn -- --walk=street,steps,high,arches
# fotos de pontos do andar (precisa de Vulkan; o de software levou 14 min e 11,5 GB na nuvem: rodar sozinho)
xvfb-run godot --path . res://tests/shots/floor_tour.tscn -- --shot-out=/tmp/tour.png --stops=nome:x,z,altura,alvo_x,alvo_z,alvo_altura --time=0.25 --wait=60
```

Dia: 0 nascer do sol, 0,25 meio-dia, 0,5 pôr do sol, 0,75 meia-noite.

## 7. Armadilhas já pagas

- O `.import` é que liga o material do jogo ao glTF. Modelo novo precisa dele no commit; `.import` alterado sem
  querer, não.
- Script novo ganha `.uid` no import: commitar junto.
- O projeto usa GUT. Laço aninhado e arquivo acima de 500 linhas não passam na revisão.
- Mudar o relógio não move a Old Barrow na hora: chamar `settle()` depois, senão câmera e herói ficam relativos à
  posição antiga dela.
- Foto: esconder os `CanvasLayer` e desligar o `SightClearer`, senão bicho some e sobra o balão.
- Vulkan de software não mede fps.
- `shell.bin` da Old Barrow tem 5,3 MB: não regerar sem motivo, incha o repositório.
- A guardiã e o mascate ainda não têm voz própria.
- Classe nova (`class_name`) só existe para os testes depois de um `--import`: não criar script com a suíte rodando.
- A suíte em paralelo cabe em 3 processos; junto com o jogo inteiro na tela por software falta memória.
- `blender.org` é bloqueado na nuvem; `pip install bpy==5.2.3` funciona.

## 8. Registro das rodadas

### Rodada 1: 22/12/2026, 00:15 a 02:00 UTC (aproximado)
- Commits: do `WIP: model Glasshaven's first street by script` até o último deste ramo.
- Testes: ver §3.4. Lint limpo nos arquivos novos.
- Parou em: rua e primeiro trecho dos arcos prontos para revisão. Nada pela metade no código.

### Rodada 2: 22/12/2026, parada às 20:50 (hora do dono), no meio

**Está no ramo:** Westfold (elo partido de 64 m com moinho dentro, terreiro, trigal, gente, missão The Late Harvest), os
bichos Thresher e Linkmite, e as correções 1 a 12 da revisão cega, cada uma com teste.

**Os modelos em `art/westfold` e `art/creatures/thresher` são de uma rodada antes do código.** Depois deles mudaram, só no
código: materiais com normal, roughness e metal (palha, saco, ferro forjado), meda mais redonda de longe, cascalho do caco
assentado, UV do Thresher, e o caminho (`way`) gravado no `plan.json`. Até refazer, `test_westfold` falha no teste do caminho.

**Última prova (22/12, antes dos materiais novos):** `test_old_barrow` 17/17; `test_westfold` 12 de 13; lugares, relva,
pedaços e marcas 42/42. Suíte inteira: não rodada. fps: não medido. Foto no mundo inteiro: só a do trigal.

**Defeitos achados pelo herói andando sozinho (`tests/shots/westfold_walk.tscn`), abertos:**
1. A subida **para no último lance da escada do moinho** (8,3; 13,9; -1,6): a cabeça bate na beira da galeria. Afastar a
   escada da torre: `reach` em `stair`, `gallery` e `way_up` de `westfold_mill.py`, de `FOOT + 0.72` para uns `FOOT + 1.1`.
2. No alto do elo o corpo não cabe em três pontos perto do baú (x 5,5 a 6,2; altura 64). Ver baú, mastro e cerca.
3. O Linkmite se fecha, mas em 45 s nenhum virou de costas contra o caco. Ver se o roteiro ou a tática está errado.
4. No teste da noite o Thresher já estava a 3,5 m e lutando: o roteiro nasce perto demais; não prova o andar escondido.

**Ordem para continuar:**
1. Acertar 1 e 2; rodar `python3 tools_src/bake_westfold_looks.py`, `build_westfold.py` e `build_thresher.py` no Blender,
   importar, rodar `test_westfold` e `westfold_walk` até subir ao topo.
2. Juntar `origin/conserta/junta-22` (6 commits novos) e rodar a suíte inteira.
3. Fotos no mundo inteiro, de dia e de noite, e fps com e sem a região, em máquina com placa.
4. Turno seguinte: quarteirões antigos de Glasshaven, com o que o dono disser da rua.

**Regra AAA (dono, 22/12), o que ainda não cumpre:** folhas (`haven_leaf`), telha, pedra, reboco e calçamento de Glasshaven
sem mapa de roughness; Old Barrow (`barrow_cloth`) e pombas em cor chapada; quarto do guarda e padaria sem `ReflectionProbe`.
