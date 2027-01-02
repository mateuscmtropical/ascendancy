"""Gera índices reprodutíveis: python3 revisar_cpu.py checkout_controle inventory_dir perfil-callbacks.tsv saida.
Os links e indicadores são triagem estática; exceto os callbacks observados não são pontos medidos.
"""
from pathlib import Path
from collections import defaultdict, Counter
import argparse, csv, re


def read_tsv(path):
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def write_tsv(path, header, rows):
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)


RULES = {
    "arvore": r"(?:get_nodes_in_group|find_children|find_child)\(",
    "listas": r"\.(?:filter|map|reduce|duplicate|keys|values|sort_custom)\(",
    "fisica": r"\.(?:intersect_ray|intersect_shape|cast_motion|move_and_slide|get_rest_info)\(",
    "recursos": r"\b(?:load|load_threaded_request|instantiate)\(",
    "envio_visual": r"\.(?:queue_redraw|set_shader_parameter|surface_update|set_instance_transform|set_pixel)\(",
    "distancia": r"\.(?:distance_to|distance_squared_to|length|length_squared|angle_to)\(",
}


def indicators(lines):
    code = "\n".join(line.split("#", 1)[0] for line in lines)
    return ";".join(f"{k}:{n}" for k, p in RULES.items() if (n := len(re.findall(p, code))))


def build(checkout, inventory, profile, out):
    out.mkdir(parents=True, exist_ok=True)
    functions, samples = defaultdict(list), defaultdict(list)
    for row in read_tsv(inventory / "functions.tsv"):
        functions[row["file"]].append(row)
    for row in read_tsv(profile):
        samples[row["arquivo"]].append(row)
    domains, per_file, per_fn = defaultdict(Counter), [], []
    for s in read_tsv(inventory / "files.tsv"):
        if s["owner"] not in ("A", "B"):
            continue
        path, group = s["path"], s["subsystem"]
        dom = domains[group]
        dom["caminhos"] += 1
        if not path.endswith(".gd"):
            continue
        lines = (checkout / path).read_text().splitlines()
        fns, hits = functions[path], samples[path]
        calls = sum(int(h["chamadas"]) for h in hits)
        ms = max((float(h["ms_quadro_inclusivo"]) for h in hits), default=0.)
        dom["scripts"] += 1
        dom["observados"] += bool(hits)
        dom["funcoes"] += len(fns)
        dom["reservados"] += bool(s["reservation"])
        status = "reservado/leitura" if s["reservation"] else ("callback observado" if hits else "estático; custo individual não medido")
        per_file.append((s["owner"],group,path,s["sha"],len(fns),s["callbacks"],calls,ms,indicators(lines),status))
        for idx, fn in enumerate(fns):
            start = int(fn["line"]) - 1
            end = int(fns[idx+1]["line"]) - 1 if idx+1 < len(fns) else len(lines)
            per_fn.append((group,path,fn["line"],fn["function"],fn["activation"],fn["loops_static"],indicators(lines[start:end]),s["reservation"]))
    header = ("dono","subsistema","arquivo","blob_controle","funcoes","callbacks","chamadas_amostradas","maior_ms_inclusivo_por_quadro","indicadores_estaticos","natureza_da_evidencia")
    write_tsv(out/"revisao-arquivos.tsv", header, per_file)
    write_tsv(out/"revisao-funcoes.tsv", ("subsistema","arquivo","linha","funcao","ativacao","lacos_estaticos","indicadores_estaticos","reserva"), per_fn)
    cols = ("caminhos","scripts","observados","reservados","funcoes")
    write_tsv(out/"revisao-dominios.tsv", ("subsistema",)+cols, ((k, *(v[c] for c in cols)) for k,v in sorted(domains.items())))


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for arg in ("checkout","inventory","profile","out"):
        p.add_argument(arg,type=Path)
    a = p.parse_args()
    build(a.checkout,a.inventory,a.profile,a.out)
