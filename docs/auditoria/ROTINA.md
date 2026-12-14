# Como trabalha uma rodada de rotina na nuvem (Ascendancy)

O prompt da rodada diz: a frente, o ramo (`RAMO`), o arquivo de bastão (`BASTAO`) e o número da rodada (1, 2 ou 3).
Relatórios em pt-BR; código, commits e nomes em inglês.

## Passo 0 — ramo e bastão
- `git fetch origin && git checkout RAMO && git pull`. Se existir `origin/claude/<RAMO com / trocado por ->` mais novo
  (rodada anterior sem permissão de push no ramo), parta dele.
- Leia `docs/auditoria/BASTAO` (estado, próximo passo, registro das rodadas) e, para cada item da frente, o texto completo
  em `docs/auditoria/2026-12-09_comparacao.md`.
- Se o bastão disser que a frente acabou ou só espera decisão do dono, escreva uma linha no registro, dê push e termine.

## Passo 1 — ferramentas (sem tela)
- Godot 4.7.2 fora do repositório:
  `wget -q https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip && unzip -q Godot_v4.7.2-stable_linux.x86_64.zip`;
  importe com `--headless --audio-driver Dummy --path . --import` (pode levar minutos).
- Testes GUT: veja como o projeto roda o GUT (procure `gut_cmdln`); rode os arquivos de teste que tocar, sempre headless.
- Lint: `pip install "gdtoolkit==4.*"`; `gdformat` e `gdlint` nos .gd que tocar.
- Blender só para regenerar .glb: 5.2.3 (`https://download.blender.org/release/Blender5.2/blender-5.2.3-linux-x64.tar.xz`).
  Pacotes CC0 de `tools/vendor` NÃO existem aqui: se o script exigir, registre como pendência para o PC do dono.

## Passo 2 — trabalhar
Avance os itens do bastão em ordem. Por item: causa no código, conserto, teste GUT headless, lint, commit pequeno.
Não dá para gravar vídeo nem tirar foto aqui: quando o item precisar de prova visual, deixe o código pronto e uma cena de
gravação/foto em `tests/shots/`, e marque no bastão "falta gravar e revisão cega no PC".

## Regras
- Não mexa em dificuldade/balanceamento (dano, vida, janelas de tempo, custo de mana, alcance de aggro): vira pergunta ao
  dono no bastão, com números medidos.
- Número que você escolher (tamanho, tempo de animação, cor) leva o rótulo "número do Claude, dono não escolheu" no
  commit e no bastão.
- Estilo: sem laços aninhados; despacho por dicionário quando houver escolha entre casos.
- Fique nos itens da tua frente; outras frentes trabalham em outros ramos ao mesmo tempo. Em arquivo compartilhado
  (player, creature, weapon_hands, melee.glb), mudança pequena e localizada.
- Nunca push na main, nunca force-push, nunca abrir PR nem fazer merge. Não commite `tests/shots/audit_tl/*.json` nem
  `tests/shots/audit_film.*`.
- Commits terminam com a linha: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Passo 3 — ANTES de acabar (reserve os últimos minutos)
Reescreva no bastão as seções "Estado" e "Próximo passo" (onde parou exatamente, arquivo e função, o que está pela
metade, testes que falham com o texto da falha) e acrescente um bloco no "Registro das rodadas" (data/hora UTC, commits,
testes com resultado). Atualize a linha `Status:` do item no relatório só com o que foi medido. Commit e
`git push origin RAMO`; se recusado, `git push origin HEAD:claude/<RAMO com / trocado por ->` e anote no bastão.
A próxima rodada só sabe o que estiver no bastão.
