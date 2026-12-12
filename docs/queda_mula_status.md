# Queda pelo mapa depois de apear da mula — status

Ramo `combate/queda-mula` (de `combate/andar1`). Sessão automática, dono ausente.

## Causa achada (uma queda reproduzida)
Chamada (M) com o jogador numa encosta, a mula pousava **na altura dos pés de quem chamou**, 1,8 m
ao lado. Morro acima, isso a enterrava no chão (até ~1,7 m na encosta a sudoeste da vila).
Montar **teleportava** o corpo para os pés dela: a cápsula ficava embaixo do `HeightMapShape3D`
do pedaço e caía por baixo do mapa. Montado não há resgate (`FallRescue` só vale a pé); ao apear,
a queda seguia (o resgate de 8 s devolve ao chão, mas a queda existe).
Reproduzido na praça de verdade com o chão do `WildsStreamer` (`tests/repro`, cena `hub.tscn`):
6 chamadas numa encosta, a 6ª enterrou a mula 1,66 m e o jogador caiu 20 m abaixo do chão.
Não sei se é exatamente a queda que o dono viu (ele contou "montei, andei, apeei e caí"); é a
única que apareceu em toda a busca abaixo.

## Correção (caminho comum, não por chamador)
- `MountRider.start`: o corpo vai até a mula com `move_and_collide` (varre com a colisão) em vez de
  teleporte; a mula passa a ir onde o corpo está. Mula enterrada ou dentro de parede não leva mais
  o corpo junto.
- `MulaMount.summon_to`: o pouso é o chão achado por um raio de `SUMMON_GROUND_REACH` (4 m) acima
  do lado do pouso para baixo (sem chão, fica como antes). `_descend_to_ground` usa o mesmo raio.
- Testes `tests/unit/test_mula_mount_terrain.gd` (chão real do mundo gerado, semente da praça):
  cada um falha sem a sua correção (conferido desfazendo uma de cada vez).

## O que foi tentado sem queda (código antigo e novo)
Roteiro `tests/repro/test_mula_ride_repro.gd` (lento, roda à mão):
- 18 galopes a partir do pasto da fazenda, para 6 rumos, metade com turbo, apeando em movimento
  em subida, descida e topo de morro (até y 37 m): sem queda.
- 6 apeadas no ar: depois de um pulo e voando (dois toques no pulo): todas pousaram no chão.
- 6 apeadas logo depois de cruzar a divisa de um pedaço, com turbo: sem queda.
- 44 apeadas com o lado da descida encostado em parede da vila (7 rumos) e em troncos do mundo
  gerado, 4 montar/apear seguidos em cada: sem queda (o passo de lado para na parede).
- A cada quadro de física, vigia se o corpo passou para baixo do chão do pedaço: no máximo 1,4 m
  só na encosta da mula enterrada (código antigo).

## Observações (não mexi)
- Nos testes da encosta, lobos às vezes matam o jogador e o `PlayerCombat` o renasce no começo da
  praça. Morrendo **montado**, ele renasce ainda montado e a mula vai junto para o começo.
- A mula pousada pela chamada ainda pode ficar em cima de um telhado/marquise baixo (raio de 4 m);
  montar não leva mais o corpo para lá, então não derruba.

## Conferido com a correção
- Roteiro inteiro de novo com o código novo: 5 testes, 80 apeadas, todas no chão em 1 s; o corpo
  passou no máximo 0,16 m abaixo do chão do pedaço em algum quadro (galope em morro).
- `test_mula_mount.gd` (13) e `test_fall_rescue.gd` (3) passam. Suíte inteira não rodada (cota).

## PR
Rascunho #166 `combate/queda-mula -> combate/andar1`.
