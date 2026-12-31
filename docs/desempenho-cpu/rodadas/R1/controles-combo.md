# Controle do combo e do único teste vermelho a 60 Hz

Na [integral com limite real de 60 Hz](../estado/R1-GUT-60-reais.json), as 474 suítes terminaram: **3.491/3.492**, 207.714/207.715 asserções. Zero erros de script, 55 avisos do GUT, 58 usos obsoletos, 2.358 nós órfãos. O teste de recuo da cabeça e o da carga de explosão passaram. O teste `test_the_feet_do_not_slide_under_a_combo_on_the_run` mediu 7 amostras de pé plantado, e exige **mais de dez**. Não alteramos esse mínimo, o limite de 3 cm, o combo, a cadência de física ou a animação.

O teste mede a distância das pontas dos pés **entre callbacks do esqueleto** após a pose final do quadro, começando oito ticks de física depois do pedido de combo. Não mede uma vez a cada tick da física: a cadência da apresentação também conta. As duas versões foram executadas separadamente no mesmo equipamento, mesma entrada, com a janela original e um único print das contagens.

| Limite de render do Godot headless | R0: pares plantados / poses observadas | R1: pares plantados / poses observadas | Resultado do teste original |
|---|---|---|---|
| 60 Hz | 7 / 8 | 7 / 8 | ambos falham só por amostra insuficiente |
| 120 Hz | 14 / 15 | 14 / 15 | ambos passam |
| relógio real sem limite explícito | 17 / 18 | 17 / 18 | ambos passam |

Controle negativo adicional: conectar o **mesmo** observador desde antes da primeira solicitação de ataque, para cobrir também a entrada da postura, gera até 7,62 cm de deslocamento na origem e 7,61 cm no candidato a 60 Hz. Em 120 Hz: 6,54 / 6,57 cm; sem limite, 5,27 / 5,60 cm. Ou seja, **ampliar a janela só para superar dez amostras não seria correção justa**; expõe uma limitação do começo da animação nas duas versões. A janela experimental não substitui a checagem original.

Foi iniciada uma [integral nova e independente em 120 Hz reais](../estado/R1-GUT-120-reais.json), condição que fornece amostras suficientes em ambas as versões **sem mudar o teste**. A física continua em 60 Hz. Não descrever seu resultado como se anulasse as falhas verificadas em outras cadências ou como medição gráfica na GPU.
