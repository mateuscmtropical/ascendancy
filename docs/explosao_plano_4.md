# Explosão, rotina 4 de 4: quadro de impacto e amarração final

Plano (briefing no repo privado de referências, `rotina_4_quadro_de_impacto.md`):

1. **Quadro de impacto** (`features/combat/impact_frame.gd` + `art/shaders/impact_frame.gdshader`):
   `CanvasLayer` acima da cor da cena (`SpellGrade`) e abaixo do HUD (roda de magias, fps, menu),
   um `ColorRect` de tela inteira e um passe só. Só na carga cheia (`MAX_BOOM_ENERGY`):
   - **A** (0,13 s a partir do `blasted`): desenho nosso, centrado no ponto do impacto na tela.
     Duas propostas, uma ligada e a outra atrás de um export (o dono troca):
     - *Selo partido*: tela branco-quente, o alvo vira um selo de runas carmesim e dourado
       que racha em anéis concêntricos (sem linhas radiais);
     - *Eclipse*: tela branca com um disco carmesim-escuro no alvo cercado por uma coroa
       dourada em anel, como um sol negro.
   - **B** (+0,13 s): creme quente chapado `#F2E6CF` com o anel de runas quase invisível ainda
     abrindo.
   - Depois de B, 0,1 s de transição para o mundo já laranja.
   - Relógio sem a escala do `Engine.time_scale` (o mesmo do `SpellGrade`): a parada do estrondo
     não estica o quadro. Fora dos ~0,4 s o retângulo fica escondido.
   - Acessibilidade: "Reduzir clarões" em `GameSettings` troca A/B por um creme suave de 0,2 s.
2. **Raio plantado em silêncio**: na carga cheia o raio de lava fica branco-quente e fino nos
   últimos quadros da queda e acende um anel branco no chão do alvo por ~0,1 s.
3. **Sincronismo**: o estrondo, o golpe e o quadro A no mesmo `blasted`; o silêncio cobre o raio
   plantado. Conferir numa gravação a 30 fps.
4. **Amarração**: folha ref × nossa nos 12 momentos, medidas de cor e som, explosões fracas e
   cancelar sem nada disso, e a lista priorizada do que falta.
