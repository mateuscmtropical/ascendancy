"""Falas da multidão da taverna de noite (inglês): brindes, risadas, "Another round!", pedaços de fofoca,
reações ao jogo de dados e os chamados do bardo entre as músicas. Cada arquétipo (villager, adventurer, bard)
tem as vozes dele no catálogo tools_src/voices/voice_catalog.json (modelos privados da Fish Audio feitos de
locutores anônimos do corpus VCTK, CC BY 4.0; ver skill npc-voices), nunca as dos lojistas.

Sai art/audio/voices/tavern_<arquétipo>_<n>.ogg (Vorbis mono, silêncio das pontas cortado e volume
normalizado), o caminho que TavernVoices (features/hub/tavern_voices.gd) procura. Numeração: de 1 a 4 a voz
masculina, de 5 a 8 a feminina; o bardo tem só de 1 a 4. Clipe que já existe não é refeito (--force refaz).

A chave nunca vai para o repositório: vem da variável FISH_AUDIO_API_KEY ou do .env passado em --env.

Uso:
  python tools_src/generate_tavern_voices.py --env <caminho do .env> [--force] [--only villager]
"""

import argparse
import json
from pathlib import Path

from npc_voice import read_key, say

PROJECT_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = PROJECT_DIR / "art" / "audio" / "voices"

# (papel no catálogo, primeiro número do clipe, falas): o mesmo desenho de TavernVoices.VOICES.
VOICES_BY_ARCHETYPE = {
    "villager": [
        ("village_man", 1, [
            "Another round over here!",
            "Ha! Did you see his face?",
            "I heard the miller's cart rolled into the river.",
            "Sevens! Pay up, friend!",
        ]),
        ("village_woman", 5, [
            "To the harvest! Cheers!",
            "Oh, stop it, you'll make me spill!",
            "They say the old well is haunted.",
            "Ha ha ha! Oh, that's rich!",
        ]),
    ],
    "adventurer": [
        ("young_adventurer", 1, [
            "Three skulls! I win again!",
            "To the road, and to coin!",
            "Barkeep, the same again!",
            "Listen! It was this big!",
        ]),
        ("tavern_barmaid", 5, [
            "Another round, on me!",
            "You call that a bluff? Hah!",
            "Cheers! May your blades stay sharp.",
            "Pass the dice, I'm feeling lucky.",
        ]),
    ],
    "bard": [
        ("tavern_barmaid", 1, [
            "Thank you, thank you!",
            "This one is for the road, friends.",
            "Raise a cup, and I'll play another!",
            "You're too kind, truly!",
        ]),
    ],
}


def jobs() -> list[tuple[str, str, int, str]]:
    """(arquétipo, papel, número, texto) de cada clipe."""
    return [
        (archetype, role, first + offset, text)
        for archetype, voices in VOICES_BY_ARCHETYPE.items()
        for role, first, lines in voices
        for offset, text in enumerate(lines)
    ]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--env", default="")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--only", default="")
    arguments = parser.parse_args()
    key = read_key(arguments.env)

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for archetype, role, number, text in jobs():
        path = OUTPUT_DIR / f"tavern_{archetype}_{number}.ogg"

        if (arguments.only and archetype != arguments.only) or (path.exists() and not arguments.force):
            continue

        say(key, role, text, path)
        print(json.dumps({"voice": path.name, "role": role, "text": text}))


if __name__ == "__main__":
    main()
