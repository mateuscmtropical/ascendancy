"""Falas dos lojistas da praça (inglês): saudação ao abrir a loja, despedida ao fechar, compra, venda e
"sem moedas". Cada lojista fala com uma voz própria do catálogo tools_src/voices/voice_catalog.json (modelos
privados da Fish Audio feitos de locutores anônimos do corpus VCTK, CC BY 4.0; ver skill npc-voices), gerada
por tools_src/npc_voice.py com o modelo s2.1-pro-free.

Sai art/audio/voices/<loja>_<fala>.ogg (Vorbis mono, silêncio das pontas cortado e volume normalizado), o
caminho que ShopCatalog.voice_of procura. Clipe que já existe não é refeito (--force refaz).

A chave nunca vai para o repositório: vem da variável FISH_AUDIO_API_KEY ou do .env passado em --env.

Uso:
  python tools_src/generate_shop_voices.py --env <caminho do .env> [--force] [--only smith]
"""

import argparse
import json
from pathlib import Path

from npc_voice import read_key, say

PROJECT_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = PROJECT_DIR / "art" / "audio" / "voices"

# O papel de cada lojista no catálogo de vozes, casando com o corpo dele na praça (features/hub/hub.tscn).
ROLE_BY_SHOP = {
    "smith": "gruff_smith",
    "inn": "warm_innkeeper",
    "alchemy": "old_alchemist",
    "magic": "mystic_shopkeeper",
    "general": "friendly_merchant",
    "armor": "town_guard",
    "tailor": "village_man",
}

LINES_BY_SHOP = {
    "smith": {
        "greeting": "Welcome to the forge. The steel's hot and honest.",
        "farewell": "Keep your blade sharp out there.",
        "buy": "A fine choice. Treat it well.",
        "sell": "I'll melt it down for something better.",
        "poor": "Come back when your purse is heavier.",
    },
    "inn": {
        "greeting": "Welcome, traveler! Something warm for the road?",
        "farewell": "Safe travels. The hearth will be here.",
        "buy": "Fresh from the kitchen. Enjoy!",
        "sell": "I'll find a use for that, sure enough.",
        "poor": "Sorry, friend. Coin first, then supper.",
    },
    "alchemy": {
        "greeting": "Mind the fumes. What do you need?",
        "farewell": "Don't drink it all at once.",
        "buy": "Brewed this morning. Still potent.",
        "sell": "Hm. Good for a tincture or two.",
        "poor": "Not enough coin for that, I'm afraid.",
    },
    "magic": {
        "greeting": "Ah... the crystals told me you would come.",
        "farewell": "May the mana guide your steps.",
        "buy": "Handle it gently. It remembers.",
        "sell": "Curious... I'll take it.",
        "poor": "Magic has its price, and you're a little short.",
    },
    "general": {
        "greeting": "Hello there! Take a look around.",
        "farewell": "Thanks for stopping by!",
        "buy": "Good pick! That always comes in handy.",
        "sell": "Deal. I'll put it on the shelf.",
        "poor": "Oh, you're a little short on coins.",
    },
    "armor": {
        "greeting": "Iron and rivets. Nothing gets through my plate.",
        "farewell": "Keep your guard up, and your helm on.",
        "buy": "Strap it tight. It'll save your hide.",
        "sell": "Dented, but the iron's good. I'll take it.",
        "poor": "Plate isn't cheap. Come back with more coin.",
    },
    "tailor": {
        "greeting": "Ah, a customer! Let's get you something proper to wear.",
        "farewell": "Wear it well, and mind the brambles.",
        "buy": "A perfect fit, if I say so myself.",
        "sell": "Good stitching on this. I'll mend it up.",
        "poor": "Fine cloth costs fine coin, I'm afraid.",
    },
}

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--env", default="")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--only", default="")
    arguments = parser.parse_args()
    key = read_key(arguments.env)
    jobs = [(shop, line, text) for shop, lines in LINES_BY_SHOP.items() for line, text in lines.items()]

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for shop, line, text in jobs:
        path = OUTPUT_DIR / f"{shop}_{line}.ogg"

        if (arguments.only and shop != arguments.only) or (path.exists() and not arguments.force):
            continue

        say(key, ROLE_BY_SHOP[shop], text, path)
        print(json.dumps({"voice": path.name, "text": text}))


if __name__ == "__main__":
    main()
