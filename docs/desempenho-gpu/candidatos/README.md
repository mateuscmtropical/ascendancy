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
