---
name: game-feel
description: Sensação de impacto (game feel / juice) em golpes, magias, pulos, pousos e explosões - tremor de câmera, coice de visão, parada no golpe, câmera lenta, faísca, rastro, anel, rachadura, abafar som, acessibilidade e rede. Valores de referência e regras de sobreposição. Use ao criar ou ajustar qualquer reação a ação do jogador ou impacto.
---

# Sensação de jogo

Já temos, feitos sob medida (reaproveite, não duplique):
- `PlayerCamera.shake` (soma até 1, decai) e `PlayerCamera.kick` (abre o fov e volta) em `features/player/player_camera.gd`.
- `Destruction.shake_cameras` (tremor atrasado pela distância).
- Parada no golpe do estrondo cheio (`SpellCaster.HIT_STOP_*`, guarda o `Engine.time_scale` anterior).
- `BodySway`, `BodyAccents`, `CastTension`, `HandCharge`, `ScorchMark`, `BlastDebris`.

Valores de referência adaptados do addon Juicee (Kelpekk/Juicee, MIT), que segue o FEEL do Unity. O addon **não** é instalado: tem atualizador que baixa da internet, efeitos quase todos 2D e iria brigar com os nossos sistemas.

## Regras de sobreposição (onde nascem os bugs)
- Dois tremores ao mesmo tempo aparecem os dois e a câmera volta para onde estava antes do primeiro, não para onde o primeiro deixou. Somar intensidade com teto; offset final = base + soma.
- Duas paradas de golpe seguidas não podem deixar `Engine.time_scale` preso. Guarde o valor de antes uma vez só; quem chega durante a parada estende, não regrava.
- Cancelar um efeito no meio (troca de cena, morte, menu) devolve tudo o que ele mudou: volume abaixado, filtro de som, fov, camada de tela.
- Nó liberado no meio do efeito: soltar sem erro (`is_instance_valid`).
- Tween e efeito por laço na mesma propriedade: o tween ganha e o laço some calado. Nunca os dois na mesma propriedade.
- Tempo de efeito durante parada e câmera lenta: contar em segundos reais (`Time.get_ticks_usec`, `create_timer(..., true, false, true)`), senão o efeito congela junto.

## Ficha por ação (antes de implementar)
Para cada ação do jogador, anotar:

| Campo | Decisão |
|---|---|
| Gatilho | evento **confirmado** (acertou, quebrou, pousou), quem causou, quem recebeu. Golpe saindo não é acerto: tremor e parada só no acerto |
| Sinais | animação, som, efeito, interface; tem de ler mesmo com movimento reduzido |
| Movimento | deslocamento em metros, fov em graus, duração em segundos, teto |
| Repetição | o que acontece se dispara 5× seguidas: soma com teto, substitui ou ignora; limite por segundo |
| Câmera | alvo, distância, fov, troca de plano, quem manda na câmera |
| Limpeza | pausa, perder o foco da janela, morrer, trocar de cena |
| Prova | teste headless + gravação olhada |

## Câmera 3D
- **Um só dono escreve a câmera**: pose-base + deslocamentos passageiros somados no fim. Nunca devolver o tremor do quadro anterior para a pose-base.
- Mira e acerto usam a pose-base, nunca a imagem tremendo (o `aim_point` já faz assim; manter).
- Seguir com amortecimento por tempo: `1 - exp(-resposta * delta)`, igual em 30, 60 e 120 qps. Corte seco ao renascer ou teleportar.
- Colisão da câmera: um raio só no meio não garante que o volume da câmera passa; testar quinas, teto, rampa e o plano próximo cortando parede.
- Pausar ou desligar efeitos zera os deslocamentos **na hora**; só parar de atualizar congela o tremor e o fov no meio.
- Luta com chefe ou bicho grande: enquadrar os dois corpos inteiros, com arma e altura do pulo, não só o caminho no chão; ângulos no mesmo lado da linha de ação; depois de um lance, voltar a um plano estável de jogo. A câmera do lance nunca rouba o controle do movimento nem da mira.
- Tremor sozinho não é sensação de golpe: coice, animação, efeito no contato, sinal de dano e som juntos.
- **Tremor em 3D é rotação, não deslocamento.** Câmera escorregando lê mal. Referência: 1,6° de guinada e arfagem + 0,9° de rolagem, deslocamento só 0,06 m, 15 Hz, ~0,3 s, ruído suave em vez de aleatório.
  - O nosso `shake` hoje só desloca (`h_offset`/`v_offset`). Migrar para rotação é ganho direto.
- Tremor com direção: a câmera é chutada para longe do impacto e volta, com ruído de lado por cima. Golpe que acerta, explosão de lado. Rolagem leve só no golpe grande.
- Coice de fov: +10° em 0,4 s com saída que passa do ponto (Back/Elastic), ou −° para fechar em foco. O nosso `kick` já faz a abertura.
- Barras de cinema: 10% em cima e embaixo ≈ 2,2:1; 12% ≈ 2,35:1. Entram em 0,3 s.

## Tempo
| Efeito | Valor | Quando |
|---|---|---|
| Parada no golpe | 0,05–0,15 s (0,08 padrão), escala 0–0,05 | golpe corpo a corpo que acerta |
| Parada com atraso | 20–40 ms depois do contato | vende o acerto como nos jogos de luta: o golpe chega, depois o tempo para |
| Retorno suave | 0,05–0,15 s de rampa de volta | golpe pesado "recuperando" em vez de corte seco |
| Quadro congelado + clarão | 0,06 s em escala 0, clarão branco que some em 0,08 s depois | golpe final, ativação de golpe especial |
| Gaguejo | 5 congelamentos de 30 ms com 30 ms de intervalo, cada um mais curto | rajada de golpes, surto de energia |
| Câmera lenta | escala 0,2, entra em 0,15 s, segura 0,4 s, sai em 0,3 s (seno) | momento dramático; abaixar o tom do som junto |
- Parada é processo inteiro (`Engine.time_scale`): em rede cada máquina para a sua. Em tela dividida pararia todas; não usamos tela dividida.

## No mundo (adaptar para 3D: partículas, decal, malha)
- Faísca de acerto: ~10 riscos num cone de ±24° na direção do golpe, 0,25 s de vida, com gravidade, esfriando para laranja. Riscos alinhados ao voo, não pontos.
- Arco do golpe: meia-lua de ~140°, afinando nas pontas, dura ~0,26 s, varre +55° enquanto vive e cresce 15% sumindo. Eco fraco atrás = golpe duplo.
- Anel de impacto: começa na metade do raio e cresce 2,4×, 8 pontas com 35% de variação no comprimento (parece desenhado à mão), 0,45 s. Para crítico, defesa perfeita, pouso pesado, explosão pequena.
- Rachadura no chão: 5 rachas tortas (zigue-zague 0,4) saindo do ponto, afinando na ponta, em leque de 90° para longe da face do impacto quando o golpe tem direção. Aparece de uma vez, segura e some em 0,5 s. Pouso pesado e pancada de chefe.
- Imagem-fantasma (rastro): uma cópia a cada 0,04 s durante a arrancada, cada uma some em 0,35 s, tom frio translúcido. Na energia, cor quente esfriando. Em 3D: cópia da malha com a pose congelada e material translúcido.
- Distorção de onda de choque na tela: anel de 0,04 da altura, força 0,025, 0,5 s, 1–3 ondas cada uma mais fraca.
- Linhas de velocidade: área livre de 35% no centro, branco = velocidade, preto = choque. Arrancada, turbo da Mula.
- Desfoque radial: 0,02 sutil, 0,06 forte, 8 amostras, 0,4 s.
- Achatamento no pouso: 40% no pico (140% largo / 60% alto), 0,35 s, volta passando do ponto (estica antes de assentar).

## Efeitos visuais (magia, fogo, fumaça, poeira)
- Conferir primeiro em **tons de cinza**: silhueta, densidade e ritmo; cor depois. Print parado não prova cadência: gravar e ver em movimento.
- Julgar na distância da câmera do jogo, não de perto no editor.
- Efeito estilizado em camadas com papel fixo: corpo (forma principal, valores em 3–4 degraus), véu (mancha que flui devagar, distorcida) e gotas/faíscas/estilhaços; cor por paleta de 2–3 tons.
- Fumaça translúcida em mistura alfa; miolo de fogo em aditivo/emissivo. Nunca esfera brilhando no lugar de fumaça ou fogo.
- Efeito de uma vez se limpa sozinho; efeito em laço para quando mandar.
- Campo denso (muito fogo, muita poeira) = um sistema feito para isso, não dezenas de cópias do efeito inteiro.
- Efeito preso ao corpo (mão em chamas): prender no osso e conferir unidade e deslocamento antes de ajustar.
- **Pose de magia com braço esticado reto** = alvo da mão fora do alcance: o `reach()` de `tools_src/build_combat_animations.py` é no espaço do personagem, e o tronco girado leva o ombro junto (no corte segurado, o ombro direito vai ~0,28 m para trás). Medir ombro e alvo no Blender antes de mexer (distância < ~0,8 × braço); teste: `test_the_held_cleave_keeps_both_arms_bent_and_the_face_clear`.

## Carga longa (magia que se segura por muitos segundos)
Modelo no jogo: `ExplosionSpell` + `ChargeCircles` (12 círculos em 22 s), relógio único que quem desenha, dá energia e compõe o som seguem.
- **Em degraus, não em rampa.** Cada degrau fecha com som, clarão de 0,6 s e mais força; o meio do degrau não conta. Quem joga sabe sempre o que ganhou.
- **O som do degrau cresce em peso, não só em nota, e o último conclui.** O mesmo sino subindo meio tom não dizia que a carga encheu. Cada degrau tem o seu arquivo (nota de uma escala + oitava de baixo, tambor e coro crescendo); o penúltimo para na nota que pede resolução e o último é o acorde inteiro com baque duplo, mais todos os círculos acesos e coice. O zumbido da carga abaixa em cada um (−5 a −12 dB, `ExplosionSpell.duck_at`), senão engole os últimos.
- **Cada degrau significa algo**: uma força da física, desenho e cor próprios, reutilizável por outra magia (`MagicCircles`).
- Soltar antes do primeiro degrau apaga a magia; o último é o máximo e se segura à vontade.
- **A mira trava no meio da carga** (5º círculo, ~10 s) com os círculos já fechados acendendo juntos, coice leve de câmera e sino grave (decal no chão não serve: o clarão gruda nas copas). Dá peso à decisão e deixa a máquina adiantar as contas do resto (skill `performance`).
- **Mirar longe é de cima** (`AimDrone`): a vista sai do ombro e voa em diagonal sobre o alvo, o mouse e as teclas de andar levam o alvo por todo o alcance, um anel mostra o tamanho da magia e outro, de outra cor, até onde ela vai, e uma barra conta o tempo até travar. Pela câmera do ombro o chão do alvo some no plano e do alto do morro. Na volta a vista sobe acima do capim e já olha para o alvo; o som fica nos ouvidos do corpo. Emissão de `Decal` ignora o alfa: fora do anel tem de ser preto.
- O alvo anda em passos, parado quase o degrau inteiro: andando sem parar cansa a vista e joga a previsão fora.
- O mundo responde junto: som, clima e cor sobem com a carga.

## Animação com peso
- Pouso e contato com o chão amortecem (joelho dobra e volta); corpo pairando no ar balança um pouco para cima e para baixo.
- Soco e golpe de força: rápido e explosivo, o tronco gira junto com o membro que bate.
- Voo: mergulhando, corpo paralelo ao chão; pairando, de frente e em pé (vale para a Mula voando).
- Disparo com recuo leva o tremor do recuo.
- Membro longo que sobe em espiral: desenhar primeiro o caminho para a linha do movimento sair lisa.

## Física
- Empurrão do golpe: impulso na direção do acerto + um pouco para cima (sai do chão em vez de deslizar) + giro aleatório (tomba). Zerar a velocidade antes quando a distância tem de ser sempre igual.
- Empurrão de explosão: força cai do centro até a borda (quadrático = centro mais forte, borda macia), corpos que só encostam na borda levam empurrão fraco, com lift e giro.
- Em rede: só quem tem autoridade sobre o corpo aplica o impulso; a replicação leva o resultado. Dois clientes aplicando = dessincronia.

## Som
- "Som chocho": medir por faixa antes de aumentar o volume. O estrondo cheio estava no teto, mas quase só abaixo de 200 Hz (800–2500 Hz a −40 dB no primeiro segundo); estalo, trovão e fogo rasgando no médio (−24 dB) resolveram com o mesmo pico. Conferir também o volume que o jogador usa no menu.
- Abafar no acerto pesado: passa-baixas a ~500 Hz ("atrás da parede"), entra rápido (15% do tempo) e abre devagar (35%), ~0,6 s. Combina com a parada no golpe.
- Abaixar a música: −15 dB perceptível, −30 quase some; desce em 0,15 s, segura, volta em 0,5 s. Usar no estrondo cheio e em fala.
- Câmera lenta: baixar o tom do barramento junto, senão a música corre por cima.
- Vibração do controle: motor forte = baque, fraco = zumbido; vibrações simultâneas somam; terminar com fade em vez de cortar.

## Acessibilidade (ainda não temos; fazer quando mexer no menu)
- Interruptores separados: sem tremor (tremor, coice, rolagem, distorção), sem clarão (clarão, estrobo, piscar), sem aberração cromática, sem vibração.
- Movimento reduzido = efeitos a 25% da força, mesma duração (o jogo continua vivo).
- Partículas em níveis (alto, baixo) para máquina fraca.
- Clarão e estrobo são risco para quem tem epilepsia fotossensível: nunca pisca rápido e cheio sem o interruptor.
- Salvar como Dictionary no `settings.cfg`; valor estranho volta ao padrão sem travar o carregamento.

## Interface
- HUD de RPG de ação com câmera atrás: centro da tela livre; vida/itens embaixo à esquerda; magias embaixo à direita; barra do inimigo/chefe só durante o encontro.
- Efeito de tela que distorce (distorção, desfoque, aberração) torna número ilegível: HUD que precisa ser lido fica numa `CanvasLayer` acima dos efeitos que deslocam pixel. Tingir, vinheta e grade de cor só mudam a cor e podem ficar por cima.
- Número de dano e texto flutuante: sobem, espalham um pouco e somem; crítico maior e de outra cor.

## Rede
Tremor, clarão, parada, partículas e som são cosméticos e locais. O servidor manda o **evento** (`Impact`, acerto); cada máquina dispara seus efeitos. Tremor só na câmera de quem levou ou deu o golpe; clarão e número de dano todos veem.
- Efeito visual é retorno, nunca a detecção do acerto: o acerto vem do `Impact`/física, o efeito só mostra.
- Faísca e poeira de impacto alinhadas à normal da superfície atingida.

## Conferência
- Comparar antes e depois com a mesma cena, câmera e sequência de ações; mudar uma coisa por vez.
- Testar: acerto × erro, repetição/sobreposição, volta à pose-base, 30/60/120 qps, pausa no meio do efeito, efeitos desligados, movimento reduzido trocado com o jogo rodando.
- Gravar o momento (`record.sh` a 60 qps) e olhar quadro a quadro: antecipação, acerto, parada, assentada.
- Disparar o mesmo efeito 5× seguidas rápido: câmera, fov, `time_scale` e volume voltam exatamente ao normal.
- Pouco é mais: um golpe comum leva 2–3 camadas (faísca + tremor curto + som); só o golpe grande leva tudo.
