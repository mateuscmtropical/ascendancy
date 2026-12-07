# Serras distantes: referências (2026-12-07)

Pesquisa antes de mexer nas serras (relevo distante `WildsHorizon` e chão dos pedaços além de
140 m; cor em `art/shaders/wilds_ground_color.gdshaderinc`).
Só técnica e clima; nada copiado. **[src]** = fonte abaixo; **[nota]** = leitura nossa.

## O que as referências dizem
- **Perspectiva aérea não é só "névoa azul".** Pelo ar, a cor vai de transparente a azul e depois a
  quase branco: serra a meia distância fica azul fundo, a do fundo fica clara, e **nunca mais clara
  que o céu logo atrás dela** [src 1]. Névoa de cor única ou pinta a do meio de lilás lavado (cor do
  horizonte) ou a do fundo escura demais (cor do zênite).
- **Encosta na sombra vira chapada azul; encosta ao sol mostra a cor do chão** (verde, rocha) por
  cima da névoa [src 1]. É a silhueta em duas tintas das serras desenhadas.
- **Névoa por canal e cor do sol:** extinção e luz espalhada por canal (vermelho some antes do azul) e
  a névoa puxando para o amarelo na direção do sol [src 2].
- **Fundo sem graça** é quase sempre detalhe de menos escondido atrás de névoa e borrão; melhor
  poucas formas fortes e claras do que tudo lavado [src 3]. Em BotW a crítica e os próprios jogadores
  descrevem as serras longe como aquarela chapada, atrás de muita névoa [src 4].
- **Rocha × grama pela inclinação** (chão plano relva, ladeira rocha) com ruído na regra para a
  emenda não parecer curva de nível; **faixas por altura** que se misturam macio [src 5].
- **Gradiente de cor por altura e distância** nas rochas e serras foi recurso declarado de Genshin
  (atualização 4.4, "Gradient Tint Rock") [src 6]; terreno e rocha lá usam sombreamento menos
  estilizado que a grama e LOD em tudo [src 7].
- **Mais detalhe ao longe em TotK** que em BotW (árvores e formações de rocha) [src 8].

## O que aplicamos [nota]
- Malha e vértices iguais (as árvores de longe sentam nela); tudo no shader.
- O que estava ruim: a rocha era pintada com estratos em curva de nível torcidos por ruído (parecia
  mármore/veio de madeira) e manchas de camuflagem; luz chapada; rocha lilás.
- Rocha com ravinas que descem a encosta: ruído alongado na vertical lido nos dois planos em pé
  (x-y e z-y) pesados pela normal (projeção triplanar sem o plano de cima), cor só em dois tons
  suaves, cinza frio na sombra e quente na luz. As ravinas entortam a normal (diferença finita nos
  mesmos dois planos), então a luz do sol desenha cristas e sulcos que a malha de 32 m não tem.
- Borda nítida de pincel entre rocha e relva, nunca mais fina que um pixel (`fwidth`).
- Ravinas desbotam entre 700 e 1800 m: longe sobra a massa da rocha, sem chuvisco.
- Relva do alto mais fria e escura (`alpine_shade`, também no capim de longe).
- Perspectiva aérea em dois passos: a meia distância puxa para um azul fundo, bem longe clareia até a
  cor do horizonte; a mesma conta nas árvores de longe (`tree_impostor.gdshader`).
- Custo: a cor das serras segue em 4 leituras de textura; o relevo pintado passou de 3 para 4 e agora
  vale também no chão dos pedaços além de 140 m (só nas ladeiras, para não haver emenda de luz na
  borda do horizonte). Sem malha nova, sem passe novo: desenhos e triângulos iguais na medida.
  O fps na L4 do Colab (dividida com outras tarefas) variou até ~70% entre rodadas da mesma versão
  e o tempo de GPU veio zerado; a diferença não se resolve lá. Conferir com a medição padrão
  (`tools_src/fps_standard.sh`) no PC do dono.

## Fontes
1. runevision, "Notes on atmospheric perspective and distant mountains" (2025):
   https://blog.runevision.com/2025/06/notes-on-atmospheric-perspective-and.html
2. Inigo Quilez, "Better fog": https://iquilezles.org/articles/fog/
3. Game Developer, "A study of lackluster far-off scenery in games":
   https://www.gamedeveloper.com/design/a-study-of-lackluster-far-off-scenery-in-games
4. Unreal forums, "What are optimization techniques used to create very large seamless terrains?"
   (comentários sobre BotW): https://forums.unrealengine.com/t/what-are-optimization-techniques-used-to-create-very-large-seamless-terrains/82057
5. Unreal Engine, Stylized Landscape showcase (checagem de ângulo e transição de distância):
   https://docs.unrealengine.com/4.26/ko/Resources/Showcases/Stylized/Landscape
6. Sportskeeda, Genshin Impact 4.4 graphics update (Gradient Tint Rock):
   https://www.sportskeeda.com/esports/genshin-impact-4-4-graphics-update-brings-two-new-features
7. Habr, análise da renderização de Genshin: https://habr.com/en/articles/874866
8. Kotaku, melhorias gráficas de TotK: https://kotaku.com/zelda-tears-kingdom-botw-2-graphics-improvements-1850108255
