# Taverna de noite: falas da multidão, referências

Pesquisa sem ouvir os jogos, só pelo que se sabe do desenho de som deles (The Witcher 3, Kingdom
Come: Deliverance, Skyrim). Nenhuma fala, nenhum clipe e nenhuma frase foram copiados: as falas do
jogo são originais (`tools_src/generate_tavern_voices.py`). Os números abaixo são o que escolhemos
para o nosso salão de 8 a 14 fregueses, não medidas dos outros jogos.

1. **Pouca fala distinta, muito fundo.** Nas tavernas desses jogos quase tudo que se ouve é um
   burburinho contínuo e sem palavras; as falas inteligíveis são raras e vêm de poucos NPCs. Aqui o
   burburinho já existe (`tavern_murmur.ogg`); cada arquétipo ganha só 8 falas (4 por voz), e o
   bardo 4. Pouca variedade se nota mais que o volume, então repetição é aceitável com pausas longas.
2. **Falas curtas, de 1 a 3 s, sem história.** O que se ouve de passagem são brindes, risadas,
   pedidos de bebida, pedaços de fofoca que acabam no meio e reações ao jogo de dados. Nada que peça
   que o jogador pare para entender. Frases de até uns 6 palavras, com a emoção na primeira sílaba.
3. **Uma de cada vez, com respiro.** A multidão não fala em cima uma da outra de forma que se
   distinga uma voz: uma fala sai, o burburinho cobre o resto. Regra do jogo: no máximo uma voz
   falando por vez em todo o salão, e cada freguês espera de 8 a 20 s entre uma fala e outra
   (a fila livre vale para o salão inteiro, não por mesa).
4. **Espacial, baixo e dentro da sala.** A voz sai da posição do freguês (3D), bem abaixo da música e
   do diálogo principal, e perde agudo e volume de fora da porta, como o burburinho. Se existir um
   barramento de reverb da taverna, a fala passa por ele; sem ele, passa pelo de efeitos. Meta:
   cerca de 10 dB abaixo do volume nominal do clipe, que já vem normalizado em -18 LUFS.
5. **O bardo marca o ritmo, não compete.** O músico do palco fala só entre músicas ("obrigado",
   "essa é para a estrada") e a música abaixa o resto; os fregueses falam sentados, e quem ainda
   anda não fala. Cada freguês tem a voz do seu tipo (aldeão, aventureiro, bardo), com homem e mulher
   em vozes diferentes do catálogo e nunca a de um lojista, para a voz não denunciar o NPC.
