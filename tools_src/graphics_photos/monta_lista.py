# monta_lista.py NOME REF LISTA [comando extra entre rodadas "tag:cmd" ...]
import base64, json, sys, os
aqui = os.path.dirname(os.path.abspath(__file__)); nome, ref, lista, rodadas = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
b = lambda f: base64.b64encode(open(os.path.join(aqui, f), "rb").read()).decode()
extra = [f for f in os.environ.get("CENAS", "").split() if f]
poe = "\n".join("echo %s | base64 -d > %s%s" % (b(f), d, f) for f, d in [("lista_cpu.sh", "/tmp/"), ("sem_nan.gd", "/tmp/"), (lista, "/tmp/")] + [(f, "tests/shots/") for f in extra])
cmds = ["set +e\n" + poe]
for r in rodadas:
    tag, _, c = r.partition(":")
    cmds.append("%s\nbash /tmp/lista_cpu.sh %s /tmp/%s" % (c or "true", tag, lista))
cmds.append("""cd /kaggle/working && python3 -c 'import zipfile,glob,os
f=glob.glob("*.png")+glob.glob("*.log"); z=zipfile.ZipFile("tudo.zip","w"); [z.write(p) for p in f]; z.close(); [os.remove(p) for p in f]; print("ZIPADO",len(f),os.path.getsize("tudo.zip"))'""")
job = {"nome": nome, "gpu": False, "ref": ref, "resumo": "^FOTO|ERROR|rror|ZIPADO|^ *[0-9]+ +[0-9 ]*\\|", "cmds": cmds}
for f in (os.path.join(aqui, "..", "job_%s.json" % nome), "/tmp/ascendancy-kaggle/job.json"):
    json.dump(job, open(f, "w")); os.chmod(f, 0o644)
print("ok", nome)
