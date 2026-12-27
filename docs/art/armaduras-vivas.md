# Armaduras vivas: três corpos, o mesmo guerreiro

A especialidade se lê no **corpo**, não apenas na arma: assimetria nas placas da assassina, brigandina têxtil na arqueira e manto em sino na maga. A geometria é original, inspirada em fotografias e fichas de museu. Nenhuma textura, malha ou fotografia dos museus foi incorporada.

| Classe | O que dá identidade à silhueta | Referências |
| --- | --- | --- |
| Assassina | Visor rasgado, nuca prolongada, lado da adaga curto, três lâminas no quadril oposto e sabatons articulados. | [Sallet de Nuremberg](https://www.metmuseum.org/art/collection/search/25388), [dō-maru](https://www.metmuseum.org/art/collection/search/22498), [grevas e sabatons](https://www.metmuseum.org/art/collection/search/23285). |
| Arqueira | Elmo baixo, com aba curta do lado da coronha; quatro carreiras na brigandina verde sobre tecido; estojo de virotes achatado, não uma aljava cilíndrica. | [Brigandine Armor](https://www.metmuseum.org/art/collection/search/23080), [sallet](https://www.metmuseum.org/art/collection/search/25388), [Quiver with Eleven Crossbow Bolts](https://www.metmuseum.org/art/collection/search/34069). |
| Maga | Elmo em sino vazado, manto semicircular com faixas costuradas e órbitas assimétricas em verde-petróleo, ferro e latão. | [Cope with an Orphrey](https://www.metmuseum.org/art/collection/search/461113), [Censer](https://www.clevelandart.org/art/1951.429), [astrolábio de ‘Umar](https://www.metmuseum.org/art/collection/search/444408). |

## Onde fica

- Originais e importações: `art/creatures/living_armor/living_armor_{assassin,archer,mage}.glb[.import]`. O corpo do guerreiro continua em `living_armor_body.glb`, SHA-256 `7f6e4b8c785ae897f33e007d78de6b6af521a964f8c88b8bdde5af8e6fda37e5`.
- Os três geradores originais estão em `tools_src/build_living_armor_{assassin,archer,mage}.py` (Python + NumPy). São ferramentas de autoria, não dependências do executável.
- Em `features/mobs/living_armor_model.gd`, cada especialista troca apenas o recurso da malha visível e o da sua sombra. Os nós que o jogo já guarda para a cabeça, clarão, marca e animação são os mesmos. Se a classe é guerreiro, vazia ou desconhecida, nada é trocado.
- `features/floor/keep_dungeon.gd` prepara as três malhas compartilhadas quando a fortaleza é montada, para não pagar a importação/preparo de sombra no primeiro guarda daquele tipo. Não há trabalho novo por quadro. Armas, golpes, comportamento, material de luz do olho e iluminação da fase usam o caminho existente. Não há parâmetros de combate novos.

## Como conferir em sua cópia

1. Importe a branch no Godot 4.7.2. Abra a fortaleza das armaduras; veja os três especialistas e compare com o guerreiro original. Mire também nas junções em descanso, caminhada, tiro e conjuração.
2. Execute `python3 tools_src/check_living_armor_design.py art/creatures/living_armor/living_armor_{assassin,archer,mage}.glb` em Bash: compara as 65 juntas, matrizes de ligação, espaço da malha e pesos com o guerreiro e informa o custo geométrico de cada arquivo.
3. Para repetir o teste de jogo a partir da raiz já importada:

```sh
godot --headless -s res://addons/gut/gut_cmdln.gd \
  -gtest=res://tests/unit/test_living_armor.gd,res://tests/unit/test_armor_tactics.gd,res://tests/unit/test_living_armor_designs.gd,res://tests/unit/test_armor_design_spawn.gd -gexit
```

Os testes de design conferem seleção da casca, identidade dos nós e do esqueleto, sombra compartilhada, slots e armas; os de spawn montam a fortaleza e passam pelas quatro funções no gerador real. Renderizações técnicas em CPU não são imagens do jogo nem medição de tempo de quadro ou VRAM. FPS em 1080p e uso de memória na RTX 3060 de notebook de 6 GB requerem medição no equipamento.

## Verificação desta rodada

O guerreiro original continua com 9.749 triângulos, 10.124 vértices no importador e 694.936 bytes no GLB. Todos os corpos mantêm 65 ossos, seis superfícies de material, uma superfície de sombra juntada e a geração de LODs nativa. Na arqueira são três texturas procedurais neutras de 64 × 64, incorporadas ao GLB (importador em modo 2, sem PNGs externos): 16.464 bytes de dados BPTC considerando os mipmaps, **não** uma medição de VRAM. Assassina e maga não adicionam mapas.

- **Controle de comportamento.** As duas suítes existentes na cópia de base passaram 26/26, 108 assertivas. O teste de cura já era intermitente: repetindo o mesmo cenário com as mesmas 24 sementes, base e proposta falharam unicamente na 11 (vida em 40%, esperava 65%); as outras 23 passam nas duas. Não alteramos a cura. Há um aviso antigo do GUT sobre nós ainda filhos ao terminar o script de táticas e um aviso do motor sobre a opção experimental da thread de renderização; os testes novos não introduziram erros de script/cena.
- **Custo de carregamento.** Em um teste isolado, preparar as cascas antes de aparecer o primeiro especialista deslocou a montagem de geometria/sombra para a entrada da fortaleza. É uma troca de custo, não uma otimização gratuita: os três novos modelos e suas sombras passam a ficar residentes juntos. Tempo de CPU do primeiro spawn não é FPS.
- **Movimento.** Ossos, armas e clipes vêm do jogo. A adaga não ganhou contatos novos por quadro/osso fora da mão na varredura dos 22 clipes. A coronha pode encontrar o joelho durante a corrida e o cajado pode tocar o corpo em posições já existentes; os modelos não corrigem a animação nem garantem ausência de interseção em toda interpolação possível. A comparação de silhueta foi feita em múltiplos ângulos, sem armas, além de checagem de modo de jogo com as armas e as poses originais.
- **Limites.** O Godot 4.7.2 rodou headless em uma cópia parcial com fontes e recursos reais de armadura/masmorra: o teste usa a fortaleza, o gerador e os atores reais. Só duas referências de música sem relação com as armaduras foram substituídas por silêncio nessa cópia de teste. Não foi executada a suíte inteira do jogo nem comprovada a imagem no Forward+ da máquina do jogador.

| Corpo | SHA-256 do GLB (início) | Triângulos | GLB (bytes) | Geometria visível + LOD (bytes) | Sombra + LOD (bytes) |
| --- | --- | ---: | ---: | ---: | ---: |
| Guerreiro (controle) | `7f6e4b8c` | 9.749 | 694.936 | 591.150 | 707.922 |
| Assassina | `bb78b2c1` | 9.737 | 579.080 | 526.326 | 747.762 |
| Arqueira | `06c8297e` | 9.682 | 567.964 | 499.620 | 659.940 |
| Maga | `fd1d148d` | 9.582 | 653.664 | 590.358 | 770.694 |

Os três corpos extras juntos acrescentam 3.794.700 bytes (3,62 MiB) de geometria e sombra com LODs, além de 3.232.608 bytes (3,08 MiB) de caches de leitura de malha no CPU. Esses valores não incluem texturas, driver ou overhead dos objetos. A sombra da maga é maior que a do guerreiro. Em escala física comum, comparando a silhueta do LOD escolhido a 64 pixels com a do próprio modelo em LOD0, o desvio nos quatro ângulos ficou abaixo de 0,76%.

Nos 24 ângulos em escala comum, retirar o estojo da arqueira alterou a própria silhueta em só 2,79% (mediana); sem ele, ela ainda difere 23,53% do guerreiro. Não é uma aljava nova sobre o mesmo corpo. Na maga a greva/bota deixou de atravessar a sobrecapa nas 804 amostras, e a abertura da mão do cajado eliminou o choque entre a haste e aquela aba nas 81 amostras de caminhada. Continua possível o atravessamento de arma e corpo já observado na base, sobretudo antebraço e tronco em certas poses; amostragem a 60 Hz não garante todos os blends possíveis.

**Resultado nos três hashes acima.** Godot 4.7.2 oficial (`ed1daf0bf`) e GUT 9.7.1: 43/43 em sete arquivos, 571 assertivas. O teste percorreu os **60 guardas reais** do mapa por `CreatureRings._hatch_one`: 32 guerreiros, 12 assassinas, 9 arqueiras e 7 magas. Cada função compartilha uma malha de cor e uma de sombra entre seus guardas, mas nenhum deles compartilha o material dos olhos. No ator isolado, outras 109 verificações passaram, incluindo classe vazia e desconhecida. Em Python, 8/8 controles do leitor GLB e 5/5 do bake da assassina passaram; foram regenerados e comparados byte a byte os três GLBs. GDScript lint passou nos quatro scripts de jogo/teste desta mudança.

Para repetir os três testes adicionais de sombra, planta e acabamento, junte `res://tests/unit/test_single_shadow.gd,res://tests/unit/test_keep_plan.gd,res://tests/unit/test_keep_finish.gd` à lista `-gtest=` acima. A foto de estúdio usa a malha e as poses do jogo, mas o enquadramento ajuda a ler a roupa e não representa a câmera do jogo.

Na fixture de ator headless, três processos novos por modo foram intercalados. Medianas da primeira criação, sem/com preparo (ms): assassina **5,29 / 1,17**, arqueira **5,60 / 1,19**, maga **9,47 / 1,79**. O preparo inicial custou **13,15 ms**; o primeiro guerreiro no processo frio, **9,97 / 20,16 ms**. Nas 28 criações seguintes por classe, medianas no modo preparado: 0,257 ms (assassina), 0,259 ms (arqueira), 0,557 ms (maga) e 0,263 ms (guerreiro). São custos de criação com CPU e caches específicos dessa máquina; não são tempos de quadro nem um teste de streaming no jogo completo.
