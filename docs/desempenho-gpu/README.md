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
A sonda usa um display X11 disponível ou inicia um Xorg próprio **apenas se** o driver da
NVIDIA já estiver instalado. Não presume que Xvfb implica apresentação Vulkan na Nvidia.

A entrada prepara dois cubos com coordenadas fixas nas metades esquerda/direita da tela.
Inverte suas cores, espera 12 quadros desenhados por posição e lê os pixels de ambos os lados
em **duas** imagens de 1920×1080. Exige GPU T4/NVIDIA, método Forward+, driver Vulkan,
janela real no display virtual, duas imagens com amostras distintas e código de saída zero.
Não é benchmark de velocidade: a leitura de volta sincroniza os quadros. Incompatibilidade de
WSI, `VkResult`, primeiro erro do motor, imagem preta/estática, adapter incorreto ou timeout
tornam a execução inválida. A sonda cessa no primeiro erro, não após importar o projeto.
Limites: consulta GPU 5 s; inicialização do display 5 s; transferência do motor 80 s;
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
