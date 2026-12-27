# Ascendancy: prova visual A/B em GPU

Requer Godot **4.7.2** com Forward+ e janela ativa, Python 3.9+ e Git. O script não envia nada à rede, não usa Colab e não altera branches. A importação do Godot **gera arquivos locais** em cada cópia; não aponte para um checkout de trabalho. Use dois worktrees limpos dos SHAs que serão comparados (ou clones descartáveis). Feche o editor e qualquer jogo antes de medir. No Windows, use o executável console da Godot para garantir os logs de stdout.

1. Separe os dois SHAs reais, não referências históricas do Drive. Exemplo: `git worktree add --detach ../astra-base <SHA-BASE>` e `git worktree add --detach ../astra-final <SHA-CANDIDATO>`.
2. Em um terminal, rode a cópia do script da revisão nova:
   ```
   python tools_src/astra_graphics/capture_ab.py --godot "/caminho/Godot" --base ../astra-base --candidate ../astra-final --out ../astra-evidencia
   ```
   `--out` precisa estar vazio e fora dos dois repositórios. `--shots-only` gera só imagens; use `--views city-gold vale-noon` para limitar a comparação a duas câmeras reais; `--allow-software` só permite captura técnica com essa opção e **não** vale para desempenho. Não habilite V-Sync nem limite de FPS no painel do driver. Não troque presets nem mova a janela. Para repetir, parta de cópias isoladas limpas; não restaure ou apague arquivos de outro trabalho.
3. Confira `manifest.json`, os PNGs e logs em A/B. O arquivo contém os SHAs, adaptador, configurações observadas, métricas do motor e os SHA-256 dos PNGs. O renderer headless/dummy é erro; um processo que só carregou a cena não gera prova. Erros de script/cena interrompem o ensaio. Diagnósticos conhecidos de recursos/RIDs somente no encerramento, **após** a amostra final, são preservados em `cleanup_errors`, e avisos em `engine_warnings`: compare os dois lados e não os descreva como “zero erros”. Se o sistema não fornecer contadores de VRAM, a flutuação em 0 nunca deve ser relatada como uso zero.

**Imagens:** mesmas cenas 3D do projeto, semente do mundo 20261128, viewport 1920×1080 e relógio congelado. A cidade em 0,465 (hora dourada) e 0,75 (meia-noite), vista aérea do vale e margem do lago em 0,25, e uma vista de jogo com lobos em 0,25. Na última, a câmera/HUD do jogador e a pose indicada 2 s após o ensaio começar são preservadas. Simulação dos stills a 30 fps fixos; esse número não é FPS medido. Folhagem/efeitos animados ou streaming podem variar discretamente; confira a pose e o enquadramento antes de atribuir uma diferença à pintura. Confira céu/água à distância, leitura de mãos/faces e midtones; compare com as imagens fornecidas, não pixel a pixel com outro jogo. Dedique também uma checagem em movimento a popping, cintilação e bordas (capturas fixas não provam que eles sumiram).

**Desempenho:** o teste de verdade roda **sem** `--fixed-fps`, em três passagens intercaladas alternando AB/BA (configure `--repetitions`). Registra 3 vistas de cidade, trajeto com gameplay e lago parado: fps, mediana de GPU, CPU, draw calls e primitivas quando cada cena fornece. O `play_bench` registra também 1% low e pior quadro; isso não é o P99 de uma única média. Compare a mediana entre passagens por cenário, com o mesmo hardware/driver/perfil térmico. Para 60 fps, o orçamento total é 16,67 ms/quadro; reporte quedas e o 1% low mesmo se a média superar 60. Cite picos de recursos do renderer (amostra a cada 0,5 s; é uma **estimativa**, não toda a VRAM residente da placa). Confirme a memória dedicada utilizada no sistema em paralelo, no notebook de 6 GB, e compare com a base. Não extrapole de software/T4 para o notebook nem declare aprovação automática pelo comando.

**Testes do roteiro, sem montar um mundo ou instalar dependências:**
```
python tools_src/astra_graphics/test_capture_ab.py /caminho/Godot
```
