# Animação no padrão Disney, fluida e rápida: referências e regras

Pedido do dono: "deixar as animações seguindo o padrão da Disney, bem fluidas. Não é lenta, são fluidas." Fluido
aqui quer dizer movimento que se lê liso (arcos, partes do corpo chegando em tempos diferentes, sobra que assenta),
com o mesmo tempo de golpe de antes. Nenhum quadro ativo muda: o corte cruza o alvo no mesmo quadro, o combo encadeia
no mesmo quadro e o clipe dura o mesmo.

## Referências

| Fonte | O que ela ensina | Regra que tiramos |
|---|---|---|
| Frank Thomas e Ollie Johnston, *The Illusion of Life: Disney Animation* (1981), cap. 3, os 12 princípios | Antecipação, slow in/slow out, arcos, follow-through e ação sobreposta, ação secundária, timing, exagero, squash e stretch | A lista que o código segue, princípio por princípio (tabela abaixo) |
| Richard Williams, *The Animator's Survival Kit* (2001), capítulos de spacing, "breaking joints", "overlapping action" e "flexibility" | O movimento sai do quadril e vai até a ponta: quadril, tronco, ombro, cotovelo, mão, ponta da arma, cada um um ou dois quadros atrás do anterior. As poses de ponta usam espaçamento apertado (slow in/out) e o meio do golpe espaçamento largo. Tudo anda em arco | Atraso por cadeia (LEAD_FRAMES), punho girando em volta do ombro (ARC_PIVOTS) e o golpe largo no meio com chegada que passa e volta |
| Jonathan Cooper, *Game Anim: Video Game Animation Explained* (CRC Press, 2019), cap. "The 12 principles", reproduzido em https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games | No jogo a antecipação custa resposta, então fica curta. O follow-through é livre (o jogador pode cancelar), e segurar uma pose forte no follow-through faz o golpe ser lido melhor que o trecho rápido | Antecipação e quadro ativo não mudam. A sobra e o assentamento entram só depois do golpe, entre o golpe e o quadro em que o próximo pode começar |
| David Rosen, GDC 2014 Animation Bootcamp, "An Indie Approach to Procedural Animation" (Overgrowth), https://gdcvault.com/play/1020049/Animation-Bootcamp-An-Indie-Approach | Poucas poses-chave e interpolação procedural bem escolhida (curvas, molas, sobreposição) dão movimento fluido e responsivo | Nossos clipes já são poses-chave em código. A fluidez entra na interpolação (arcos, atraso por canal, sobra amortecida), não em mais poses |
| Bruno Velazquez (Santa Monica Studio), GDC 2019, "Animating God of War", e "Creating fluid combat animations for the new God of War", https://gamedeveloper.com/production/creating-fluid-combat-animations-for-the-new-i-god-of-war-i- | O peso de Kratos vem do corpo inteiro no golpe, com o quadril puxando, e as transições entre golpes são encadeadas sem voltar à guarda | O quadril e o tronco começam antes do braço, e o encadeamento continua no mesmo quadro (CHAIN_FRAMES) |
| Elden Ring, ataques de espada e escudo quadro a quadro (estudo já no repositório: `espada/referencias/elden_ring_ataques_5fps.jpg`) | A lâmina passa pela frente e por cima em arco, o fim do golpe passa um pouco do ponto e volta, e a cabeça chega depois do tronco | Arco pela frente (over_the_front, já existia), a sobra na chegada e a cabeça atrasada |

## O que matava a fluidez (auditoria)

- **Espada e broquel (`tools_src/sword_rig.py`)**
  - A interpolação `eased` nunca passa de uma pose ("segura o que segura"). Bom para pose parada, mas cada golpe chegava no fim e parava seco, sem follow-through.
  - Todos os canais tinham as chaves no mesmo quadro. Quadril, tronco, braço e lâmina saíam e chegavam juntos, em bloco.
  - O punho ia em linha quase reta entre chaves (cúbica por componente), não em arco em volta do ombro.
  - Eram 30 chaves por segundo, e o corte vai da armação ao golpe em 2 quadros (6 a 8). A lâmina pulava 60° ou mais de um quadro para o outro, e o Godot ligava os pontos em reta (o import está a 60 fps mas só reamostrava os mesmos pontos).
- **Golpes sem arma, chutes e magias (`tools_src/build_combat_animations.py`)**
  - Já estavam a 60 fps, com Catmull-Rom e atraso de tronco e cabeça (OVERLAP_LAG).
  - Sem sobra nas mãos: o soco volta à guarda pelo caminho da ida.
- **No jogo (`features/player/upper_body_overlay.gd`)**
  - A mistura do tronco por cima das pernas subia o peso em linha reta. Isso dá um tranco de velocidade no começo e no fim da mistura.
  - As misturas do AnimationPlayer são curtas (0,06 a 0,2 s) e ficam como estão. Alongar amoleceria a entrada do golpe.

## Regras aplicadas (cada uma com o número no código)

| Princípio | Regra | Onde |
|---|---|---|
| Ação sobreposta (overlap, "breaking joints") | O quadril vai 1 quadro (a 30 por segundo) à frente das chaves e o tronco 0,5. O braço e a lâmina ficam nas chaves, então o golpe acerta no mesmo quadro. A cabeça vem 1 quadro atrás e os cotovelos 0,5. O atraso cresce nos 3 primeiros quadros e some nos 3 últimos e em volta do quadro de encadeamento, assim o primeiro quadro, o último e o quadro em que o próximo corte começa são exatamente as poses de antes (o combo encadeia e o loop fecha) | `sword_rig.LEAD_FRAMES`, `LEAD_RAMP_FRAMES`, `pinned` |
| Arcos | Entre chaves, o punho da espada e o do broquel giram em volta do ombro (interpolação esférica do vetor ombro→punho, com o comprimento indo de uma chave à outra), em vez de cortar em linha reta | `sword_rig.ARC_PIVOTS`, `arced` |
| Follow-through e assentamento | Onde um canal chega rápido numa chave (pelo menos 40% do trecho mais rápido dele no clipe) e sai mais devagar (velocidade depois menor que metade da de antes), ele passa da chave na direção em que vinha e volta: uma oscilação amortecida (período de 6 quadros, decaimento de 2,5) que é zero na própria chave e some até a chave seguinte. Toda chave continua exata. Força por canal: lâmina 0,45, cabeça 0,4, punho 0,35, tronco 0,25, quadril 0,2. Os pés não oscilam (ficam plantados). Nos golpes sem arma e nas magias vale o mesmo, com mãos 0,3, pé que chuta 0,25, tronco 0,2 e cabeça 0,35 | `sword_rig.SETTLE_SHARE`, `build_combat_animations.SETTLE_SHARE`, `stops`, `settle_offset` |
| Slow in / slow out e espaçamento | As poses de ponta seguem com tangente zero (a cúbica monotônica). O meio do golpe fica largo. Cada clipe é amostrado 2 vezes por quadro, a 60 chaves por segundo, então os 2 quadros do corte viram 4 pontos no arco, e o golpe não fica mais lento | `sword_rig.SUBSTEPS`, `build_melee_animations.export_at_substeps` |
| Antecipação | Já existia (o tronco gira contra o golpe em COCK). Não aumentamos: no jogo a antecipação custa resposta (Cooper) | `sword_moves.py` sem mudança de tempo |
| Timing | STRIKE_FRAMES, CHAIN_FRAMES e o comprimento dos clipes não mudam. Um teste fica de guarda | `tests/unit/test_disney_motion.gd` |
| Mistura no jogo | O peso da mistura do tronco anda em smoothstep (sai e chega com velocidade zero), não em reta, com a mesma duração | `features/player/upper_body_overlay.gd` |
| Exagero e squash/stretch | Ficam nos efeitos (rastro da lâmina, faísca, explosão), não no esqueleto: osso humano não estica | Sem mudança neste passo |
