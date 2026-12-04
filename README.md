# Ascendancy

> Third-person fantasy action RPG made in Godot 4: a colonial town, a generated world around it, and magic that really changes the terrain. Docs and code comments are in Portuguese.

Action RPG em terceira pessoa, de fantasia estilizada, feito em Godot 4.7. Uma vila colonial no centro, um mundo gerado em volta e magias que mudam o terreno de verdade: árvore cai, morro é cortado, cratera fica no chão.

O jogo está em desenvolvimento. O que existe hoje é o primeiro andar, para um jogador.

![Vista do alto da montanha](docs/readme/montanha.jpg)

| | |
|---|---|
| ![A vila vista do portão](docs/readme/vila.jpg) | ![Floresta com flores](docs/readme/floresta.jpg) |

## O que já tem

- **Vila:** catedral com cripta, lojas, guilda, casarão, fazenda e moradores andando pelas ruas.
- **Mundo gerado:** florestas, montanhas, rios, lagos e ruínas em volta da vila. A mesma semente gera sempre o mesmo mundo.
- **Três magias:** bola de fogo, corte que parte árvores e morros, e a explosão, com 12 círculos e 22 segundos de carga cheia.
- **Destruição:** árvores, pedras e ruínas quebram em peças com física, o fogo se espalha pela grama e o chão se recupera com o tempo. "Restaurar mundo", no menu, devolve tudo na hora.
- **Luta sem arma:** socos e chutes em combo, também em movimento.
- **Criaturas do folclore brasileiro:** Boitatá, Mula sem cabeça (dá para montar e voar) e Saci.
- **Céu e clima:** dia e noite, estrelas cadentes, eclipses e a tempestade que a explosão chama, com chuva, granizo e raios.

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
| Mouse | girar a câmera |
| Botão esquerdo ou F | socar |
| Botão direito ou G | chutar |
| Segurar E | roda de magias: o mouse escolhe, segurar o clique carrega, soltar dispara |
| E perto da Mula | montar e apear |
| M | chamar a Mula |
| Esc | menu e opções |

## Para quem vai mexer no código

| Pasta | O que tem |
|---|---|
| `features/` | o jogo, por assunto: `player`, `combat`, `destruction`, `wilds` (mundo na tela), `hub` (vila), `mobs`, `sky`, `life`, `audio`, `ui` |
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
