# Corrida e sprint: estudo de Elden Ring e Devil May Cry 5

Pedido do dono: "A forma que o boneco está correndo (w) e correndo rapido (shift + w) está ridicula, pegue como
referencia devil may cry ou elden ring".

As referências são vídeos de terceiros e ficam fora do repositório. Daqui só saem medidas e regras. O que segue foi
medido em quadros recortados de lado (12 e 30 quadros por segundo, com ffmpeg). Medidas de ângulo e altura são feitas
a olho no quadro e têm erro de uns 5 graus e alguns centímetros.

## Fontes

| Fonte | Trecho | O que se vê |
|---|---|---|
| Video Game Animation References, "Elden Ring Animations [Light Weapon Movements]", youtube.com/watch?v=aRRBR4JKEBA | Run 0:38, Sprint 1:05 | Movimento com arma leve numa mão, que vale para espada reta, escudo pequeno e médio (o canal diz que as animações são as mesmas para esse grupo). Há câmera de lado em 0:41 a 0:45 (corrida) e 1:09 a 1:14 (sprint) |
| Mesmo canal, "Elden Ring Animations [Unarmed Movements]", youtube.com/watch?v=PVVQSZ6Lk44 | Run 1:41, Sprint 2:48 | Sem arma. Lado em 1:45 e 2:04 (corrida) e 2:50 a 2:54 (sprint). O trecho de 2:29 é o giro ("Run to pivot"), não o sprint |
| Mesmo canal, "Devil May Cry 5 Dante Animations [Movement Animations]", youtube.com/watch?v=h1cDRMpm_zo | Jog 3:45, Run 4:52 | Dante com a espada nas costas. Quase só câmera de trás e de três quartos; o dash não foi visto |
| Richard Williams, *The Animator's Survival Kit* (2001), capítulo de corridas | | As quatro poses da corrida (contato, baixa, passagem, alta), o corpo mais baixo logo depois do contato e mais alto no voo, e os braços contrários às pernas |
| Adobe, "Animation run cycle", adobe.com/uk/creativecloud/animation/discover/animation-run-cycle.html | | O contato é a pose que define o ciclo. Os braços chegam ao ponto mais esticado no alto do voo |
| Rune Skovbo Johansen, GDC 2009, "Dynamic Walking with Semi-Procedural Animation" (blog.runevision.com/2009/03/locomotion-system-gdc-2009-slides.html) | | O pé plantado fica parado no chão: a velocidade dele no ciclo tem de ser a do corpo no jogo (ritmo do clipe = velocidade do corpo / velocidade do pé) |

## Quadro a quadro

### Elden Ring, corrida sem arma (PVVQSZ6Lk44, 1:45 e 2:04)

- **Tronco:** o peito fica aberto, com uns 10 a 15 graus à frente. A cabeça fica de pé e olha para a frente.
- **Braços:** cotovelo dobrado em 80 a 100 graus. O punho vai de ao lado do quadril (atrás) até a frente da barriga ou do peito baixo. Não passa da altura do peito e não cruza a linha do meio. O braço balança do ombro, contrário à perna.
- **Joelhos:** a perna de apoio dobra pouco no meio do apoio. Na passagem, o joelho da perna que vem fica à frente na altura do quadril baixo. O calcanhar de trás sobe até perto da altura do joelho.
- **Pélvis:** quica duas vezes por ciclo, mais baixa no meio do apoio e mais alta no voo. É um quique visível, de uns 5 cm.
- **Passada:** o pé pousa um pouco à frente do quadril (não esticado lá na frente) e sai bem atrás. Há voo claro entre um pé e outro.
- **Cadência:** um passo a cada 0,33 a 0,4 s (de 4 a 5 quadros a 12 por segundo entre poses iguais de pés trocados). O ciclo de dois passos fica em 0,7 a 0,8 s.

### Elden Ring, sprint sem arma (PVVQSZ6Lk44, 2:50 a 2:54)

- **Tronco:** inclinado uns 15 a 20 graus do quadril ao pescoço, bem mais que na corrida. A cabeça fica um pouco à frente do peito. Nós usamos uns 26 graus: um pouco mais, para a inclinação ler também na câmera de trás do jogo.
- **Braços:** bombeiam forte. O punho da frente sobe até a altura do peito, e o de trás passa bem atrás do quadril com o cotovelo alto. O cotovelo fica perto de 90 graus.
- **Pernas:** o calcanhar de trás chuta alto, quase até a altura do quadril. O joelho da frente sobe até a coxa quase na horizontal. A passada é mais longa que a da corrida.
- **Cadência:** um passo a cada uns 0,3 s, ciclo perto de 0,6 s. O pé fica pouco tempo no chão e o voo dura mais.

### Elden Ring, corrida com arma leve numa mão (aRRBR4JKEBA, 0:41 a 0:45)

- **Arma:** a mão da arma fica baixa, na altura do quadril, um pouco à frente dele, com o braço quase esticado e o cotovelo um pouco dobrado. A lâmina sai para trás e para baixo, em diagonal de uns 30 graus abaixo da horizontal, com a ponta atrás do corpo, perto do chão.
- **Braço da arma:** balança pouco, uns 15 a 20 cm. A arma pesa.
- **Outro braço:** balança solto do lado do corpo, mais baixo que na corrida sem arma. O vídeo não tem escudo; pôr o broquel nesse braço, solto ao lado com a face para fora, é inferência nossa (o canal diz que a corrida é a mesma com escudo pequeno).
- **Tronco e pernas:** os mesmos da corrida sem arma (o canal confirma que é a mesma corrida para o grupo inteiro).

### Elden Ring, sprint com arma leve (aRRBR4JKEBA, 1:09 a 1:14)

- **Arma:** o braço da arma recua e a lâmina vai reta para trás, quase horizontal, um pouco abaixo da linha do quadril.
- **Outro braço:** bombeia como no sprint sem arma.
- **Tronco:** a mesma inclinação do sprint sem arma, uns 20 a 25 graus.

### Devil May Cry 5, Dante (h1cDRMpm_zo, 3:45 a 5:15)

- **Corrida:** passada longa e muito saltada, com um quique da pélvis maior que o de Elden Ring.
- **Braços:** soltos e baixos, com o punho perto do quadril. O braço não fica em guarda: a espada vai nas costas, e as mãos ficam livres.
- **Tronco:** de pé, levemente à frente, e o casaco reage ao quique, como ação secundária.
- **Para nós:** o quique e os braços soltos confirmam Elden Ring. O ritmo de DMC é mais teatral. A câmera do vídeo quase não mostra o lado, então a passada e o quique de DMC são de olho, de trás e de três quartos, não medidos.

## O que estava errado nos clipes de antes

- **Corrida (W), `combat/Run`:** era o Jog da biblioteca com a passada encurtada a 64%. O pé ficava mais perto do quadril na mesma altura e o joelho dobrava para compensar, então o corpo parecia agachado. Os punhos ficavam altos no peito o ciclo todo, como em guarda de boxe.
- **Sprint (Shift+W), `ual1/Sprint`:** os punhos ficavam fechados no peito, com pouco balanço.
- **Armado, `melee/Run_Armed` e `melee/Sprint_Armed`:** pernas e tronco da biblioteca. O braço da espada balançava como na biblioteca, com a mão no peito, e por isso a espada ficava em pé, colada no rosto. O broquel ficava preso no peito cobrindo o tronco.

## Regras tiradas (os números estão em `tools_src/run_moves.py`)

| Medida | Corrida (W) | Sprint (Shift+W) | De onde vem |
|---|---|---|---|
| Ciclo de dois passos | 0,70 s | 0,60 s | Cadência de Elden Ring |
| Velocidade do pé plantado | 5,2 m/s (a do corpo) | 8,2 m/s (a do corpo) | O ritmo no jogo é 1,0 e o pé não escorrega |
| Parte do ciclo com o pé no chão | 24% | 18% | Voo claro na corrida e maior no sprint |
| Pé pousa à frente | 0,37 m | 0,36 m | Pouco à frente do quadril, sem esticar a perna |
| Calcanhar sobe atrás | 0,30 m | 0,42 m | O chute de calcanhar do sprint |
| Pélvis: mais baixa / mais alta | -7 / -2 cm | -9 / -4 cm | Quica duas vezes por ciclo; joelho solto, não agachado |
| Tronco: quadril / peito | 8 / 14 graus | 18 / 30 graus | Peito aberto na corrida, inclinado no sprint |
| Giro: quadril / ombros (contrários) | 9 / 8 graus | 11 / 11 graus | O ombro acompanha o braço que vai à frente |
| Punho sem arma, frente / trás (abaixo da linha dos ombros) | 0,28 / 0,40 m | 0,06 / 0,34 m | Do quadril ao peito baixo; no sprint, de trás do quadril ao queixo |
| Espada | Mão no quadril, lâmina para trás e para baixo, balanço de 18 cm | Mão recuada, lâmina reta para trás | Elden Ring, arma leve |
| Broquel | Solto ao lado do quadril esquerdo, face para fora, balanço contrário | Braço bombeando | Inferência a partir de Elden Ring (o vídeo não mostra escudo) |
| Atraso (sobreposição) | Braços 4% do ciclo, peito 2%, cabeça 5% | O mesmo | O corpo leva e os braços seguem (Williams, "overlapping action") |

## Como o pé não escorrega

Do contato até sair do chão, o pé anda para trás em linha reta, na velocidade do corpo no jogo. A curva de voo sai
com 45% dessa velocidade e chega com 70%: o pé volta um pouco atrás ao sair e, antes de pousar, passa uns 13 a 22 cm
do ponto de contato e é puxado de volta (ground speed matching). Assim ele toca o chão já correndo com ele, e o pouso
não freia o pé. A altura do pé também sai e chega com velocidade, então ele não fica raspando rente ao chão. As pernas e o tronco são os mesmos nos três clipes de cada passo
(sem arma, armado e de escudo erguido, `melee/Block_Run`), e um só ritmo por postura vale para todos.
`tests/unit/test_run_gait.gd` mede no esqueleto a velocidade do pé plantado vezes o ritmo do jogo.
