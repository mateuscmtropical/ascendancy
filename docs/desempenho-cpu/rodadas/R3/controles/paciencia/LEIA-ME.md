# Paciência da assassina: separação entre desistir de contornar e preparar dano

A integral R3 com os três testes corrigidos detectou 11,633 s até o primeiro `is_winding_up()` em `test_the_assassin_tires_of_waiting_for_a_back_it_never_sees` (esperava de 5 a 8 s). A semente dessa execução não foi registrada. O arquivo do teste, a IA de criatura e o repertório da assassina são idênticos na R2 e na R3. A investigação aqui é observacional; não altera IA, animações, atributos, ataques nem o teste.

Godot 4.7.2, CPU interna, física de 60 Hz, áudio Dummy. Repetimos o preparo real do teste em duas cópias de QA com as sementes 0 a 159, fixadas antes de `_ready`. O alvo gira para encarar a criatura a cada tique, como no teste. A sonda observa a paciência, a entrada no avanço, a ação escolhida pelo repertório e a preparação de dano. O tempo é simulado; não é custo de CPU nem FPS.

| Ensaio | R2 | R3 |
|---|---:|---:|
| Sementes sem acesso às costas | 160/160 | 160/160 |
| Primeira ação após expirar a paciência | tique 301 em 160/160 | tique 301 em 160/160 |
| Primeiro preparo de dano em 5 a 8 s | 159/160 | 159/160 |
| Primeira ação `slip_away` (esquiva sem dano) | 7/160 | 7/160 |

* Semente 0: golpe `heart_seeker` no tique 301, 5,017 s.
* Semente 64: esquiva no tique 301 e ataque encadeado `dash_stab` no 327 (5,450 s).
* Semente 76: esquiva no tique 301, fim sem golpe no 323, primeira preparação `twin_stab` no 696 (11,600 s). Não se afirma que a integral sorteou essa semente específica.
* As 160 sequências (ações, tiques e preparos) coincidiram em ambas as versões. Logo, há um caso reprodutível em que o cronômetro do teste inclui a esquiva e a volta seguinte, não só o fim da espera. A falha permanece registrada; não se atribui regressão de gameplay a R3 por esse resultado.

[160 sementes R2 × R3](160-sementes.tsv). A sonda e a cena de QA estão ao lado em formato texto, para não importar scripts no jogo.
