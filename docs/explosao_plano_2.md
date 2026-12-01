# Explosão, rotina 2 de 4: som

Plano (briefing no repo privado de referências, `rotina_2_som.md`):

1. **Subida da carga** (`compose_sounds.py::explosion_charge`): zumbido grave mantido, riser de 3
   vozes 400 Hz → 1,8 kHz em coro, pulsos que aceleram de 2 para 6 por segundo, brilho acima de
   4 kHz no último terço e sub drone crescendo. Volume pela carga sem platô.
2. **Música e ambiente saindo** (`Soundscape`): ouvem `charge_started`/`fizzled` e leem
   `charge_ratio()`; descem até o silêncio na carga cheia (escala pela força), voltam em ~1 s se
   cancelar; depois do estrondo a música de luta volta só após ~5 s, com fade de ~3 s, e o acorde
   entra junto com ela.
3. **Silêncio antes do golpe**: de t = 0,20 a 0,40 s depois de soltar, todos os barramentos mudos
   (rampa de poucos ms), em tempo real; carga menor só abaixa.
4. **Estrondo abafado e apito**: passa-baixa criado em tempo de execução nos barramentos (sem editar
   `default_bus_layout.tres`), abrindo de ~600 Hz até 20 kHz em ~8 s; o estrondo vai por um
   barramento próprio sem filtro; apito de ~5,9 kHz (`explosion_tinnitus`) de 0,3 a ~3 s;
   `explosion_boom_max` com cauda de ronco até ~9 s.
5. Testes GUT para cada curva/janela, medidas com `audioprof.py` contra a referência.
