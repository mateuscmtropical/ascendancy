"""Falas de quem pede missão (inglês, as mesmas de features/quests/quest_catalog.gd): oferta, espera e entrega.
Cada um fala com uma voz do catálogo tools_src/voices/voice_catalog.json (modelos privados da Fish Audio feitos de
locutores anônimos do corpus VCTK, CC BY 4.0), gerada por tools_src/npc_voice.py, como os lojistas
(generate_shop_voices.py).

Sai art/audio/voices/quest_<voz>_<fala>.ogg, o caminho que QuestCatalog.voice_of procura. Clipe que já existe não é
refeito (--force refaz). A chave vem de FISH_AUDIO_API_KEY ou do .env passado em --env; nunca vai ao repositório.

Uso:
  python tools_src/generate_quest_voices.py --env <caminho do .env> [--force] [--only farmer]
"""

import argparse
import json
from pathlib import Path

from npc_voice import read_key, say

PROJECT_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = PROJECT_DIR / "art" / "audio" / "voices"

ROLE_BY_GIVER = {
    "farmer": "village_man",
    "herbalist": "village_woman",
    "hunter": "young_adventurer",
    "guard": "town_guard",
}

# Mantenha igual a QuestCatalog.QUESTS[...]["lines"].
LINES_BY_GIVER = {
    "farmer": {
        "offer": "Boars! Every night they tear up my turnips. Bring down five of them out past the gate and "
        "I'll pay you for your trouble.",
        "waiting": "Still hearing them grunt out there. Keep at it.",
        "done": "Quiet fields at last. Here, you've earned every coin.",
    },
    "herbalist": {
        "offer": "The slimes have crept into the far meadows and spoiled half my herbs. Thin them out, eight "
        "should do it.",
        "waiting": "My herbs won't wait forever. Mind the big ones.",
        "done": "The meadow smells sweet again. Thank you, truly.",
    },
    "hunter": {
        "offer": "A grey pack has been stalking travellers past the slime fields. They hunt together, so watch "
        "your flanks. Four of them, and the road is safe.",
        "waiting": "The pack's still out there. Never let them circle you.",
        "done": "Four wolves. That's fine hunting. Your share.",
    },
    "guard": {
        "offer": "Bandits are holding the far road and robbing the carts. The garrison can't spare a man. Deal "
        "with three of them and the town will pay.",
        "waiting": "Carts are still coming back empty. The bandits are out there.",
        "done": "The road is open again. The town thanks you, and so do I.",
    },
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--env", default="")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--only", default="")
    arguments = parser.parse_args()
    key = read_key(arguments.env)
    jobs = [(giver, line, text) for giver, lines in LINES_BY_GIVER.items() for line, text in lines.items()]

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for giver, line, text in jobs:
        path = OUTPUT_DIR / f"quest_{giver}_{line}.ogg"

        if (arguments.only and giver != arguments.only) or (path.exists() and not arguments.force):
            continue

        say(key, ROLE_BY_GIVER[giver], text, path)
        print(json.dumps({"voice": path.name, "text": text}))


if __name__ == "__main__":
    main()
