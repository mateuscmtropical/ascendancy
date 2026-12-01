# Explosão, rotina 1: distância, tamanho na tela e cor da cena

Plano (série de 4 rotinas que levam a magia de explosão ao nível de sensação do jogo de referência,
copiando só ritmo e força, nunca o visual):

1. **Distância e escala**: carga cheia cai a ~55 m (fraca ~28 m, olhando para cima até ~120 m);
   raio de dano, cratera e fogo reduzidos para nunca alcançar quem conjura; bola de fogo e cogumelo
   reescalados para encher a tela da câmera do jogador com a base visível.
2. **Cor da cena** (`SpellGrade`): passe único de tela cheia abaixo do HUD; na carga mata o verde e
   puxa para magenta escuro (ease-in), no estouro tinge laranja quente e decai em ~8 s. Curvas
   analíticas testadas em GUT, tempo real (ignora o hit stop), escala pela força da carga.
3. **Pilha de círculos legível**: círculo do céu maior, no terço de cima da tela da câmera do
   jogador, brilhando mais com a carga; círculos do chão visíveis em volta do alvo.
