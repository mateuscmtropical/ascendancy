# Trailers de referência (escolhidos pelo dono em 2026-12-07)

O trailer "The Contract" (`tools_src/cut_contract_trailer.py`, 12 planos em 93 s) foi reprovado pelo dono
("horrível"). Antes dele não houve comparação com trailer nenhum. O próximo é feito contra estas duas medidas.

| | Planos | Mediana do plano | BPM | Duração |
|---|---|---|---|---|
| ELDEN RING - Official Gameplay Reveal (15 mi views) | 112 | 1,20 s (0-15 s: 2,2; 15-60: 1,9; 60-120: 1,2; 120+: 1,0) | 152 | 179 s |
| Zelda: Tears of the Kingdom - Official Trailer #3 (18 mi views) | 84 | 1,73 s (0-15 s: 1,7; 15-60: 3,4; 60-120: 1,6; 120+: 1,8) | 96 | 234 s |
| Nosso "The Contract" | 12 | ~7 s | 99 | 93 s |

Medido na L4 com PySceneDetect (detect-adaptive, limiar 2,5) e librosa. Os vídeos estão em
`C:\Users\mateu\Downloads\jogo\refs\` (ref1 = Elden Ring, ref2 = Zelda), fora do repositório.

## O que os dois fazem (olhado nas folhas de 1 quadro por segundo)

- Nenhum mostra a interface do jogo (vida, missões, avisos de item).
- Abrem pelo mundo: Zelda com 10 s de céu e nuvens e o nome do jogo só aos ~20 s, sobre ação (queda livre);
  Elden Ring abre no escuro com créditos e uma frase do narrador.
- Uma história contada por narrador (Elden Ring: uma frase por bloco, legendada; Zelda: falas dos personagens).
- Muitos lugares e inimigos diferentes; cada plano mostra uma coisa nova.
- Rostos de perto (heroína, aliados, vilão) intercalados com vistas largas.
- Câmera de cinema: baixa, de lado, de frente, aérea; não só atrás do ombro.
- Os cortes aceleram até o clímax (Elden Ring cai de 2,2 s para 1,0 s por plano).
- Magias e golpes grandes como picos do ritmo, não como fundo de metade do vídeo.
- Fecha com logo e data (Elden Ring: logo + frase curta; Zelda: logo + data + um plano calmo depois).

## Para o próximo trailer

- Planos de 1 a 2 s no miolo, até ~1 s no clímax; abertura mais longa (2-3 s).
- Esconder o HUD (`Hub.show_scenery` / camadas de CanvasLayer) nas tomadas.
- Narração da Fish (voz "Movie Trailer Voice", amostra para o dono antes do render inteiro).
- Lista de tomadas com variedade: vila, campo, serra, noite, cada bicho, cada magia, rostos.
- Câmera: regra do dono vale primeiro (atrás dela, vendo o que ela vê; nada de lado/frente quando o assunto é
  o lugar). As referências usam rostos de perto e ângulos de cinema: perguntar ao dono antes de usar.
