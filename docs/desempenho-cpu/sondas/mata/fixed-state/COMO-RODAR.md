# Mata: mesma idade + iniciativa determinística (apenas para investigação)

Esta sonda depura variação observada entre processos. **Não substitua rotinas do jogo em seu ramo de trabalho.** Faça dois clones descartáveis, um da base e outro do candidato, já importados e com a mesma versão/arquivos de recursos. Rode `python prepare_fixture.py /caminho/do/clone-descartavel` uma vez em cada clone. O script exige que os dois arquivos de produção cujos IDs são substituídos em QA estejam limpos. Nenhuma alteração diagnóstica dessas é proposta para o runtime.

Execute as instruções de um processo e diretório de usuário fresco de cada vez, como em `../COMO-RODAR.md`, sempre com dois argumentos após `--`:

```
--out=/caminho/para/resultado-unico.json --age-file=/caminho/compartilhado/tick.txt
```

O primeiro processo escolhe uma idade futura comum; reutilize **o mesmo** arquivo de tick em todas as execuções. Para reprodução do lote relatado em particular, o arquivo deve conter o inteiro `20480`. Se qualquer variante já tiver ultrapassado o alvo ao carregar o mundo, invalide **todo** o lote e escolha uma idade maior; não compare idades diferentes. Ordem usada para os processos com a primeira decisão estabilizada: candidato, base, base, candidato.

Exija duas exposições de 480 quadros por processo, cada qual iniciando com os mesmos 45 atores (os moradores adicionais permanecem ativos), 55 alvos no total, chunks e saúde idênticos. Compare também número de decisões, animação/posição de todo ator no fim e o uso de CPU da fase; cada campo `CONTROL census` inclui o valor de `CreatureFeud._look_left` e o estado RNG. Taxas da IA, animação e custos de física não são reduzidos. Os IDs fixos afetam só o caso prescrito nesta cópia. Estes números não medem GPU ou desempenho em RTX. Evite interpretar medianas de vários processos como trajetórias iguais sem verificar os estados finais.
