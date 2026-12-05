"""Temporário: mede o tempo de cada _process e _physics_process dos scripts (e das funções extras de
profile_functions.TARGETS) para o bench sem tela (tests/shots/headless_bench.gd). O livro fica em
Engine.get_meta("cpu_prof"): função -> [microssegundos, chamadas, pior chamada]. Tempo inclusivo
(uma função que chama outra medida conta as duas). Desfazer com git checkout.
Uso: python profile_all.py <raiz do projeto>"""
import ast
import io
import os
import re
import sys


def extra_targets() -> list[tuple[str, str]]:
    """A lista TARGETS de profile_functions.py, lida sem importar (importar já mexeria nos scripts)."""
    here = os.path.dirname(os.path.abspath(__file__))
    tree = ast.parse(io.open(os.path.join(here, "profile_functions.py"), encoding="utf-8").read())
    for node in tree.body:
        if isinstance(node, ast.Assign) and node.targets[0].id == "TARGETS":
            return ast.literal_eval(node.value)
    return []


ROOT = sys.argv[1].rstrip("/") + "/"
HELPER = '''

static func _prof_add(label: String, started: int) -> void:
	var book: Dictionary = Engine.get_meta(&"cpu_prof", {})
	var spent: int = Time.get_ticks_usec() - started
	var row: Array = book.get(label, [0, 0, 0])

	row[0] += spent
	row[1] += 1
	row[2] = maxi(row[2], spent)
	book[label] = row
	Engine.set_meta(&"cpu_prof", book)
'''
PER_FRAME = re.compile(r"^func (_process|_physics_process)\((.*?)\)( -> [\w.]+(?:\[[\w., ]+\])?)?:\n", re.M)


def targets() -> list[tuple[str, str]]:
    found = []
    for folder in ("features", "core"):
        for base, _, files in os.walk(ROOT + folder):
            for name in files:
                if name.endswith(".gd"):
                    path = os.path.join(base, name).replace("\\", "/")[len(ROOT):]
                    text = io.open(ROOT + path, encoding="utf-8", newline="").read()
                    found += [(path, m.group(1)) for m in PER_FRAME.finditer(text)]
    # EXTRA="arquivo.gd:função,arquivo.gd:função" (caminho a partir da raiz) mede mais funções.
    asked = [tuple(part.split(":")) for part in os.environ.get("EXTRA", "").split(",") if part]
    return found + [t for t in extra_targets() + asked if t not in found]


def wrap(text: str, path: str, name: str) -> str:
    # Argumentos em várias linhas e com um nível de parênteses (valor padrão Vector2(1, 2)) também.
    match = re.search(r"^(static )?func %s\(((?:[^()]|\([^()]*\))*?)\)( -> [\w.]+(?:\[[\w., ]+\])?)?:\n" % name, text, re.M)
    if not match:
        print("no", path, name)
        return text
    body = re.split(r"^\S", text[match.end():], maxsplit=1, flags=re.M)[0]
    if "super" in body:
        print("super no corpo, fica sem medir:", path, name)
        return text
    arguments = ", ".join(
        part.split(":")[0].split("=")[0].strip() for part in re.split(r",(?![^()]*\))", match.group(2)) if part.strip()
    )
    label = path.split("/")[-1][:-3] + "." + name
    inner = "_prof_inner_" + path.split("/")[-1][:-3] + name
    kind = (match.group(3) or " -> void").replace(" -> ", "")
    keep = "" if kind == "void" else "var _r: %s = " % kind
    back = "" if kind == "void" else "\treturn _r\n"
    head = (match.group(1) or "") + "func %s(%s)%s:\n" % ("%s", match.group(2), match.group(3) or "")
    wrapper = (head % name) + "\tvar _t0: int = Time.get_ticks_usec()\n\t" + keep + "%s(%s)\n" % (inner, arguments)
    wrapper += '\t_prof_add("%s", _t0)\n' % label + back + "\n\n" + (head % inner)
    return text[: match.start()] + wrapper + text[match.end():]


seen: dict[str, str] = {}
for path, name in dict.fromkeys(targets()):
    try:
        text = seen.get(path) or io.open(ROOT + path, encoding="utf-8", newline="").read().replace("\r\n", "\n")
    except FileNotFoundError:
        print("no file", path)
        continue
    text = wrap(text, path, name)
    if "_prof_add(label" not in text:
        text = text.rstrip("\n") + "\n" + HELPER
    seen[path] = text

for path, text in seen.items():
    io.open(ROOT + path, "w", encoding="utf-8", newline="").write(text)
print("instrumented", len(seen), "files")
