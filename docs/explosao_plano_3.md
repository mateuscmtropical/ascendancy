# Explosão, rotina 3 de 4: fogo desenhado

Plano (briefing no repo privado de referências, `rotina_3_fogo_desenhado.md`):

1. **Bola de fogo cel** (`flipbook_smoke.gdshader`, `fireball_material.tres`, rampa de fogo nova):
   calor quantizado em 4 faixas duras (branco-quente, amarelo, laranja, vermelho-escuro), borda do
   alfa recortada e deformada por ruído em línguas pontudas, contorno fino vermelho-escuro, miolo
   com emissão acima do limiar do glow; faíscas da explosão em lascas esticadas pela velocidade.
2. **Crosta esfriando**: entre +1 e +4 s placas de crosta (padrão celular de uma amostra de textura
   de ruído, sem laço) com fendas amarelas apagando; o mesmo no corpo e nos novelos do chapéu
   enquanto quentes; nada de crosta abaixo de ~0,5 de força.
3. **Fumaça desenhada**: 2–3 faixas de luz duras, sombra roxo-acinzentada, borda dura com contorno
   escuro; depois de ~5 s fuligem cinza-escura/marrom, não bege.
4. **Bolas de fumaça na base** no lugar da faixa contínua de poeira: ≤ 16 bolas grandes e separadas
   que rolam para fora do pé.
5. **Coluna escura** sob o chapéu, de +2 a +10 s.
6. **Fogo no capim**: anel de labaredas desenhadas (só visual) entre o raio de dano e o jogador, até
   ~10 m dele (nunca dentro de `CASTER_SAFE_RADIUS`), acendendo em 1–2 s e queimando ~8 s.
7. Testes GUT da forma nova (teto de instâncias, fogo que não alcança o jogador, crosta só com força).
