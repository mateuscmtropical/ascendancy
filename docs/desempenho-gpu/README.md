# GPU/FPS a 1080p: ensaio empilhado sobre o #316

Base congelada: `835a78938043295f97c89277cfc229bf96333f12` de `astra-performance`.
Alvo: RTX 3060 de notebook de 6 GB, 1920×1080, 60 FPS (orçamento: 16,67 ms/quadro).
O Kaggle oferece uma T4; um resultado lá não mede diretamente a 3060.
A sonda não mexe no jogo, em suas opções, no áudio nem no renderizador de produção.

## 1. Parar antes da importação se o desenho não funcionar

O ensaio antigo chegou a registrar a T4, mas falhou em obter os modos de apresentação da
superfície Vulkan. O nome da placa sozinho não comprova que o jogo desenhou um quadro.
`tools_src/gpu_profile/kaggle_forward_probe.py` é uma entrada Python autônoma de *kernel*
privado do Kaggle, sem cópia do jogo, credenciais ou dependências Python externas.
O arquivo exige o binário Linux oficial exato do Godot 4.7.2 (hash conferido); nada de
instalar drivers da NVIDIA no contêiner. Se já houver um executável, `GODOT_BIN` é opcional.
A sonda usa um display X11/Wayland disponível ou inicia um Xorg próprio **apenas se** o driver
NVIDIA já estiver instalado. Se o próprio ambiente já trouxer Xvfb, a sonda usa uma janela dentro da tela (ao contrário da janela em -20.000/-20.000 do medidor antigo). Caso contrário testa um compositor Weston headless, via seu
renderizador GL, mas o **jogo** continua obrigatoriamente Forward+/Vulkan na NVIDIA.
Só no contêiner Kaggle, se necessário, tenta instalar Weston/loader Vulkan em espaço de usuário
com orçamento de tempo e valida o plano de pacotes antes: não aceita remover pacotes, atualizar
pacotes existentes ou instalar driver NVIDIA. Não presume que Xvfb implica apresentação Vulkan. Usa o manifesto existente da NVIDIA ou, se faltar e a biblioteca original existir, consulta nela a versão real de Vulkan para um manifesto temporário por processo. Não altera /etc, não instala driver. [Componentes Vulkan do driver NVIDIA](https://download.nvidia.com/XFree86/Linux-x86_64/575.64/README/installedcomponents.html).

A entrada prepara dois cubos com coordenadas fixas nas metades esquerda/direita da tela.
Inverte suas cores, espera 12 quadros desenhados por posição e lê os pixels de ambos os lados
em **duas** imagens de 1920×1080. Exige GPU T4/NVIDIA, método Forward+, driver Vulkan,
janela real no display virtual, duas imagens com amostras distintas e código de saída zero.
Não é benchmark de velocidade: a leitura de volta sincroniza os quadros. Incompatibilidade de
WSI, `VkResult`, primeiro erro do motor, imagem preta/estática, adapter incorreto ou timeout
tornam a execução inválida. A sonda cessa no primeiro erro, não após importar o projeto.
Limites: consulta GPU 5 s; dependências opcionais do compositor 25+8+55 s; display 5–8 s; transferência do motor 80 s;
desenho + leitura 25 s. Encerra só os processos que ela abriu. `preflight.json` guarda a
razão; `probe-godot.log` e os PNGs só existem quando a etapa os produziu. Falha não autoriza
repetição longa nem troca para Compatibility, redução da resolução ou supressão de erros.

Teste local de protocolo: `python -m unittest discover -s tools_src/gpu_profile -p 'test_*.py'`.
Os controles de erro, prazo, logs insuficientes e pixels estáticos são sintéticos por desenho.
Godot real com `--headless` foi recusado: o driver/método nominais não garantem dispositivo real.
Nenhum desses testes representa FPS/VRAM ou uma captura da T4.

## 2. Comparação no jogo, após passar a sonda

- Fixar Godot, opções do jogo, resolução, escala, semente, tick, população, hora/clima e trajetória.
  Mesma GPU e aquecimento em cada caso. Sem VSync, limite artificial ou gravação durante a medição.
  Descartar pares com população/ações ou trabalho visível diferentes. A/B/B/A; repetir para
  separar ganho de variação entre execuções.
- Reutilizar os roteiros do projeto para vila/cidade, campo/mata, travessia carregando o mapa,
  masmorra/sala do trono, bola de fogo e explosão com destruição. Registrar se alguma fase
  não puder ser reproduzida. Mundo/cidades/masmorras não são intercambiáveis.
- Medir separadamente FPS médio, tempo de quadro p50/p95/p99, frações ou contagens de quadros
  >33,3 e >50 ms, GPU ms, CPU de desenho ms, VRAM de pico e carregamento. Memória de objetos do
  Godot não equivale à VRAM total informada pelo driver. Descrever interferência se houver outra carga.
- Aferir a imagem em uma execução separada com os mesmos instantes e parâmetros. Comparar PNGs
  em resolução original, com controle A/A de repetibilidade. Nunca usar FPS de gravação como FPS do jogo.
- Para cada otimização que entrar: publicar nome, bloco de tempo, unidades, antes/depois e ganho
  percentual no corpo do PR. Para tempo: 100 × (antes − depois) / antes; para FPS: 100 ×
  (depois − antes) / antes. Não somar porcentagens independentes, não inferir FPS de VRAM.
  Não aceitar degradação comprovada de imagem/jogabilidade/FPS. Se a medição faltar,
  declarar **não medido**; hipótese ou instrumentação não é ganho.


## Entradas de medição no jogo

Copie a pasta de instrumentação idêntica para as duas árvores de teste (não é necessário alterar
a base no Git). Execute a cena normal, **não** `godot --script`: as cenas do jogo precisam
de seus autoloads. Os dois lados devem usar binário, argumentos e roteiros idênticos.
A sonda de renderização standalone e a importação devem ter passado antes.

```sh
godot --path JOGO --audio-driver Dummy --resolution 1920x1080 --disable-vsync \
  res://tools_src/gpu_profile/route_profile.tscn -- --family=world --only=cidade,campo,chuva
godot --path JOGO --audio-driver Dummy --resolution 1920x1080 --disable-vsync \
  res://tools_src/gpu_profile/route_profile.tscn -- --family=places --routes=praca_das_armas,sala_do_trono
godot --path JOGO --audio-driver Dummy --resolution 1920x1080 --disable-vsync \
  res://tools_src/gpu_profile/route_profile.tscn -- --family=magic
python tools_src/gpu_profile/compare_routes.py A1.log B1.log B2.log A2.log
```

`ASC_STAGE` guarda os tempos brutos dos quadros, desenho CPU/GPU, pico de memória do motor
amostrado a 4 Hz, posição/câmera inicial e final, número de ticks e desenhos. A impressão
ocorre após o intervalo observado. O CLI do comparador calcula p50/95/99 por posto observado,
FPS a partir do tempo total e engasgos por 1.000 quadros; aceita apenas A1/B1/B2/A2,
mesma semente, configurações de tela iguais, placa T4 e mínimo de 120 quadros válidos por etapa.
Zero no contador do driver = indisponível, **não** 0 ms. Sua saída é **bruta** até verificar
as trajetórias, as mesmas ações/populações (incluindo os efeitos após a magia), carga de fundo e
as imagens de controle. Um benchmark de janela virtual pode ter taxa de apresentação limitada
pelo compositor: não afirmar ganho de FPS além dela. Medir tempo de GPU e notar a limitação.

## Recibos e VRAM do dispositivo (antes da rodada do jogo)

`run_abba.py` recebe duas árvores importadas, a sonda válida e o mesmo binário oficial.
Lança A1/B1/B2/A2 separadamente, interrompe no primeiro erro, define timeout por processo,
e salva o **código de saída real** e a causa de interrupção em `receipt.json` de cada instância.
Não força modelo de thread de renderização, resolução de render 3D ou opção de qualidade.
Registra os cap de FPS/VSync para que um limite aplicado pelo ambiente não seja confundido com ganho.

Além do pico do Godot, coleta `nvidia-smi memory.used` e `memory.total` a cada 500 ms, por UUID,
com dois segundos de repouso antes de cada instância. Os arquivos `nvidia-smi.json` guardam as
amostras; o recibo separa ocupação total máxima, mediana em repouso e diferença. São números
do dispositivo inteiro, inclusive do compositor/contêiner, não memória atribuída exclusivamente
ao jogo. A capacidade nominal (`total`) jamais é o consumo (`used`). Na comparação também há
quadros acima de 16,67 ms por 1.000 (limiar aproximado de 60 FPS), além dos limiares de 33,3 e 50 ms.

```sh
python tools_src/gpu_profile/run_abba.py --engine /caminho/godot --base /caminho/A \\
  --candidate /caminho/B --preflight /caminho/preflight.json \\
  --family world --only cidade,campo,chuva --out pares-cidade-mundo --timeout 300
```

O diretório de saída precisa ser novo para não misturar medições de sessões diferentes. A sonda
também precisa ter sido gerada no mesmo display e dispositivo que continuam disponíveis; a
mera existência de um JSON de outro notebook não garante isso, e cada instância exige novamente
NVIDIA T4, Forward+, Vulkan e 1080p. Não executar em paralelo A e B.

## Capturas independentes de FPS

Use `--visual-dir=/caminho/absoluto` **junto de** `--fixed-fps 60` e argumento de usuário `--capture-fixed=60`, reproduzindo a
família/rota escolhida. Nesse modo não se emite `ASC_STAGE`: o passo fixo serve apenas
para chegar ao mesmo quadro da simulação, jamais para medir o FPS.
Cada etapa guarda o PNG real do viewport 1920×1080 e câmera/estado do quadro.
Corte, bola de fogo e explosão guardam adicionalmente os quadros 1, 15, 60 e 120
quando pertinentes, além do meio da etapa. Na rota original, a etapa chamada
"explosao_carga" começa imediatamente após soltar a magia; os primeiros quadros nessa
etapa registram o início do efeito. O pós-impacto também tem capturas. O Godot omite
flags internas de OS.get_cmdline_args(); por isso o coletor de imagem confirma o
delta efetivo de 1/60. A entrada de FPS é invocada separadamente e registra o delta
de simulação além do tempo de parede, recusando medições de passo fixo disfarçadas.
Faça A, B e uma repetição A/A antes de atribuir uma diferença:
```sh
godot --path JOGO --audio-driver Dummy --resolution 1920x1080 --fixed-fps 60 \\
  res://tools_src/gpu_profile/route_profile.tscn -- --family=world --only=cidade --visual-dir=/tmp/A --capture-fixed=60
python tools_src/gpu_profile/compare_images.py /tmp/A /tmp/B /tmp/AA /tmp/comparacao
```
O comparador usa os PNGs reais, informa pixels distintos, desvio absoluto e PSNR,
e produz pranchas verticais com antes/depois e diferença amplificada. Se A/A variar,
a atribuição fica pendente; se A/A for pixel-idêntico e A/B divergir, não aprovar sem
investigar. Imagens de prévia em CPU/Mesa não são imagens do jogo Forward+ na T4.

## Sessão privada empacotada

`build_kaggle_session.py` integra o preflight e `kaggle_game_session.py` num script único,
com configuração explícita de família, patches, limites de tempo e hash da entrada.
O módulo de jogo **só** roda após a prova de pixels/Forward+ na T4 e enquanto o mesmo display
permanece vivo. Em seguida valida o pacote por SHA-256, rejeita caminhos externos ou links no
arquivo e prepara duas árvores isoladas antes de aplicar os patches indicados. A saída conserva
comparações/recibos/logs; o pacote e as árvores efêmeras não fazem parte dos resultados.
No controle local sem NVIDIA, a entrada combinada terminou sem extrair pacote ou tentar o jogo.

A cópia de ensaio foi preparada em CPU, da árvore congelada do #316, para evitar importações
demoradas em uma sessão paga em tempo de GPU. 6.155 arquivos de runtime não-áudio conferidos
por hash, 7.883 com metadados de importação; 722 fixtures silenciosas de teste derivadas somente
de parâmetros das fixtures locais, jamais áudio musical original. A importação local com Godot
4.7.2 saiu com código 0, sem erros. O pacote local contém os recursos e cache importado, não
credenciais, .git, editor ou dados pessoais. O áudio de produção não é alterado; o teste
usa driver Dummy. O guardião check_fixture_layout.gd e o SHA-256 do layout original
impedem usar pacote sem os quatro buses ou com a fixture de carga divergente. O cache não deve ser confundido com a VRAM nem com um ganho do jogo.

Para isolamento do custo de cada hipótese, `measure_shader_kernels.py` traduz as mesmas
funções para GLSL em compute (ModernGL/EGL), exige marca/modelo NVIDIA T4 e usa consultas de
tempo GPU em A/B/B/A. Cada combinação também compara os buffers. Não é FPS de Godot
nem substituto para imagens reais; há cenários ativos, inativos e de transição para detectar
custos secundários. `--software-check` serviu apenas para validar entrada: 13 cenários,
nenhuma divergência e nenhum tempo NVIDIA produzido. Se o backend EGL não oferecer T4,
não gerar medida falsa e não instalar driver.

Na sessão de jogo, opcionalmente o executor usa o ensaio de compute **na mesma T4** antes
do piloto A/B, sem abrir outro notebook. Se necessário, instala somente ModernGL/glcontext
em pasta temporária, com prazo curto e versões iguais ao controle local; não instala driver.
Se o EGL não permitir NVIDIA real, registra indisponibilidade e segue com o teste Forward+
válido. Qualquer diferença numérica demonstrada por uma hipótese no hardware exclui seu patch
da cópia B (a reversão deve ser verificada). Ganhos do kernel computacional não se somam à
taxa de quadros do jogo.


O script único também incorpora somente a lista explícita de coletores de benchmark/visual,
com SHA-256 individual. Ao extrair o pacote privado, sobrepõe apenas esses arquivos versionados,
antes de copiar A/B; não altera uma cena ou asset e evita reempacotar o grande conjunto de
recursos quando o coletor recebe correção. O recibo `instrumentation-manifest.json`
identifica as versões realmente executadas.
