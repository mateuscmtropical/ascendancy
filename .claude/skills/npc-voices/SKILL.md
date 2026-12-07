---
name: npc-voices
description: Dar voz a NPC (lojista, taverna, guarda, aldeão, multidão) com vozes variadas e licenciadas. Achar gravação livre feita para TTS (VCTK, LibriTTS-R, Hi-Fi TTS), cortar amostra, criar modelo privado na Fish Audio, gerar falas em inglês com o s2.1-pro-free, salvar .ogg no jogo e atualizar o catálogo e o CREDITS. Use sempre que um personagem novo precisar falar ou quando faltar variedade de vozes.
---

# Vozes de NPC

Script: `tools_src/npc_voice.py` (subcomandos `fetch-vctk`, `create-model` e `say`). Catálogo: `tools_src/voices/voice_catalog.json` (papel → `reference_id`, fonte, notas e licença). Exemplo de uso em lote: `tools_src/generate_shop_voices.py`. Chave em `.env` na raiz do checkout principal (`FISH_AUDIO_API_KEY`), passada por `--env` ou pela variável. Nunca imprimir, commitar nem logar a chave.

## 1. Já existe uma voz que serve?
Antes de criar, ler o catálogo. Cada papel tem gênero, idade e sotaque nas `notes`. Reusar o papel quando o personagem combina, e não repetir a mesma voz em dois NPCs que aparecem juntos.

| Papel | Locutor | Para quem |
|---|---|---|
| `gruff_smith` | VCTK p281, homem, 29, escocês | ferreiro, mineiro |
| `warm_innkeeper` | VCTK p245, homem, 25, irlandês (Dublin) | estalajadeiro, taverneiro |
| `old_alchemist` | VCTK p227, homem, 38, inglês (Cúmbria) | boticário, sábio |
| `mystic_shopkeeper` | VCTK p262, mulher, 23, escocesa | loja de magia, vidente |
| `friendly_merchant` | VCTK p267, mulher, 23, inglesa (Yorkshire) | loja geral, vendedora |
| `young_adventurer` | VCTK p232, homem, 23, sul da Inglaterra | aventureiro, aprendiz |
| `tavern_barmaid` | VCTK p283, mulher, 24, irlandesa (Cork) | garçonete, multidão da taverna |
| `town_guard` | VCTK p292, homem, 23, norte-irlandês | guarda, soldado |
| `village_woman` | VCTK p253, mulher, 22, galesa | aldeã, multidão |
| `village_man` | VCTK p286, homem, 23, inglês (Newcastle) | aldeão, multidão |

O VCTK só tem locutores de 18 a 38 anos. Voz de idoso pede outra fonte (LibriTTS-R ou Hi-Fi TTS, abaixo).

## 2. Gravação com licença (se faltar voz)
- Só corpus **feito para síntese de voz**, com licença que permita derivar: VCTK 0.92 (CC BY 4.0, 110 locutores com sotaques britânicos, irlandeses, americanos e outros; idade, gênero e sotaque em `speaker-info.txt`), LibriTTS-R (CC BY 4.0, audiolivros, mais idades) e Hi-Fi TTS (CC BY 4.0, 10 locutores). Ler a licença no texto do próprio corpus (o VCTK tem `license_text.txt` no DataShare de Edimburgo, 10283/3443) antes de usar.
- Nunca usar voz de pessoa famosa ou identificável, de ator, de personagem ou de canal. Só o id anônimo do corpus (p281 etc.).
- As gravações cruas ficam **fora do repositório**, em `C:/Users/mateu/Downloads/jogo/vozes/`.
- VCTK sem baixar os 10 GB: `python tools_src/npc_voice.py fetch-vctk --speaker p281 --out C:/Users/mateu/Downloads/jogo/vozes` lê só o índice e as falas 003 a 024 do zip espelhado por pedaços HTTP. Ele corta o silêncio das pontas, junta com 0,35 s de pausa e entrega 32 s mono.

## 3. Amostra boa
- De 15 a 40 s de fala corrida e limpa de um locutor só, sem música, sem ruído e sem eco.
- Variar frases (pergunta, afirmação, nomes). A Fish faz a transcrição sozinha quando não se manda `texts`.
- Ouvir o começo e o fim. Pedaço com tosse ou estalo sai do lote.

## 4. Modelo na Fish Audio
`python tools_src/npc_voice.py create-model --env <.env> --role <papel> --sample <wav> --source "VCTK p281" --notes "male, 29, Scottish: gruff blacksmith"`
- O script chama `POST https://api.fish.audio/model` (multipart) com `type=tts`, `train_mode=fast` (pronto na hora), `visibility=private` e `enhance_audio_quality=true`, e grava o `_id` no catálogo.
- Nome do papel pelo arquétipo (`town_guard`), nunca pelo nome de uma pessoa.

## 5. Falas
`python tools_src/npc_voice.py say --env <.env> --role <papel> --text "..." --out art/audio/voices/<quem>_<fala>.ogg`
- Usa `POST https://api.fish.audio/v1/tts` com o header `model: s2.1-pro-free`, corpo JSON em UTF-8 e `reference_id` do papel. Sai `.ogg` **Vorbis** (o importador do Godot não lê Opus), mono, 44,1 kHz, com silêncio cortado e volume normalizado (loudnorm −18 LUFS).
- Jogo em inglês. Frases de 1 a 3 s, no jeito do personagem: saudação, despedida, ação, recusa. Nada de frase de outro jogo.
- Para muitas falas, escrever um gerador como `generate_shop_voices.py` (tabela de falas por personagem, pula o que existe, `--force` refaz) e rodar em segundo plano.
- Multidão (taverna à noite): várias vozes do catálogo, frases curtas e sem sentido marcado ("Ha! Another round!"), tocadas baixas, espalhadas no espaço e com o reverb do lugar.
- No jogo, achar o clipe pelo caminho e tolerar a falta (`ResourceLoader.exists`), como `ShopCatalog.voice_of`. Depois de gerar, rodar o `--import` e commitar `.ogg` e `.ogg.import`.

## 6. Crédito
- Cada voz nova entra no catálogo **e** no `CREDITS.md`, seção de vozes: corpus, id do locutor, licença e link. O CC BY pede atribuição: "CSTR VCTK Corpus (Yamagishi, Veaux, MacDonald, 2019), University of Edinburgh, CC BY 4.0, https://doi.org/10.7488/ds/2645".
- As vozes geradas são derivadas sintéticas. Anotar no crédito que o modelo é privado na Fish Audio e foi feito pela API.
