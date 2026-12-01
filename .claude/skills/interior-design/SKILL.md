---
name: interior-design
description: Use BEFORE designing or changing any building plan, room, interior layout, furniture arrangement, prop set, crypt/dungeon or set dressing in Ascendancy. Forces real-world references (photos + floor plans), a headcount-sized room program, real furniture logic and a side-by-side check, so rooms never come out empty, illogical or "sem alma".
---

# Design de interiores e de prédios (regra do dono)

"PEGUE INSPIRAÇÃO DE COISAS REAIS PRA NÃO SAIR FAZENDO MERDA." Nada de layout inventado da cabeça.

## 1. Referências antes de qualquer código
- Buscar imagens reais do MESMO tipo de lugar (ex.: biblioteca de mosteiro, dormitório de orfanato antigo, refeitório de convento, cozinha de fazenda, catacumbas/ossuário) e, para prédios, PLANTAS BAIXAS reais.
- Mínimo: 6–10 fotos por tipo de cômodo + 2–3 plantas por prédio. Também concept art de jogo do mesmo gênero (só como clima; nunca copiar).
- Salvar fora do repo público (scratchpad ou repo privado ascendancy-refs). Montar uma folha de referência.
- Escrever um resumo por cômodo: o que tem, quantos, como está disposto, distâncias, materiais, luz. É esse resumo que o código segue.

## 2. Programa dimensionado por gente
- Definir quem vive/usa o lugar e quantos (ex.: 40 crianças, 8 freiras, 3 professores, cozinheira).
- Daí sai: camas, lugares à mesa, carteiras, lavatórios/latrinas, armários, cadeiras de capela.
- Cada função é um cômodo inteiro: dormitório é CHEIO de camas; grupos diferentes têm alas separadas (crianças × freiras).
- Prédio de fantasia medieval: incluir o que o mundo pede (sala de prática de magia, sala de esgrima/armas, capela) além do básico (cozinha, despensa, refeitório, banheiros, estudo, biblioteca, sala de estar, enfermaria, lavanderia).
- Se o programa não cabe, AUMENTAR o prédio (mais andares, alas, anexos). Nunca espremer.

## 3. Lógica real dos móveis
- Assento sempre junto e virado para o que usa (banco ENCOSTADO na mesa, nunca na frente bloqueando).
- Fileiras retas, paralelas à parede, espaçamento uniforme; corredores ≥ 1,2 m; porta com 1,5 m livre dos dois lados; nada alto na frente de janela.
- Armazenamento nas paredes; mesas com seus assentos; luz sobre mesa e corredor.
- Paredes usadas: rodapé/lambri, quadros, crucifixo, relógio, cabides, prateleiras, arandelas.
- Sinais de uso: objetos em cima das mesas, coisas penduradas, tapetes gastos, pequenas bagunças coerentes.

## 4. Pessoas e corpos
- Figuras humanas (santos embalsamados, estátuas, corpos, NPCs parados) usam os modelos de personagem do projeto (Quaternius base / villager) com pose e roupa; nunca bonecos de primitivas.

## 5. Mistério e revelação
- Passagens secretas escondidas de forma crível (atrás/embaixo de estátua, estante que gira, painel), com animação de revelar. Nada de alçapão óbvio.

## 6. Leitura do lugar (praça, quadra, cripta, andar, trecho do mundo gerado)
Quatro coisas separam um lugar de um monte de caixas; conferir em blocos simples antes de detalhar:
- **Caminho**: um jeito de atravessar (rua, escada, ponte, trilha, marcos). Sem ele o resto é mobília.
- **Marco**: uma coisa mais alta e diferente que todo o resto (catedral, torre, árvore enorme) para orientar e dar escala.
- **Hierarquia**: pelo menos três tamanhos; tudo do mesmo porte não tem frente nem fundo.
- **Fechamento**: algo divide o chão (muro, sebe, quadra, terraço) para o aberto parecer escolhido, não sobra.
Regras de colocação:
- Peça larga em terreno inclinado assenta no ponto **mais baixo debaixo da pegada inteira**, não no centro (senão um canto fica no ar).
- Rede de ruas: nivelar o chão de toda a rede antes de assentar o calçamento; senão laje vizinha forma degrau.
- Primeiro nivela as ruas, depois cava o rio; ao contrário, a rua represa o rio em cada cruzamento.
- Tudo medido contra uma pessoa de 1,8 m; nenhuma peça dentro de outra; o que encosta de propósito (trecho de muro, pedaços de rua) é marcado como grupo.
- O terreno manda na distribuição: vila num vale se junta nos terraços, num morro segue a crista.
- Uma fonte de altura só para chão, pés, props, caminhos e água; colisão com a mesma posição e tamanho do visual.
- Pulo e degrau: testar o alcance com o controle do jogador de verdade, não por conta.
- Conferir de dois pontos: olho do jogador (o que tapa a vista) e visão de cima (o que sobrou ou bateu).
- Separar frente, meio e fundo sem a névoa apagar as silhuetas de longe.
- Água não é chão nem cava terreno: leito e margem são do terreno.

## 7. Verificação
- Prints de cada cômodo (olho 1,6 m + recortes 2–3×, skill godot-run) lado a lado com as referências. Se não lembra a foto real, refazer antes de mostrar.
- Relatório ao dono: referências usadas, contagens do programa, o que ficou diferente e por quê.
