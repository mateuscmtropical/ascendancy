# Ascendancy

> Third-person fantasy action RPG made in Godot 4: a colonial town, a generated world around it, and magic that really changes the terrain. Docs and code comments are in Portuguese.

Action RPG em terceira pessoa, de fantasia estilizada, feito em Godot 4.7. Uma vila colonial no centro, um mundo gerado em volta e magias que mudam o terreno de verdade: árvore cai, morro é cortado, cratera fica no chão.

O jogo está em desenvolvimento. O que existe hoje é o primeiro andar, para um jogador. Parte do que aparece aqui (bichos do andar, espada, lojas, missões e inventário) ainda está no ramo `combate/animacoes` e entra na main em breve.

![A vila vista do alto, com a catedral, a praça e as serras ao fundo](docs/readme/vila_alto.jpg)

## O que já tem

- **Vila:** catedral com cripta, lojas, guilda, casarão, fazenda, taverna com bardo tocando alaúde e moradores andando pelas ruas. Dentro dos muros é zona de paz: a espada fica na bainha e os bichos desistem da caça.
- **Mundo gerado:** florestas, serras, rios, lagos e ruínas em volta da vila. A mesma semente gera sempre o mesmo mundo.
- **Bichos do primeiro andar:** javalis perto da vila, slimes nos campos de flores, lobos e goblins mais longe, e bandidos em acampamentos de três. À noite aparecem mais bichos.
- **Criaturas do folclore brasileiro:** Boitatá, Mula sem cabeça (dá para montar e voar) e Saci.
- **Combate:** espada e broquel, socos e chutes, rolamento, trava de mira no alvo e barras de vida, mana e estamina. O bicho que morre some num efeito e deixa o seu saque.
- **Três magias:** bola de fogo que persegue o alvo travado, corte que parte árvores e morros, e a explosão, com 12 círculos e 22 segundos de carga cheia.
- **Economia e missões:** inventário, moedas, lojas com vendedor que fala, roupas e armas com raridade, subida de nível e quatro missões de caça dadas por moradores com voz.
- **Destruição:** árvores, pedras e ruínas quebram em peças com física, o fogo se espalha pela grama e o chão se recupera com o tempo. "Restaurar mundo", no menu, devolve tudo na hora.
- **Céu e clima:** dia e noite, estrelas cadentes, eclipses e a tempestade que a explosão chama, com chuva, granizo e raios.

## Imagens

Prints tirados no jogo em dezembro de 2026.

### A vila

| | |
|---|---|
| ![Avenida arborizada com lojas](docs/readme/vila_avenida.jpg) | ![Fachada da catedral](docs/readme/vila_catedral.jpg) |

### O mundo

| | |
|---|---|
| ![O mundo visto do alto, com rio e lago](docs/readme/mundo_aereo.jpg) | ![Campos e serras](docs/readme/mundo_horizonte.jpg) |
| ![Vista do alto da montanha](docs/readme/montanha.jpg) | ![Floresta com flores](docs/readme/floresta.jpg) |
| ![Lago no meio da mata](docs/readme/lago.jpg) | ![Rio entre a mata e o campo](docs/readme/rio.jpg) |

### Os bichos do primeiro andar

| | |
|---|---|
| ![Javalis na estrada perto da vila](docs/readme/javalis.jpg) | ![Slimes cercando a heroína](docs/readme/slimes.jpg) |
| ![Lobos na entrada da vila](docs/readme/lobos.jpg) | ![Goblin de escudo; os outros somem depois de derrotados](docs/readme/goblin.jpg) |

![Bandidos atacando no portão da vila](docs/readme/bandidos.jpg)

### O folclore

| | | |
|---|---|---|
| ![Mula sem cabeça](docs/readme/mula.jpg) | ![Boitatá na beira do rio](docs/readme/boitata.jpg) | ![Saci](docs/readme/saci.jpg) |

### As magias

| | |
|---|---|
| ![Bola de fogo carregando, com o círculo no chão e a grama pegando fogo](docs/readme/magia_bola_1.jpg) | ![Corte partindo um morro](docs/readme/magia_corte_0.jpg) |

![Mira da explosão, vista de cima](docs/readme/mira_da_explosao.jpg)

## Como jogar

Precisa do Windows, de uma placa de vídeo com Vulkan e do [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) (a versão padrão, sem .NET).

1. Clone o repositório.
2. Ponha `Godot_v4.7.2-stable_win64.exe` na pasta `tools/` (ela fica fora do git) ou deixe um `godot` no `PATH`.
3. Na primeira vez, importe os arquivos (demora alguns minutos):
   ```
   tools\Godot_v4.7.2-stable_win64.exe --headless --path . --import
   ```
4. Abra `jogar.bat`.

Opções do `jogar.bat`:

| Opção | O que faz |
|---|---|
| `--character=male` ou `--character=female` | pula a escolha de personagem |
| `--cinematic` | passeio de câmera pela vila |
| `--ruins` | começa no campo de ruínas |
| `--wilds` | só o mundo gerado, sem a vila |
| `--seed=N` | escolhe a semente do mundo |

### Controles

| Tecla | Ação |
|---|---|
| W A S D | andar |
| Shift / Ctrl | correr / caminhar devagar |
| Espaço | pular |
| Alt | rolar |
| Mouse | girar a câmera |
| Botão esquerdo | golpe (espada ou soco) |
| Botão direito ou G | chutar |
| Botão do meio | travar a mira no bicho; o mouse troca de alvo |
| 1 | sacar e guardar a espada |
| Segurar Q | roda de magias: o mouse escolhe, segurar o clique carrega, soltar dispara |
| E | inventário |
| F | falar, comprar, montar e apear da Mula |
| M | chamar a Mula |
| L | subir de nível |
| Esc | menu e opções |

## Para quem vai mexer no código

| Pasta | O que tem |
|---|---|
| `features/` | o jogo, por assunto: `player`, `combat`, `destruction`, `wilds` (mundo na tela), `hub` (vila), `mobs`, `inventory`, `quests`, `water`, `sky`, `life`, `audio`, `ui` |
| `world/` | geração do mundo |
| `core/` | o que todos usam, como as opções |
| `art/` | modelos, texturas, shaders e sons |
| `tools_src/` | scripts que geram a arte e os sons, tiram prints e medem fps |
| `tests/unit/` | testes automáticos ([GUT](https://github.com/bitwes/Gut)) |
| `docs/` | pesquisas, planos e imagens |

Rodar os testes, sem abrir janela:

```
tools\Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```

O código é GDScript tipado, passa por `gdformat` e `gdlint` sem avisos, e toda regressão corrigida ganha um teste. As regras completas do projeto, a ordem para refazer a arte no Blender e os detalhes de cada sistema estão no [CLAUDE.md](CLAUDE.md).

## Licença e créditos

O código é [MIT](LICENSE). Modelos, animações, fontes e gravações de terceiros têm a licença de cada autor (CC0, CC BY, CC BY-SA, OFL), listada em [CREDITS.md](CREDITS.md): confira lá antes de reaproveitar a arte ou os sons.
