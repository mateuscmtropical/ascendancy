# Contraprova R2-B: ordem explícita de rejeitar toda regressão de processamento

R1/B: o TSV e o manifesto de R1 foram auditados. Todos os custos medianos maiores são variantes **rejeitadas** (água silenciosa/mista, máscara max8 original de caso denso/contraste e movimento misto/giro contínuo). Os seus arquivos foram preservados na versão anterior. Todos os caminhos aceitos na R1/B tiveram redução em suas cargas. O sinal de piora global de mata do primeiro passe anterior à série já foi investigado com controle de formação, iniciativa e alternância de quatro rotinas mais bit placebo; ver [decisão da mata](../../resultados/mata-atribuicao/DECISAO-MATA.md). Não foi causalmente atribuído à revisão; os estados dos controles não equivalentes divergiram, e os medidos com mesmas rotinas alternadas no mesmo processo deram +0,10%, incluindo zero no intervalo. Nenhum ganho de FPS é atribuído a esse controle.

Na R2/B, o ABBA inicialmente publicado encontrou 2,0% a mais na previsão de explosão completa, 17,9% a mais na lista vazia (só 0,129 ms no lote de 210 consultas) e desacordo nos pares com 45 alvos próximos. Não se presume que números menores ou maiores isolados sejam causalidade.

**Decisão.** Repetimos cargas mais longas com o mesmo processo Godot, mesmas criaturas/traçados e mesmos estados. A=equipado com algoritmos R1; B=primeiro protótipo R2; C=alternativa da cápsula e rastreador. 12 exposições alternadas A/B/C (quatro por variante, ordem ABCCBACABBAC), 8 para a previsão A/B. Segundo processo A0 repete **as mesmas implementações R1** sob rótulos diferentes com os mesmos estados/ordem, como placebo. Não roda lado a lado com outras medições. Afinidade 4–8; Godot 4.7.2 safe/Dummy/headless. Assinaturas de cada grupo idênticas nos dois controles.

| Operação (ms/lote, mediana) | A/base | B/primeiro R2 | C/alternativa | Placebo A0 (B/A, C/A) | R2 selecionada |
|---|---:|---:|---:|---:|---|
| 50 mil refresh, sem missão | 180,618 | 166,445 | 177,124 | -6,0% / +2,2% | B, -7,8% |
| 100 refresh, 1 missão | 24,669 | 3,451 | 3,180 | +0,2% / -2,9% | B, -86,0% |
| 100 refresh, 5 missões | 78,006 | 3,331 | 3,511 | +4,2% / +8,6% | B, -95,7% |
| 100 refresh, 13 missões | 225,528 | 8,207 | 9,041 | +6,9% / +4,5% | B, -96,4% |
| 150 mil watch completos | 325,459 | 268,913 | – | -2,7% | B, -17,4% |
| 4 mil voos, sem alvos | 19,467 | 15,283 | 15,533 | -3,6% / +2,0% | C, -20,2% |
| 4 mil voos, 45 alvos espalhados | 343,363 | 254,583 | 247,716 | +0,6% / -3,0% | C, -27,9% |
| 4 mil voos, 45 alvos próximos | 410,394 | 397,999 | 387,324 | -4,6% / +1,0% | C, -5,6% |
| 40 mil point_toward (corpo de melee) | 57,315 | 57,384 | 56,891 | -2,8% / -0,8% | C, -0,7% |

### Escolhas e o que foi restaurado

- **Rastreador:** B continua; em 50 mil chamadas vazias, a diferença de sinal do lote curto não reaparece. O placebo por rótulo chega a −6,0/+2,2% com código idêntico; portanto não declaramos ganho definitivo no vazio. C não mostrou vantagem adicional e foi rejeitado. As listas ativas conservam o benefício robusto.
- **Previsão de explosão:** B continua. No controle longo os quatro blocos mostraram menos tempo num lote de 150 mil chamadas de `watch`, combinando previsões atual/próxima e repetições da mesma mira. O placebo −2,7% é menor que o efeito de −17,4%; mantido. O ensaio inicial +2,0% fica no histórico, não escondido.
- **Cápsulas:** C entra na revisão final. O pior caso denso não tem ganho seguramente generalizável; o placebo chega a −4,6/+1,0%. O caso esparso e vazio têm redução robusta. **Restauramos literalmente** `creature_shape.gd::_axis` e tudo que segue: o corpo de `point_toward`, separação, desvio de paredes e demais caminhos não envolvidos na varredura de projéteis voltou a ser idêntico a R1, evitando levar uma chamada nova para cada golpe corpo a corpo. Só a varredura de projéteis usa o limite conservador e o cálculo de contato otimizado. SHA da função original e igualdade integral do trecho posterior ao cabeçalho estão no JSON.
- Os resultados não são FPS medido: nenhuma feature removida, nenhuma alteração de materiais, shaders, cadência de IA, física ou configuração da GPU.
- A fonte original deste ensaio é [B2-controle-regressoes.gd.txt](B2-controle-regressoes.gd.txt); copie os corpos de duas revisões e o protótipo C em scripts independentes sem `class_name`, direcionando o `CreatureShape` em cada cópia de `fireball_path` para sua variante de cápsula. No placebo redirecione todos os preloads para A. Dados dos 208 blocos e assinatura de saída em [B2-controle-regressoes.json](B2-controle-regressoes.json).

### Verificação do candidato efetivamente selecionado

Uma nova execução completa da sonda inicial, substituindo somente o arquivo final de cápsulas pela variante C, repetiu **cada assinatura** da base A3: 2.694 acertos em 12 mil casos adicionais (SHA dos pontos/normais/colisores idêntico), mesma seleção dos voos dispersos/próximos, mesma sequência de previsão, mesma geometria das trilhas e estado das missões. O GUT focal dos arquivos `test_fireball_path`, `test_fireball_spell`, `test_explosion_reach` e `test_creature_map`: **30/30, 381 asserts, 12,913 s, zero SCRIPT ERROR**. O GUT registrou 116 órfãos; mensagens de encerramento do Dummy foram preservadas no diagnóstico, não tratadas como falhas de asserção. A integral da revisão completa continua sendo necessária.
