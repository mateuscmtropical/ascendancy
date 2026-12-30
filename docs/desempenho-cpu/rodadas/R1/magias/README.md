# R1 — magias e destruição acumulada: o que se mediu

## Quatro replays no jogo: não são quatro microbenchmarks

O Godot 4.7.2 abriu o Hub real. Cada processo carregou, soltou e acertou com o corte, com a bola rasante e com duas explosões cheias no mesmo ponto. Conferimos os sinais de impacto emitidos pelas magias, não só que o botão foi chamado. A primeira explosão chegou a Y=16,99101 m; a segunda chegou às mesmas coordenadas X/Z, a Y=−7,453574 m: **24,445 m de terreno removido**. Ao final havia uma única cratera, não duas coincidentes. Seis segundos simulados depois, não havia trabalho nessa fila em nenhuma das quatro passagens. A chamada final de verificação não mede o instante exato em que a colisão convergiu.

A primeira explosão no mundo inteiro registrou **12,02 e 11,73 ms CPU/quadro na referência**, e **11,44 e 11,40 ms na R1**. P99 de parede: 19,83 e 23,01 ms contra 18,97 e 20,65 ms. Tais números são descritivos: os censos de criaturas eram diferentes entre os processos, e a bola rasante não atingiu ponto idêntico em todas as quatro passagens. Não atribuir o delta às otimizações. [Todas as etapas, picos e atrasos](magias-quadros.tsv), [eventos da magia, instantes de impacto, coordenadas e energia](magias-eventos.tsv).

## Mesmo terreno, mesmos incêndios

Outro replay usou as classes de produção de streaming (`WildsStreamer`), cicatrizes, colisão, deformação e fogo, em 49 chunks carregados, sem o restante da população do Hub. No controle inicial o fogo de cada grade escolhia a própria semente, como na campanha. Em duas das cinco etapas isso mudou a máscara e o número de células **entre duas execuções da mesma revisão**, ainda que alturas, colisões e plantas continuassem idênticas. Guardamos [dados brutos](explosoes-naturais-bruto.tsv) e não atribuimos ganho a esses pares.

No segundo bloco todos os `FireGrid` receberam a mesma `random_seed` pela opção de teste/rede que já existe na classe. Quatro inicializações em ordem A-B-B-A, mesma geometria e mesmos comandos. Em **todas as cinco etapas**, nas quatro execuções, foram idênticos byte a byte: **alturas do desenho, grade física, máscara de queimado, estado/tempo restante por célula de fogo, quantidade das plantas e seus deslocamentos/ocultações**.

|Carga de destruição|Tempo até trabalho concluído, antes → depois (ms de parede)|CPU de todas as threads, antes → depois (ms)|
|---|---:|---:|
|Primeira explosão, na borda|82,31 → 67,65|90 → 70|
|Bola de fogo em terreno já danificado|4,36 → 4,16|5 → 5|
|Segunda explosão sobreposta|85,26 → 69,78|105 → 75|
|Rastro atravessando as duas bordas|6,90 → 5,80|15 → 10|
|Frente de explosão larga (136 m)|419,14 → 375,23|705 → 595|

São médias de **duas sessões por revisão**, não garantias de FPS. Nesta tabela o relógio abrange pedido, processamento da fila até sua conclusão e a atualização explícita de 1 s do fogo (tempo de simulação), **não** a carga do jogo inteiro. CPU lida em ticks de 10 ms: em lotes curtos, 5 ms é a média de duas leituras quantizadas. O primeiro envio isolado não melhorou em todos os cenários. Não ocultamos isso, nem os resultados diferentes do primeiro bloco aleatório. [Tempos separados por fase e hashes](explosoes-fixas-bruto.tsv) · [resumo](explosoes-fixas-resumo.tsv).

Versões: base da série `6ca11d9d`; replays completos do Hub e bloco natural contra `d8416750`; segundo bloco contra `5737280d` (entre os dois candidatos mudou apenas o ciclo de vida do cache de ícones e os respectivos testes, não instanciados no replay de terreno). Os dados deste diretório são provas técnicas de CPU. O replay completo não monitora o ponto 3D em cada quadro para provar convergência visual geral. Não mede VRAM nem os FPS de uma GPU real.
