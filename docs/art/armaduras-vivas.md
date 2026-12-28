# Armaduras vivas: revisão guiada pelas referências do autor

## Segunda rodada (28/12): guerreiro novo, costas, silhueta e a alma que acorda
Vale por cima do resto deste arquivo, que descreve a primeira rodada (assassina, arqueira e maga). Medidas e forças novas são do Claude, o dono não escolheu.

- **Guerreiro:** corpo próprio (living_armor_warrior.glb, 24.596 triângulos): elmo fechado com cruz de latão e respiros, penacho rasgado, couraça em camadas, corrente, capa rasgada com o losango, tabardo, ombreiras e grevas. Escudo próprio (art/weapons/escudo_do_juramento.glb, 1.932 triângulos), curvo, com tábuas, aro, rebites e umbo; curto o bastante para a espada passar por baixo na pose de guarda. Gerador: tools_src/build_living_armor_warrior.py (bpy), com os mapas de tools_src/armor_maps.py. O living_armor_body.glb continua no repositório como esqueleto de referência dos geradores e corpo da cena; ninguém mais o veste. Armadura sem classe usa o guerreiro.
- **Maga:** costas com manto pregueado, faixas creme, galão de bronze, quatro fechos com pedra que acende e gola de lâminas atrás do capuz (30.780 triângulos).
- **Assassina:** lâminas de aço nos ombros, o losango partido do juramento (o fio de dentro acende com os olhos) e duas facas cruzadas na cintura (29.800 triângulos). O pano dela e o da arqueira ganham uma luz de borda leve (LivingArmorModel.RIM_LIT).
- **Cores que leem na distância de luta:** na primeira rodada o pano da assassina devolvia 0,004 de luz e o da arqueira 0,018, contra 0,13 a 0,18 da maga: as duas viravam silhueta na penumbra. A assassina passou a manto ameixa, arreio claro e aço prateado sobre couro carvão; a arqueira, a lã oliva, couro caramelo e cobre. A malha da arqueira não mudou. As cores saem do carvão das referências do autor, e ele ainda não as aprovou.
- **A alma (features/mobs/armor_soul.gd):** nasce no primeiro despertar: clarão frio, fagulhas, névoa azul que nasce dentro do corpo e só aparece em volta dele (não tapa o rosto nem o emblema das costas), luz que sobe no golpe e escapa para cima na morte. Uma OmniLight sem sombra por armadura acordada, que some a 22 m; dormindo, não custa nada. Os materiais são aquecidos na carga (ArmorSoul.warm).
- **Os golpes (features/mobs/armor_strikes.gd):** antes do acerto, brasas correm para a arma e o fogo frio sobe por ela; no golpe, a lâmina deixa uma lua de fogo (soul_edge.gd) com línguas e fagulhas; quem atira estala na boca da arma e o virote vai aceso (soul_bolt.gd). No herói abre um talho de luz e um clarão na cor de quem bateu (shot_sting.gdshader), mais a explosão, as ondas e as brasas dos projéteis (shot_contact.gd, shot_bloom.gd), que já existiam. Cores: guerreiro azul com faísca quente de aço, assassina violeta com dois talhos cruzados, arqueira azul-esverdeado, maga azul. Dano, tempo e alcance não mudaram. Materiais aquecidos na carga da fortaleza.
- **Olhos:** azul fundo e força 4 (9 no golpe). A cor clara do arquivo, acesa a 6, saía branca.
- **Como conferir:** tests/shots/armor_look_keep.tscn (fotos), tests/shots/armor_wake_film.tscn (vídeo) e tests/unit/test_armor_soul.gd, test_living_armor_designs.gd. FPS e VRAM desta rodada **não foram medidos**.

| Corpo | SHA-256 (início) | Triângulos | Bytes |
| --- | --- | ---: | ---: |
| Guerreiro | 539bf7cd | 24.596 | 4.163.868 |
| Escudo | c60713d5 | 1.932 | 1.365.644 |
| Assassina | 2e735275 | 29.800 | 1.901.052 |
| Maga | 9c14f9d0 | 30.780 | 4.348.488 |
| Arqueira (só cores) | 72cb1a98 | 25.022 | 1.608.080 |

## Primeira rodada

O visual anterior não foi aprovado pelo autor. Esta rodada refaz os três corpos tomando as imagens que ele forneceu como referências de roupa, proporções e materiais, em vez de adaptar apenas armaduras históricas. As imagens privadas não foram adicionadas ao GitHub, nem um pixel de stock foi copiado para texturas: todas as malhas, estampas, normal maps e superfícies são do projeto/geradores originais.

- **Assassina, couro negro e capa longa:** capuz pontudo fundo, máscara escura, correias cruzadas, faixas sobrepostas com fivelas, túnica preta dividida, capa até perto da panturrilha e botas. Mantém a adaga do jogo.
- **Arqueira, aço e capuz de tecido:** cowl/máscara escura, peitoral angulado, tecido e couro no abdômen, placas horizontais articuladas nas ancas sobre os painéis abertos, grevas e bolsa de virotes. Mantém a besta do jogo.
- **Maga, brocado e aço ornamentado:** capuz e painéis claros com ornamentos dourados originais, manga/vestes em marrom quente, aço azul-acinzentado no gorjal, ombreiras e grevas, faixas da cintura e robe aberto em movimento. Mantém o cajado do jogo.

Todas continuam **armaduras vivas ocas**, sem rosto humano/pele exposta, com os mesmos olhos emissivos e lógica de despertar. O guerreiro mantinha o seu arquivo original byte por byte (mudou na segunda rodada). Não alteramos arma, dano, IA, hitboxes, clipes de animação, câmera, física ou iluminação da fase.

## Integração de visual
- features/mobs/living_armor_model.gd: escolhe somente a ArrayMesh e a sombra de cada especialista nos nós que estavam ali; _weather preserva o mapa normal autoral dos especialistas e conserva o normal original do guerreiro. Viseira continua unshaded preta; materiais de olho por instância. 
- features/mobs/import_living_armor.gd: hook exclusivo dos três importadores GLB no editor. Com modo 2, imagens embutidas repetidas em diferentes materiais do glTF são geradas como recursos separados. O hook reusa somente mapas cujo formato, dimensões, mipmaps e SHA dos dados nativos são iguais, separados por semântica (cor, normal, dados lineares). Não há trabalho novo em runtime.
- Os três GLBs próprios e seus .glb.import em art/creatures/living_armor, e os três geradores Python em tools_src.
- A montagem da fortaleza continua a preparar as malhas/sombras uma vez e conservar as caches do mundo; guardas da mesma classe usam os recursos partilhados como antes.
- Nenhum arquivo de asset, script ou cena do guerreiro original foi editado.

## Testes e custos
Godot 4.7.2 oficial ed1daf0bf + GUT 9.7.1: **46/46 em sete arquivos, 1.267 assertivas** nos três hashes finais. A fortaleza montou todos os 60 guardas pelo sistema real de nascimento (32 guerreiros, 12 assassinas, 9 arqueiras, 7 magas) e acordou/recongelou 10 combinações de classe e descanso originais. Verificou olhos 0→6→0 independentes, mesmas referências de cabeça/pele/animação, clarão, sombra e recursos compartilhados. O ator de cada classe conservou 24 registros PBR em conjunto e os hashes dos mapas nativos, inclusive normal autoral. Vão do capuz continua preto e não emissivo. Sem novos erros script/cena, e os quatro GDScripts deste trabalho passaram lint.

Python: **10/10** verificações estruturais e **9/9** testes de autoria (inclui regenerar os três GLBs byte por byte sem escrever no guerreiro, rig/pose/skin/faces/normais/UVs/maps, e o teste específico da assassina). Os geradores dependem de Python, NumPy e Pillow, apenas para criar os arquivos autorais.

| Corpo | SHA-256 do GLB (início) | Vértices importados | Triângulos perto | LOD aprox. 128/64/32px | GLB bytes | Geometria visível + LOD bytes | Sombra + LOD bytes | Dados nativos das texturas com mipmaps |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Guerreiro (controle) | 7f6e4b8c | 10.124 | 9.749 | 9.749 / 9.749 / 8.175 | 694.936 | 591.150 | 707.922 | 0 (0 novos mapas) |
| Assassina | 35a911a7 | 23.046 | 27.732 | 17.958 / 13.838 / 13.442 | 1.764.752 | 1.419.012 | 2.055.936 | 699.264 (8 novos mapas) |
| Arqueira | 07d91a93 | 18.421 | 25.022 | 19.386 / 12.524 / 12.524 | 1.608.088 | 1.154.418 | 1.563.030 | 786.672 (9 novos mapas) |
| Maga | b1d2f06e | 21.794 | 25.028 | 25.028 / 14.874 / 12.288 | 4.016.800 | 1.311.210 | 1.815.246 | 4.194.384 (3 novos mapas) |

Os três novos modelos, residentes juntos, têm **9.318.852 bytes (8,89 MiB) de streams de malhas/sombra**, **5.680.320 bytes (5,42 MiB) de dados de imagem comprimidos com mips** e **7.769.280 bytes (7,41 MiB) de arrays/índices no cache de leitura CPU** (fonte real MeshSurfaces/MeshLods). A memória do guerreiro é preservada; os dados de imagem acima não contam o normal compartilhado do cenário que já existe. Arquivos, streams e CPU caches **não são a VRAM total**.

A aproximação de LOD usa o orçamento de aresta da importação Godot de 1,7 m divididos pela altura projetada em pixels, para comparação; o renderer real também depende de câmera, AABB, oclusão, distância e animação. Não alteramos o bias. QA renderizou LOD nativo com materiais PBR e pose original em CPU nos tamanhos 128/64/32 px; tentar selecionar níveis duas vezes mais agressivos piorava detalhes da roupa. Os índices padrão foram mantidos. LODs da sombra correspondem aos da malha colorida, sem superfícies de sombra extras.

O teto **hipotético** de todos os 60 postos do Keep simultaneamente no LOD0 fica em 1.045.146 triângulos da passagem de cor, contra 584.940 se todos fossem o corpo antigo (+78,7%). Se todos projetassem 64 px, seriam 694.858 (+18,8%). Não são contadores de draw medidos no mapa; a fortaleza distribui os 60 em 42 postos de até três guardas, o CreatureRings limita vivos por distância/horário e as sombras/cascatas têm custo próprio. Mantivemos seis superfícies por corpo e uma para sombra, com maior tesselação perto para a qualidade visual desejada; não prometemos que o FPS permaneceu igual.

**Revisão de poses e limites visuais.** A adaga: 2.233 amostras do artista nos 22 clipes, 746→65 contatos fora da pega já existentes, nenhum osso/quadro novo; auditoria independente de 722 amostras, 155→29. A posição de capa na queda foi corrigida por ajuste offline dos pesos/forma, não da animação nem do chão. No posto real Fallen (piso 3,26 m; Rest 2,38/2,40 s; casca escala 1,081999 e origem 0,07410 m acima do piso), a penetração final melhora cerca de 7 mm frente ao corpo original; resta cerca de 4,6 mm da sola em um trecho transitório da queda. A besta tem um encontro adicional com calf_l na corrida em 0,6167 s, na trajetória original próxima do joelho; nenhum novo contato principal de tiro. A bolsa de virotes não entra no piso no estado Fallen. Na maga, robe/grevas passaram 804 amostras principais sem cruzamento de pano com greva/bota (testes densos adicionais do artista em 1.596 + 3.648 amostras, incluindo Death/Hit e transições, mantêm esse resultado); os 804 quadros têm contato do cajado fora da mão já no original, com 66 quadros ganhando encontros em abas/tecido/partes suaves do corpo no modelo novo e a esfera do orbe chegando cerca de 1,2 cm mais ao punho. As cenas críticas foram revisadas visualmente, sem quebra visível grosseira de decoração/placa; o contato da besta/do cajado de origem em poses extremas não foi corrigido aqui. Não se afirma ausência de clipping em todos os blends possíveis.

**Avisos preexistentes:** a opção experimental de thread de renderização do projeto e alguns filhos do script antigo test_armor_tactics durante o encerramento. Em controle da integração visual anterior, a intermitência antiga da cura foi reproduzida com as mesmas 24 sementes no código-base e naquela proposta: ambas passaram 23/24 e falharam somente na semente 11 (40% em lugar de 65% de vida). Não modificamos a cura. Na rodada atual listada acima, todos os 46 passaram.

Comandos a partir da raiz já importada: python3 tools_src/check_living_armor_design.py --strict-art art/creatures/living_armor/living_armor_{assassin,archer,mage}.glb ; python3 -m unittest discover -s tools_src -p test_living_armor_design_check.py ; python3 -m unittest discover -s tools_src/tests ; Godot 4.7.2 --headless -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_armor_tactics.gd,res://tests/unit/test_living_armor.gd,res://tests/unit/test_living_armor_designs.gd,res://tests/unit/test_armor_design_spawn.gd,res://tests/unit/test_single_shadow.gd,res://tests/unit/test_keep_plan.gd,res://tests/unit/test_keep_finish.gd -gexit.

**Fonte verificável:** tests/unit/test_living_armor_designs.gd cobre seleção, mapas, partilha e olhos; tests/unit/test_armor_design_spawn.gd percorre postos reais/despertar; tools_src/check_living_armor_design.py e tools_src/test_living_armor_design_check.py verificam o formato; tools_src/tests/test_role_generators.py e test_living_armor_assassin.py verificam os geradores e a arte.

## Materiais e parâmetros (fonte exata)
Os fatores abaixo multiplicam as texturas e as cores de vértice das peças; não devem ser lidos como a cor absoluta da captura.
### living_armor_assassin

Arquivo SHA-256: 35a911a774ebc4ee24f4fb06310491d3acd022c63c8d33ab0aaea399e4378c19.

| Material | Cor linear base RGBA | Metalness / roughness | Normal scale | Mapas (cor/normal/ORM/AO) |
| --- | --- | --- | --- | --- |
| M_ArmorPlate | 0.103/0.108/0.112/1.0 | 0.83/1.0 | 0.58 | — / 256×256 / 256×256 / — |
| M_ArmorRim | 0.135/0.118/0.099/1.0 | 0.77/1.0 | 0.58 | — / 256×256 / 256×256 / — |
| M_ArmorLeather | 0.087/0.0845/0.08/1.0 | 0.0/1.0 | 0.8 | 256×256 / 256×256 / 256×256 / — |
| M_ArmorVoid | 0.002/0.002/0.003/1.0 | 0.0/1.0 | — | — / — / — / — |
| M_ArmorEyes | 0.08/0.32/1.0/1.0 | 0.0/0.5 | — | — / — / — / — |
| M_ArmorCloth | 0.0086/0.0091/0.0098/1.0 | 0.0/1.0 | 0.65 | 256×256 / 256×256 / 256×256 / — |

### living_armor_archer

Arquivo SHA-256: 07d91a932c4503d874233c50dcaecee63026bae03203c810b105c17ded6617bf.

| Material | Cor linear base RGBA | Metalness / roughness | Normal scale | Mapas (cor/normal/ORM/AO) |
| --- | --- | --- | --- | --- |
| M_ArmorPlate | 0.148/0.158/0.153/1.0 | 0.77/0.58 | 0.4 | 256×256 / 256×256 / 256×256 / — |
| M_ArmorRim | 0.205/0.211/0.203/1.0 | 0.73/0.54 | — | — / — / — / — |
| M_ArmorLeather | 0.018/0.02/0.018/1.0 | 0.02/0.75 | 0.75 | 256×256 / 256×256 / 256×256 / — |
| M_ArmorVoid | 0.002/0.002/0.003/1 | 0/1 | — | — / — / — / — |
| M_ArmorEyes | 0.08/0.32/1/1 | 0/0.5 | — | — / — / — / — |
| M_ArmorCloth | 0.039/0.043/0.04/1.0 | 0.0/0.91 | 0.75 | 256×256 / 256×256 / 256×256 / — |

### living_armor_mage

Arquivo SHA-256: b1d2f06e1ff3caa892cc1150923331cbb6e9e6f14447ae8f54186021691621d3.

| Material | Cor linear base RGBA | Metalness / roughness | Normal scale | Mapas (cor/normal/ORM/AO) |
| --- | --- | --- | --- | --- |
| M_ArmorPlate | 1.0/1.0/1.0/1.0 | 1.0/1.0 | 0.38 | 1024×1024 / 1024×1024 / 1024×1024 / — |
| M_ArmorRim | 1.0/1.0/1.0/1.0 | 1.0/1.0 | 0.38 | 1024×1024 / 1024×1024 / 1024×1024 / — |
| M_ArmorLeather | 1.0/1.0/1.0/1.0 | 0.0/1.0 | 0.28 | 1024×1024 / 1024×1024 / 1024×1024 / — |
| M_ArmorVoid | 0.002/0.002/0.003/1 | 0/1 | — | — / — / — / — |
| M_ArmorEyes | 0.08/0.32/1/1 | 0/0.5 | — | — / — / — / — |
| M_ArmorCloth | 1.0/1.0/1.0/1.0 | 0.0/1.0 | 0.6 | 1024×1024 / 1024×1024 / 1024×1024 / — |



## Limites
Os testes são no Godot 4.7.2 oficial, headless, em cópia parcial com código, recursos reais da fortaleza, guardas/armas e clipes; só duas referências irrelevantes de BGM foram substituídas localmente por silêncio. Não rodamos a suíte inteira nem o jogo inteiro no Windows. A identidade e as proporções foram conferidas por comparações da própria malha em CPU com as imagens do autor, e o caimento por poses nativas e amostras específicas de animação; o estilo é inspirado nos exemplos, não reprodução fotorealista idêntica. não existe prova de gameplay Forward+ ou de FPS/VRAM na RTX 3060 notebook de 6 GB neste ambiente.
