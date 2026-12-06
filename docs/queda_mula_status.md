# Queda pelo mapa depois de apear da mula — status

Ramo `combate/queda-mula` (de `combate/andar1`). Sessão automática, dono ausente.

## Feito até agora
- Godot 4.7.2 Linux baixado na nuvem, `--import` rodando.
- Roteiro de reprodução `tests/unit/test_mula_ride_repro.gd`: praça de verdade (`hub.tscn`),
  chama a mula, monta, galopa (com e sem turbo) para vários lados, pula, voa, cruza divisa de
  pedaço e apeia; confere em 1 s `is_on_floor` e a altura contra `WildsStreamer.height_at` e um
  raio para baixo; vigia a cada quadro de física se o corpo passou para baixo do chão do pedaço.

## Causa
Ainda não sei.
