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

## Qual caminho para cada peça
| Caminho | Quando |
|---|---|
| Script no Blender (`tools_src`) | peça montada de partes com medida exata: caixa, placa, roda, grade, arma, móvel, casa |
| Kit pronto CC0 | o objeto já existe num pacote aprovado |
| Gerar (Tripo) | a superfície é o objeto: rosto, criatura, árvore, tecido, estátua |
- Personagem e criatura: gerar inteiro (ou usar base CC0); montar figura de primitivas gasta rodadas e sai pior.
- Armadura sobre corpo: corpo primeiro (base ou gerado), peças por cima presas aos ossos.
- Tudo que precisa mexer ou separar (roda, tampa, porta, alça) fica peça própria no script; malha gerada é um bloco só.
- Gerar parte, não "objeto sem a parte": pedir "carro sem rodas" volta com rodas.

## Revisão de modelo gerado ou baixado (antes de entrar)
Folha com 5 vistas ortográficas (frente, trás, lados, cima) com culling de face de trás **ligado**:
1. **É o objeto pedido?** Comparar com a imagem de origem; forma errada = refazer a imagem, não a malha.
2. **As costas existem?** Imagem→3D inventa o lado escondido; costas chapadas só servem para peça vista de um lado só.
3. **Em pé e inteiro?** Imagem cortada vira malha cortada (pé sem tornozelo, árvore sem copa): refazer.
4. **Tem chão fantasma?** Placa cinza na base é comum em gerado: apagar.
5. **Cabe no orçamento?** Referência por papel: personagem de destaque 40 mil triângulos/2048; objeto de uso 20 mil/1024; cenário repetido 8 mil/1024; marco visto de longe 20 mil/1024. Malha texturizada acima do orçamento: gerar de novo com menos triângulos; dizimar depois estraga as UVs.
6. **Escala real?** Cadeira de 3 m ou porta de 1,6 m deixa a cena com cara de brinquedo; comparar com pessoa de 1,8 m.
- **Frente:** Godot usa −Z como frente. Descobrir pela vista onde está o rosto/focinho/farol/abertura e gravar a correção no gerador ou no import, nunca girando no código do jogo. Modelo deitado (feito com Z para cima): corrigir a inclinação antes do giro.
- Par esquerdo/direito espelhado: inverter só o eixo lateral (inverter dois eixos é giro de 180° e dá duas peças do mesmo lado).
- Nos geradores, prender peça em peça por relação (encostar a face desta na face daquela, filha do osso/peça) em vez de coordenada solta, que fica errada quando o vizinho muda de tamanho.
- Dois fracassos do gerador em algo que um script diz exatamente (escala, frente, peça móvel) = escrever o script em vez de gastar a terceira geração.

## Animação e esqueleto (rig novo, retarget, bicho)
- Depois de importar, conferir tocando no Godot, não só no Blender:
  1. **Pose, não só a raiz**: braços e pernas balançam. Boneco deslizando em pose T = mapa de ossos perdeu as cadeias.
  2. **Lados**: braço esquerdo não mexe o direito.
  3. **Pés**: plantados no contato, sem patinar (riscas de 1 m do `fight_reel --reel=move`).
  4. **Escala**: humano 1,6–2,0 m; animação de outra fonte pode vir em centímetros.
  5. **Frente**: anda para onde olha; conferir de novo depois de cada retarget ou reimport, corrigindo no import, nunca no código do jogo.
  6. **Licença** da animação e do modelo guardada junto (nada de Mixamo).
- Pesos de pele: um osso não pode puxar vértice que só alcança "pelo ar" (pata puxando a barriga, braço puxando o quadril). Malha de várias partes fundidas: limitar quais ossos valem em cada região.
- Mapa de ossos gerado por ferramenta vale só para aquele rig; o lado da fonte (nomes da UAL, do cavalo CC0) é o que se reaproveita.
- Conferir interpenetração com a animação rodando, não só na pose de descanso.
- Peça provisória (bloco, primitiva) para testar jogo fica anotada como pendente de troca, nunca contada como pronta.

## Scripts do Blender (`tools_src/*.py` e skills `blender-*` em `.claude/skills`)
- Rodar com `--background --factory-startup --python-exit-code 1` (sem addon/preferência do usuário; erro vira código de saída).
- Nunca gravar na pasta de origem (`tools/vendor`, downloads): saída sempre em `art/` ou scratchpad.
- Idempotente: rodar de novo troca só o que o próprio script criou (nomes com prefixo), nada duplica.
- Um trabalho por processo em lote grande (o Blender acumula memória); caminhos absolutos em background (`//` é relativo ao .blend aberto).
- Não guardar referência a objeto do Blender entre etapas que recarregam/desfazem: guardar o nome e buscar de novo.
- Resultado em JSON de uma linha por arquivo, não texto solto: fácil de conferir e comparar.
- Blender fixo em 5.2; as skills `blender-*` foram escritas para 5.3 (sem LoopTools embutido nem `primitive_quad_sphere_add` aqui).
- Render/assado no Cycles (flipbooks, texturas): imagem que é dado vai com view transform `Standard` (AgX muda os valores); grão se resolve com denoise (OIDN com passes de albedo + normal) antes de subir amostras; vagalume com clamp indireto 5–10; fumaça densa e clara pede `volume_bounces` 1–2; névoa/fumaça numa camada separada denoisa melhor; `use_persistent_data` acelera sequência de quadros.
- Conferir modelo sob a luz do jogo, não do Blender: o que vai para o Godot é malha, textura e animação; luz, céu, névoa e pós do Blender ficam para trás.

## Criatura gerada → modelo de jogo com esqueleto e clipes (`tools_src/creature_pipeline.py`)
Um `tools_src/build_<espécie>.py` por bicho só com os números (corte da base, altura real, juntas, clipes); sem `cut_z` ele só tira a folha do modelo cru com régua para ler esses números. Exemplo: `build_boar.py`.
- Malha crua do Tripo vem partida nas costuras de UV (javali: 240 ilhas num corpo só): soldar antes de cortar a base, contar ilhas ou tapar buraco.
- A pose crua está no meio de um passo: pés esquerdo e direito em lugares diferentes. Achar cada sola pela malha (vértices no chão por lado e por metade do corpo); junta espelhada erra o pé.
- Osso de cima da perna nasce dentro do corpo peludo e os pesos automáticos o deixam arrastar a barriga (o corpo "incha" na corrida): acima da altura em que a perna aparece (`skin_below`), o peso da perna passa para o osso em que ela está presa.
- Queda (Death): pedir uma descida maior que a necessária e deixar o pipeline apoiar o corpo no chão quadro a quadro; descida fixa afundou 0,27 m no meio da queda.
- Workbench desenha a imagem **ativa** do material: depois de assar a normal, reativar o albedo, senão a folha de conferência sai azulada.
- Exportar com `scene.render.fps` igual ao dos clipes: com o padrão (24) e chaves feitas a 30, todo clipe saiu 1,25× mais longo.
- Laço não existe no glTF: `features/mobs/creature_import.gd` (script de import) marca Idle/Walk/Run; `_subresources` no `.import` é reescrito pelo Godot com centenas de linhas.
- Clipe no lugar: anotar no gerador a velocidade em que o pé não patina (passada ÷ (parte do ciclo no chão × duração)).
