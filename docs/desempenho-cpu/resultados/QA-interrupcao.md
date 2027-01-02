# Controle do teste de interrupção de cura
O teste anterior às vezes atribuía à canalização o tempo de uma ofensiva já em andamento. Na base, de 60 sementes reprodutíveis, 11 e 29 iniciaram orb_fan antes da hora de retomar; a cura começou nos ticks 560 e 549 e ainda estava em curso na verificação antiga. A distância do aliado continuou em 4 m. Sem relação com o custo de CPU e **nenhuma alteração de runtime, arte, atributos ou IA das armaduras**.

O caso que mede a interrupção desabilita somente ataques concorrentes no setup. Foram mantidos os assertivos, o prazo da cura, o dano e o paciente. Em separado, dois testes com ofensiva habilitada e as sementes acima verificam a espera antes de 9 s, a não interrupção da ofensiva já iniciada, a retomada no primeiro tick livre e 25% de vida depois de 1,6 s. O aliado menos ferido não recebe a cura.

GUT: 13/13, 1.551 asserções. Controles negativos locais: interromper à força a ofensiva reprova; remover o paciente reprova. Na bateria isolada, 60/60 com o paciente e 0/60 sem ele. O novo teste não é teste de FPS.
