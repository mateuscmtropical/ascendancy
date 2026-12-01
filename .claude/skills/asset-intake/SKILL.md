---
name: asset-intake
description: Regras para trazer qualquer modelo, textura, animação, shader ou addon de terceiros para o projeto (licença, pasta, crédito, pipeline Blender→Godot). Use antes de baixar ou importar asset.
---

# Entrada de assets

## Licença (repo é público)
- Aceito: CC0, CC-BY (crédito em CREDITS.md), MIT/BSD/Unlicense (código/shader), VRM com "Redistribution: Allow" e modificação permitida.
- Proibido no repo: Mixamo (proíbe redistribuir arquivos brutos), CC BY-NC, licenças de marketplace (CGTrader, Booth padrão), GPL dentro do código MIT, qualquer coisa de jogo/anime existente.
- Ler a página de licença real antes de baixar. Registrar em CREDITS.md: nome, autor, URL, licença, data.
- Downloads vão para pasta nova vazia no scratchpad; nunca executar scripts deles.

## Fontes aprovadas (ver docs/research/assets.md)
- Animações: Quaternius Universal Animation Library 1/2 (CC0), KayKit Character Animations (CC0).
- Ambiente: Quaternius Medieval Village MEGAKIT, Stylized Nature MegaKit (CC0), Kenney Fantasy Town Kit (CC0), Poly Haven texturas/HDRI (CC0), ambientCG (CC0).
- Shaders: eldskald/godot4-cel-shader (MIT), godot-vrm MToon (MIT).
- Peças de destaque (catedral, fonte, postes, bancos) são modeladas no Blender por nós, porque os kits livres são low-poly demais.

## Pipeline
1. Fonte editável: `art/src/*.blend` (gerados por `tools_src/*.py` quando procedural).
2. Blender em background: `"C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" --background --python tools_src/x.py`.
3. Exportar glTF binário (.glb) para `art/models/`, escala 1 unidade = 1 m, Y para cima, origem no chão.
4. Personagens: VRM 1.0 → godot-vrm → MToon. Esqueleto mapeado para `SkeletonProfileHumanoid` (BoneMap) para retarget das animações CC0.
5. Normais suavizadas para o contorno (inverted hull) em peças com aresta dura.
6. Texturas: 2048 por personagem, 1024 por conjunto de prédios; albedo pintado, sem normal map no rosto.
7. Clima no asset: máscara em cor de vértice (R poça, G neve, B parede) para o shader do Godot; neve espessa só como malha à parte. Nunca exportar gota/floco/partícula como malha (skill `lighting-atmosphere`).

## Scripts do Blender (`tools_src/*.py` e skills `blender-*` em `Games/.claude/skills`)
- Rodar com `--background --factory-startup --python-exit-code 1` (sem addon/preferência do usuário; erro vira código de saída).
- Nunca gravar na pasta de origem (`tools/vendor`, downloads): saída sempre em `art/` ou scratchpad.
- Idempotente: rodar de novo troca só o que o próprio script criou (nomes com prefixo), nada duplica.
- Um trabalho por processo em lote grande (o Blender acumula memória); caminhos absolutos em background (`//` é relativo ao .blend aberto).
- Não guardar referência a objeto do Blender entre etapas que recarregam/desfazem: guardar o nome e buscar de novo.
- Resultado em JSON de uma linha por arquivo, não texto solto: fácil de conferir e comparar.
- Blender fixo em 5.2; as skills `blender-*` foram escritas para 5.3 (sem LoopTools embutido nem `primitive_quad_sphere_add` aqui).
- Render/assado no Cycles (flipbooks, texturas): imagem que é dado vai com view transform `Standard` (AgX muda os valores); grão se resolve com denoise (OIDN com passes de albedo + normal) antes de subir amostras; vagalume com clamp indireto 5–10; fumaça densa e clara pede `volume_bounces` 1–2; névoa/fumaça numa camada separada denoisa melhor; `use_persistent_data` acelera sequência de quadros.
- Conferir modelo sob a luz do jogo, não do Blender: o que vai para o Godot é malha, textura e animação; luz, céu, névoa e pós do Blender ficam para trás.
