# Pesquisa: combate de espada fluido (Elden Ring, Zelda TotK, game feel)

Pedido do dono: "o combate com espada é muito travado e de curto alcance; fisicamente certo, mas
não é divertido". Ponto aberto antigo: em Elden Ring o ataque avança ~1 m, o nosso fica parado.

## Limites desta pesquisa (leia antes dos números)

A sessão rodou na nuvem com rede restrita: só a busca web respondeu, e as páginas de wiki e de
artigos (eldenring.wiki.gg, zeldadungeon.net, gamedeveloper.com, ssbwiki.com) não abriram
(`getaddrinfo ENOTFOUND`). Só há trechos de busca. **Nenhuma fonte achada dá o quadro a quadro
da espada reta nem o avanço em metros por golpe.** Por isso:

- o que está abaixo como "fato" tem URL e vem de trecho lido;
- os valores do jogo que não têm fonte são **pontos de partida chutados com critério** e estão
  marcados "ajustar jogando" em `docs/espada_fluida_status.md`. Nenhum foi dado como medido.

## O que as fontes dizem

| Achado | Fonte |
|---|---|
| Em Elden Ring cada ação (incluindo as cadeias de ataque leve) tem root motion lido dos arquivos do jogo; ataque depois de correr, rolar ou recuar entra direto no 2º golpe leve da cadeia. Ou seja: o avanço do golpe é dado da animação, não um número solto. | https://github.com/Funny-Bones/ELDEN-RING-Combat-Rewrite |
| Onde o root motion cai no golpe muda a sensação: quanto mais cedo, mais rápido parece o golpe; o movimento desacelera no fim da parte ativa para entrar no golpe seguinte. | https://www.louislefebvregd.com/rootmotion |
| Rolagem de Elden Ring (30 fps, carga leve/média < 70%): 13 quadros invulneráveis e 8 de recuperação; entre 70% e 99,9%: 12 e 16. | https://eldenring.wiki.gg/wiki/Invincibility_Frames (trecho da busca; guia da comunidade) |
| Bloquear cancela a recuperação de um ataque (léxico de PvP da comunidade). A mesma fonte avisa que a recuperação varia por animação, não há número único. | https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic |
| Patch 1.09 de Elden Ring reduziu a recuperação da espada reta e acelerou o primeiro golpe: a própria FromSoftware encurtou o tempo morto para a espada ficar mais ágil. | https://eldenring.wiki.fextralife.com/Straight+Sword |
| Habilidades como Double Slash avançam em corte cruzado; o golpe seguinte da cadeia leve pode ser puxado direto depois de uma habilidade. | https://eldenring.wiki.gg/wiki/Skill:_Double_Slash |
| Zelda TotK: espada de uma mão é a leve e rápida da série; golpe automático para a frente ("hopback attack" lança Link adiante ao apertar ataque cedo num pulo lateral); Flurry Rush (esquiva perfeita + ataque) dá ~7 golpes de uma mão e desliza o tempo. A esquiva e o ataque se encadeiam. | https://zeldadungeon.net/wiki/Tears_of_the_Kingdom_One-Handed_Weapons, https://zeldawiki.wiki/wiki/Flurry_Rush |
| Cancelamento parcial: a animação pode ser cortada em janelas; um sistema de cancelamento bem feito decide se o jogo parece "travado" ou "crocante". | https://www.gamedeveloper.com/game-platforms/combat-canceled-i-god-of-war-i-action-game-design |
| Hit pause: em muitos jogos ~10 quadros; 2 a 3 quadros de congelamento já aumentam muito o peso percebido. | mesma matéria acima (cita Sirlin); guia de game feel em https://kindatechnical.com/game-development/input-buffering-coyote-time-and-game-feel.html |
| Buffer de entrada: guardar o apertar por alguns quadros; referência secundária de 3 a 10 quadros (50 a 167 ms) em jogo de luta. Jogo de ação costuma aceitar mais. | https://www.ssbwiki.com/Buffering, https://skillselion.com/skills/omer-metin/skills-for-antigravity/combat-design (secundária; conferir) |

## Conclusões que viram código

1. **Avanço é dado da animação.** Sem Blender aqui, o avanço entra por código, como um perfil de
   velocidade em sino sobre a janela do golpe (arranque cedo, freia no acerto), com a distância
   total por golpe numa constante. O sino integra exatamente a distância pedida.
2. **Tempo morto é o inimigo.** O golpe seguinte entra antes (ponto de encadeamento mais cedo) e
   pula parte do armar quando vem encadeado; quem não encadeia pode andar assim que passa o
   ponto de encadeamento (cancelar a recuperação andando).
3. **Cancelar em esquiva e escudo** já valia em qualquer quadro do golpe (`PlayerDodge.start` e
   `set_blocking` chamam `UnarmedFighter.cancel`); agora há teste que trava isso.
4. **Alcance** sobe em duas frentes: o avanço do corpo e o alcance do arco da lâmina.
5. **Peso do acerto** já tem hit-stop de 0,07 s (~4 quadros a 60 fps, dentro de 2 a 10) e tremor;
   não mexi.
