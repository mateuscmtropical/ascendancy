# Dois protótipos, fora do runtime

Nenhum dos patches está aplicado ao jogo, e **não há ganho de FPS ou GPU ms comprovado**.
A hipótese é que a GPU possa evitar operações cujo resultado não participa da imagem.
Os custos da ramificação e da divergência podem anular ou inverter o ganho; comparar elementos
isolados e combinados na T4, inclusive os caminhos que não passam pelos atalhos.

- `cloud_shadow.patch`: em `cloud_shade`, o peso de mistura já é exatamente zero quando
  `night_glow == 1.0` ou `storm_amount == 1.0`; devolver o fator branco nesse caso. À luz do
  dia e na transição, sem igualdade exata, todas as operações originais permanecem.
- `distant_haze.patch`: em `apply_distant_haze`, antes de `haze_start` e de 260 m as duas
  contribuições à mistura já são zero. Devolver a cor original nesse caso, sem tocar em
  `distant_haze`, que também é usado por quem precisa da cor do ar para outras contas.
  Se o material inverter os limites, não usar o atalho.

## O que foi verificado — e o que não foi

Com os três includes conferidos contra `835a7893`, executei as funções GLSL em llvmpipe,
não em NVIDIA nem no jogo: 3.145.728 entradas para **cada** função, 96 combinações de noite,
temporal, transição, tempo e parâmetros, mais distâncias nos limiares e nos floats vizinhos.
**Zero** variações de bits em cada domínio; erro absoluto máximo 0; os bytes de saída têm
SHA-256 idêntico nos dois lados (arquivo `controle-mesa.json`).
Isso não é uma captura da cena, não é medição de tempo e não cobre todo o domínio de floats.
As comparações de jogos completos, imagens e FPS/VRAM ainda não foram feitas.

Para reproduzir (duas cópias na mesma revisão de base; sem modificar o diretório de produção):

```sh
git -C "$CANDIDATO" apply "$RELATORIO/candidatos/cloud_shadow.patch" "$RELATORIO/candidatos/distant_haze.patch"
# Dependências do ensaio local: ModernGL 5.12 e NumPy 2.x.
EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 \
  python tools_src/gpu_profile/verify_shader_math.py "$BASE" "$CANDIDATO"
```

## Hipóteses H3 e H4: magia/terreno

Dois caminhos extras, também **não aplicados ao runtime**:

- `blast_wind.patch`: quando o alcance da onda da explosão é zero (o estado normal),
  `blast_push` já devolve vento zero. Verificar o alcance antes da distância até o centro.
  O cálculo inteiro durante uma onda ativa permanece igual.
- `grass_cuts.patch`: no trecho de corte reto (largura positiva), o termo senoidal da borda
  queimada vale zero e a distância arredondada da ponta é descartada pelo peso 0 da mistura.
  Fazer essas duas operações apenas quando o trecho é queimado, mantendo as fórmulas
  de mistura e o cálculo da beira. Máscaras, posições, larguras e índices continuam iguais.

Controle GLSL/Mesa: 4.128.768 entradas por domínio, 126 combinações (alcance e tempo,
até 32 cortes, máscaras com 0/1/32 bits e aleatórias, cortes retos e queimaduras combinados);
buffers idênticos bit a bit. Reproduzir:

```sh
git -C "$CANDIDATO" apply "$RELATORIO/candidatos/blast_wind.patch" "$RELATORIO/candidatos/grass_cuts.patch"
EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 \
  python tools_src/gpu_profile/verify_destruction_math.py "$BASE" "$CANDIDATO"
```

Importante: outro protótipo de H4, reordenando todo o bloco de misturas e bordas, produziu 732
amostras distintas e desvio máximo 0,000003219. Ele foi **rejeitado**, ainda que pequeno.
O patch aqui é a segunda versão, que mantém a aritmética original nas misturas.
`controle-destruicao-mesa.json` registra a paridade da segunda abordagem;
`controle-destruicao-rejeitado.json` preserva o controle negativo.
Nada disso substitui o A/B de tempo e imagem do jogo na T4.

## Resultado de suíte integral e investigação

Execução local, Godot oficial 4.7.2, driver Dummy, H1+H2 numa cópia (nenhum patch aplicado
ao PR). **3.501/3.503 testes** em 475 scripts, 207.893/207.895 asserções, código 1,
3.666,089 segundos, sem SCRIPT ERROR. Houve os avisos e diagnósticos do motor no
encerramento; não é uma suíte verde.

| Teste que falhou | esperado | observado |
|---|---:|---:|
| Javalis no pomar: focinho no chão (`test_apple_tree.gd:49`) | ângulo > 0,1 | 0,0 |
| Pés depois de mover o herói (`test_hero_motion.gd:308`) | erro < 0,6 | 0,83279740810394 |

Não houve alterações nos testes, fauna, personagem ou animações. Controle focal A/B/B/A
dos dois arquivos, A = base #316 e B = todos os quatro protótipos, deu 15/15 em cada
lançamento (60/60 no total), zero SCRIPT ERROR, portanto não reproduziu nenhuma falha.
Isso não prova a causa nem permite considerar o teste integral aprovado. Nova integral
com H1–H4 em andamento, sem importação em paralelo.
Veja os números e códigos de saída no [recibo](validacao-cpu.json).

O histograma de mensagens `ERROR:` do motor, normalizando IDs/contagens numéricas,
foi comparado com o log integral da base validada #316: 225 mensagens, 27 categorias
em **cada** lado; nenhum tipo/contagem novo ou removido. Dentre elas, 198 materiais
nulos do Dummy, diagnósticos de entradas inválidas testadas propositalmente e de
liberação do motor. As duas mensagens de ciclo de vida dos testes de capa também já
constavam na base; não foram alteradas (área reservada). Isso não apaga as mensagens
nem transforma o ensaio em uma verificação gráfica.

### Correção da composição do ensaio H1–H4 (não do jogo)

A primeira repetição H1–H4 foi interrompida, sem resultado integral: faltava na
cópia **default_bus_layout.tres**, um recurso da raiz. Isso fazia os testes de
áudio lerem Master onde esperavam Effects/Music. A ausência era do pacote
de ensaio, não dos quatro patches. Preservamos o log interrompido; não alteramos o jogo
nem testes. Incluímos o recurso de hash Git `6ac5ab4fbe36271f74e03ab22275a9c52371cd2c`
nas cópias. As baselines locais passaram a verificar 6.155 arquivos não-áudio,
com zero diferença, e o candidato diverge **somente** nos quatro includes de pesquisa.
As 722 fixtures locais de áudio são iguais entre base e candidato. Verificações
preliminares no Godot (4 buses originais e duração 23 s da carga da explosão) passaram
nas duas árvores e na cópia empacotada. Em seguida, os dois arquivos de testes
afetados passaram 22/22, 109 asserções, código 0 e zero SCRIPT ERROR.
O executor Kaggle agora exige o layout original e essa verificação **antes de**
iniciar a comparação do jogo. [Recibo de composição](composicao-corrigida.json).

### Integral corrigida H1–H4 concluída

Todos os quatro protótipos, juntos na cópia de teste com o layout original (fora do
runtime do PR): **3.503/3.503 testes** em 475 scripts, **207.892 asserções aprovadas**,
código 0, 3.603,204 s (60min03s), zero SCRIPT ERROR. Testes Python: 9/9 e 10/10,
ambos código 0. Os testes anteriormente instáveis também passaram.
A execução base já validada tinha 207.895 asserções; a contagem exercitada pode variar,
e não houve falha/afrouxamento. 52 avisos, 58 usos deprecatórios e diagnósticos Dummy
de encerramento permanecem. O histograma das mensagens ERROR continua igual ao da
base: 225 mensagens, 27 categorias, nenhuma categoria/contagem adicionada ou removida.
Conferir hashes e números no recibo. Isto é aprovação da suíte **CPU** local, não
aprovação de FPS/VRAM/pixels T4; os patches permanecem em ensaio.
