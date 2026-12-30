# monta_job.py NOME REF TAG[=REF] ... : escreve job_NOME.json e /tmp/ascendancy-kaggle/job.json
import base64, json, sys, os
aqui = os.path.dirname(os.path.abspath(__file__))
nome, ref, tags = sys.argv[1], sys.argv[2], sys.argv[3:]
exec_cams = os.environ.get("CAMS", "")
b = lambda f: base64.b64encode(open(os.path.join(aqui, f), "rb").read()).decode()
arq = {"gfx_tour.gd": "tests/shots/", "gfx_tour.tscn": "tests/shots/", "hub_tour.gd": "tests/shots/",
       "hub_tour.tscn": "tests/shots/", "corre.sh": "/tmp/", "corre_cpu.sh": "/tmp/", "sem_nan.gd": "/tmp/"}
cpu = os.environ.get("CPU")
arq.update({f: "/tmp/" for f in os.environ.get("TOURS", "").split()})
poe = "\n".join("echo %s | base64 -d > %s%s" % (b(f), d, f) for f, d in arq.items())
cmds = ["set +e\n" + poe + ("" if cpu else "\ntimeout 180 bash tools_src/kaggle_film.sh setup; cp tools_src/kaggle_film.sh /tmp/") + "\n"
        'printf "[display]\\nwindow/size/viewport_width=1920\\nwindow/size/viewport_height=1080\\nwindow/vsync/vsync_mode=0\\n[application]\\nrun/flush_stdout_on_print=true\\n" > override.cfg']
for t in tags:
    tag, _, r = t.partition("=")
    troca = ("git fetch -q origin; git checkout -q -f %s && git log -1 --oneline; " % r) if r else ""
    if r: troca += poe.replace("\n", "; ") + "; timeout 1500 godot --headless --audio-driver Dummy --path . --import >/tmp/imp2.log 2>&1; "
    cmds.append("%sCAMS=%s bash /tmp/%s %s" % (troca, exec_cams, "corre_cpu.sh" if cpu else "corre.sh", tag))
cmds.append("""cd /kaggle/working && python3 -c 'import zipfile,glob,os
f=glob.glob("*.png")+glob.glob("*.log"); z=zipfile.ZipFile("tudo.zip","w"); [z.write(p) for p in f]; z.close(); [os.remove(p) for p in f]; print("ZIPADO",len(f),os.path.getsize("tudo.zip"))'""")
job = {"nome": nome, "gpu": not cpu, "ref": ref, "resumo": "SHOT|PLACE|ERROR|Error|Using Device|TOURFIM|ZIPADO|^[0-9a-f]{8} |s Vulkan", "cmds": cmds}
for f in (os.path.join(aqui, "..", "job_%s.json" % nome), "/tmp/ascendancy-kaggle/job.json"):
    json.dump(job, open(f, "w")); os.chmod(f, 0o644)
print("ok", nome, len(json.dumps(job)))
