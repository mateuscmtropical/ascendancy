# R2: mundo, geração e destruição

A/B: R1 final `91d8a35e` contra os candidatos R2, Godot 4.7.2 oficial, cinco CPUs internas (4–8), sem GPU/Kaggle. Um processo por vez, A–B–B–A, quatro diretórios de usuário. [Revisão dos quinze domínios](revisao.tsv).

|Carga|Unidade|R1|R2 ou protótipo|Δ tempo|Estado igual?|
|---|---|---:|---:|---:|:---:|
|A06 60 frentes|ms/lote|45,26|15,564|-65,61%|sim|
|A06 primeiro_impacto_borda|ms/parede|192,701|112,924|-41,4%|sim|
|A06 primeiro_impacto_borda|ms de CPU total|205,0|115,0|-43,9%|sim|
|A06 bola_de_fogo_sobre_dano|ms/parede|8,835|8,499|-3,8%|sim|
|A06 bola_de_fogo_sobre_dano|ms de CPU total|10,0|10,0|0,0%|sim|
|A06 explosao_sobreposta|ms/parede|130,195|124,689|-4,23%|sim|
|A06 explosao_sobreposta|ms de CPU total|170,0|150,0|-11,76%|sim|
|A06 fronteira_dois_eixos|ms/parede|10,213|10,668|4,45%|sim|
|A06 fronteira_dois_eixos|ms de CPU total|10,0|10,0|0,0%|sim|
|A06 explosao_larga_frente|ms/parede|704,803|669,875|-4,96%|sim|
|A06 explosao_larga_frente|ms de CPU total|1070,0|930,0|-13,08%|sim|
|A24 horizonte (rejeitado) padrão 0|ms/50 mil chamadas|25,485|25,145|-1,33%|sim|
|A24 horizonte (rejeitado) padrão 1|ms/50 mil chamadas|27,461|33,361|21,49%|sim|
|A24 horizonte (rejeitado) padrão 2|ms/50 mil chamadas|31,017|34,871|12,42%|sim|
|A17 avaliação de acostamentos|ms/2900 rotas|57,197|49,79|-12,95%|sim|

- **Fogo:** `features/destruction/fire_front_plan.gd` percorre apenas os lados que realmente cruzam a grade; preserva o número de ordem original e sentinela. Em 60 casos, o SHA-256 das 18.370 posições continua `55aa31de181d7fc838a8fbec46f1755cce7eb3e99a3aa8c7bd3b9c612e61b286`. Resultado de 45,260→15,564 ms é mediana de 12 lotes por versão neste bloco, não comparação entre máquinas nem tempo total de uma magia. Controles anteriores não substituem a sua própria base R1 neste bloco.
- **Impactos sucessivos:** média de duas sessões por lado por cenário. A primeira explosão variou na própria R1 de 130,102 a 255,299 ms, na R2 de 102,939 a 122,910 ms; não interpretar o −41,4% desta amostra como garantia. O rastro cruzando ambas as bordas sofreu +4,45% no tempo de parede e a CPU quantizada ficou em 10→10 ms. Em todos os replays: 49 chunks e mesmos bytes de alturas, collider, queimado/tempo de células e plantas. Mesma quantidade de células ardendo. Resolução de CPU: 10 ms/processo.
- **Estradas:** `features/road/road_ground.gd` reutiliza os mesmos vetores do anel; custo médio ou ordem dos callbacks não foi reduzido por retirar sondas. 2.900 posições × is_good/clear_spot por lote; quatro processos repetiram 58.002 callbacks e os mesmos resultados. Na primeira amostra de cada processo, 178.913 valores da trilha de chamadas foram incluídos no hash `d96ffc51a17b4accf730eb47eabcfdbf142c38a2e4635ff71b0828c4a03643f0`. O tempo dessa amostra instrumentada não entra na mediana de 14 lotes por versão. O custo dos callbacks é controlado (não o tempo total do tráfego do mundo).
- **Horizonte rejeitado:** evitar reenvios exatos de centro e raio produziu os mesmos uniformes de shader, mas a CPU piorou +21,49% com o foco em movimento e +12,42% variando também o raio. O código de produção do horizonte voltou byte a byte à R1. Não atribuir ganho desta tentativa ao PR.
- Nenhuma dessas provas mede FPS final, tempo da GPU ou VRAM. [Amostras completas e assinaturas](amostras.json.gz) · [tabela TSV](tempos.tsv).
