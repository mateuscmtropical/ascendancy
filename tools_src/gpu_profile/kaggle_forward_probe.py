#!/usr/bin/env python3
"""Preflight privado de Forward+ na T4. Um script autônomo para um kernel Kaggle.
Não importa o jogo, não lê credenciais, não troca driver e não toca em outro job."""
import hashlib
import json
import os
from pathlib import Path
import re
import selectors
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import zipfile

ZIP = 'Godot_v4.7.2-stable_linux.x86_64.zip'
URL = 'https://github.com/godotengine/godot/releases/download/4.7.2-stable/' + ZIP
ZIP_HASH = 'cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4'
EXE_HASH = '8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e'
BAD = re.compile(rb'VkResult.*(?:error|[-][0-9])|ERROR:|SCRIPT ERROR:|Segmentation fault|device lost', re.I)
MARK = b'ASC_GPU_PROOF '
PROJECT = """config_version=5
[application]
config/name="Ascendancy GPU preflight"
[display]
window/size/viewport_width=1920
window/size/viewport_height=1080
window/vsync/vsync_mode=0
[rendering]
renderer/rendering_method="forward_plus"
"""
SCENE = """extends SceneTree

func _initialize() -> void:
	call_deferred("probe")

func probe() -> void:
	var driver := RenderingServer.get_current_rendering_driver_name()
	var method := RenderingServer.get_current_rendering_method()
	var adapter := RenderingServer.get_video_adapter_name()
	var vendor := RenderingServer.get_video_adapter_vendor()
	if DisplayServer.get_name() == "headless" or method != "forward_plus" or driver != "vulkan" or not adapter.to_upper().contains("T4") or not (vendor + " " + adapter).to_upper().contains("NVIDIA"):
		print("ASC_REJECT adapter=%s driver=%s method=%s" % [adapter, driver, method])
		quit(2)
		return
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	camera.position.z = 3.0
	root.add_child(camera)
	var materials: Array[StandardMaterial3D] = []
	for i in 2:
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		box.material_override = mat
		root.add_child(box)
		box.position.x = -1.0 + 2.0 * i
		materials.append(mat)
	var samples: Array = []
	for phase in 2:
		materials[0].albedo_color = Color.RED if phase == 0 else Color.GREEN
		materials[1].albedo_color = Color.GREEN if phase == 0 else Color.RED
		for frame in 12:
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.get_size() != Vector2i(1920, 1080):
			quit(3)
			return
		var left := image.get_pixel(480, 540)
		var right := image.get_pixel(1440, 540)
		samples.append([left.r, left.g, right.r, right.g])
		var result := image.save_png("user://probe-%s.png" % phase)
		if result != OK:
			quit(4)
			return
	print("ASC_GPU_PROOF " + JSON.stringify({"adapter":adapter,"vendor":vendor,"method":method,"driver":driver,"size":[1920,1080],"presented":24,"rg":samples,"display":DisplayServer.get_name()}))
	quit()
"""

def proof_ok(p):
    """Duas imagens 3D com pixels invertidos e independentes; uma tela preta não passa."""
    try:
        rg = p['rg']
        if not (len(rg) == 2 and all(len(row) == 4 for row in rg)):
            return False
        return (p['method'] == 'forward_plus' and p['driver'] == 'vulkan'
            and 'nvidia' in (p.get('vendor','') + ' ' + p['adapter']).lower() and 't4' in p['adapter'].lower()
            and p['display'].lower() not in ('', 'headless', 'dummy')
            and p['size'] == [1920, 1080] and p['presented'] >= 24
            and all((v > 0.55 if expected else v < 0.15) and 0 <= v <= 1
                    for row, pattern in zip(rg, [(1,0,0,1),(0,1,1,0)])
                    for v, expected in zip(row, pattern)))
    except (KeyError, TypeError, AttributeError, ValueError):
        return False

def terminate_own(p):
    # Os subprocessos são iniciados com start_new_session. Nunca usar pkill/killall.
    try:
        os.killpg(p.pid, signal.SIGTERM)
        p.wait(timeout=2)
    except ProcessLookupError:
        pass
    except subprocess.TimeoutExpired:
        try:
            os.killpg(p.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        p.wait(timeout=2)

def run_guarded(cmd, env, log, timeout=25):
    """Interrompe no primeiro erro de superfícies, inclusive sem newline, ou no prazo."""
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         env=env, start_new_session=True)
    deadline = time.monotonic() + timeout
    tail, first_error, expired = b'', False, False
    with p.stdout, selectors.DefaultSelector() as poll, log.open('wb') as out:
        poll.register(p.stdout, selectors.EVENT_READ)
        try:
            while True:
                left = deadline - time.monotonic()
                if left <= 0 or not poll.select(left):
                    expired = True
                    break
                chunk = os.read(p.stdout.fileno(), 65536)
                if not chunk:
                    break
                out.write(chunk)
                # Detecta uma mensagem dividida em duas leituras; não espera a fila encher.
                if BAD.search(tail + chunk):
                    first_error = True
                    break
                tail = (tail + chunk)[-256:]
            if not first_error and not expired:
                try:
                    p.wait(timeout=max(0.01, deadline - time.monotonic()))
                except subprocess.TimeoutExpired:
                    expired = True
        finally:
            terminate_own(p)
    if expired or first_error or p.returncode:
        raise RuntimeError('tempo esgotado' if expired else
                           ('erro de renderização; parada imediata' if first_error else 'saída %d' % p.returncode))
    records = [json.loads(line[len(MARK):]) for line in log.read_bytes().splitlines() if line.startswith(MARK)]
    if len(records) != 1 or not proof_ok(records[0]):
        raise RuntimeError('prova ausente/inválida (dispositivo, backend, dimensões, quadros ou pixels)')
    return records[0]

def sha(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()

def engine(work):
    local = os.getenv('GODOT_BIN')
    if local:
        exe = Path(local).resolve()
    else:
        z = work / ZIP
        subprocess.run(['curl','--fail','--silent','--show-error','--location','--max-time','80',
                        '-o',str(z),URL], check=True, timeout=85)
        if sha(z) != ZIP_HASH:
            raise RuntimeError('pacote do motor incorreto')
        name = ZIP[:-4]
        exe = work / name
        with zipfile.ZipFile(z) as a, a.open(name) as src, exe.open('wb') as output:
            shutil.copyfileobj(src,output)
        exe.chmod(0o700)
    if sha(exe) != EXE_HASH:
        raise RuntimeError('binário do Godot incorreto')
    return exe

def wayland_probe(work, env, out):
    """Compositor de teste do próprio kernel. Não instala/muda driver ou serviço do host."""
    weston = shutil.which('weston')
    if not weston and os.getenv('KAGGLE_KERNEL_RUN_TYPE') and os.geteuid() == 0:
        # A imagem do Kaggle pode não trazer um servidor gráfico. Só utilitários em userspace,
        # no contêiner efêmero; nunca aceitar troca/atualização de driver.
        apt = shutil.which('apt-get')
        if apt:
            with (out/'probe-packages.log').open('wb') as pkglog:
                opts = ['-o','Acquire::Retries=0','-o','DPkg::Lock::Timeout=3']
                subprocess.run([apt,*opts,'update','-qq'],stdout=pkglog,stderr=subprocess.STDOUT,
                               timeout=25,check=True)
                args = [*opts,'--no-install-recommends','--no-upgrade','install','weston','libvulkan1']
                plan = subprocess.run([apt,'-s',*args],capture_output=True,text=True,timeout=8,check=True)
                for line in plan.stdout.splitlines():
                    if line.startswith('Remv ') or (line.startswith('Inst ') and
                       ('nvidia' in line.lower() or re.match(r'^Inst \S+ \[',line))):
                        raise RuntimeError('instalação de compositor exigiria alterar driver ou pacote existente; recusado')
                subprocess.run([apt,'-y',*args],stdout=pkglog,stderr=subprocess.STDOUT,timeout=55,check=True)
            weston = shutil.which('weston')
    if not weston:
        raise RuntimeError('sem DISPLAY, Xorg NVIDIA ou Weston disponível; sem importação')
    rd = work/'xdg-weston'
    rd.mkdir(mode=0o700)
    env['XDG_RUNTIME_DIR'] = str(rd)
    env['WAYLAND_DISPLAY'] = 'ascendancy-preflight'
    opts = subprocess.run([weston,'--backend=headless-backend.so','--help'],env=env,
                          text=True,capture_output=True,timeout=4)
    help_text = opts.stdout + opts.stderr
    renderer = '--renderer=gl' if '--renderer' in help_text else '--use-gl'
    cmd = [weston,'--no-config','--backend=headless-backend.so',renderer,
           '--idle-time=0','--width=1920','--height=1080','--socket='+env['WAYLAND_DISPLAY']]
    with (out/'probe-weston.log').open('wb') as log:
        process = subprocess.Popen(cmd,env=env,stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
    try:
        for _ in range(80):
            if process.poll() is not None:
                raise RuntimeError('compositor Weston não iniciou; sem importação')
            if (rd/env['WAYLAND_DISPLAY']).exists():
                return process
            time.sleep(.1)
        raise RuntimeError('compositor não abriu a superfície Wayland em 8 s')
    except BaseException:
        terminate_own(process)
        raise

def existing_nvidia_icd(work, env):
    """Seleção apenas de manifestos de driver já presentes; nunca modifica driver/host."""
    if env.get('VK_DRIVER_FILES') or env.get('VK_ICD_FILENAMES'):
        return
    roots = ('/etc/vulkan/icd.d','/usr/share/vulkan/icd.d',
             '/usr/local/nvidia/share/vulkan/icd.d','/usr/local/share/vulkan/icd.d')
    for root in roots:
        for path in sorted(Path(root).glob('*.json')):
            try:
                library = json.loads(path.read_text())['ICD']['library_path']
                if 'nvidia' in str(library).lower():
                    env['VK_DRIVER_FILES'] = str(path)
                    env['VK_ICD_FILENAMES'] = str(path)
                    return
            except (OSError, ValueError, KeyError, TypeError):
                continue
    # Alguns contêineres expõem a biblioteca do driver mas não seu manifesto.
    # Consultar a versão Vulkan REAL da biblioteca NVIDIA já instalada; gerar configuração
    # exclusivamente para os subprocessos deste teste, nunca copiar em /etc nem instalar driver.
    roots = ('/usr/local/nvidia/lib64','/usr/local/nvidia/lib','/usr/lib64-nvidia',
             '/usr/lib/x86_64-linux-gnu','/usr/lib64')
    name = 'libGLX_nvidia.so.0'
    for directory in roots:
        dll = Path(directory)/name
        if not dll.is_file():
            continue
        local = dict(env)
        local['LD_LIBRARY_PATH'] = directory + ':' + local.get('LD_LIBRARY_PATH','')
        query = (
            "import ctypes as C,sys;"
            "d=C.CDLL(sys.argv[1]);g=d.vk_icdGetInstanceProcAddr;"
            "g.argtypes=[C.c_void_p,C.c_char_p];g.restype=C.c_void_p;"
            "p=g(None,b'vkEnumerateInstanceVersion');assert p;"
            "v=C.c_uint32();assert C.CFUNCTYPE(C.c_int,C.POINTER(C.c_uint32))(p)(C.byref(v))==0;"
            "print(f'{(v.value>>22)&127}.{(v.value>>12)&1023}.{v.value&4095}')"
        )
        try:
            version = subprocess.run([sys.executable,'-c',query,str(dll)],capture_output=True,
                                     text=True,env=local,timeout=4,check=True).stdout.strip()
            if not re.fullmatch(r'\d+\.\d+\.\d+',version):
                continue
            icd = work/'nvidia-driver-manifest.json'
            icd.write_text(json.dumps({'file_format_version':'1.0.0',
                            'ICD':{'library_path':str(dll),'api_version':version}}))
            for key in ('VK_DRIVER_FILES','VK_ICD_FILENAMES'):
                env[key]=str(icd)
            env['LD_LIBRARY_PATH']=local['LD_LIBRARY_PATH']
            return
        except (OSError,ValueError,subprocess.SubprocessError):
            continue


def existing_xvfb(work, env, out):
    # Controle materialmente distinto do jogo antigo: janela visível, sem ângulo
    # offscreen e só 24 frames. A presença do Xvfb não qualifica um driver por si.
    chosen = next((i for i in range(81,98) if not Path(f'/tmp/.X11-unix/X{i}').exists()
                   and not Path(f'/tmp/.X{i}-lock').exists()),None)
    if chosen is None:
        raise RuntimeError('sem display livre')
    display = f':{chosen}'
    with (out/'probe-xvfb.log').open('wb') as log:
        server = subprocess.Popen(['Xvfb',display,'-noreset','-nolisten','tcp','-screen','0','1920x1080x24'],
                                  stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
    try:
        for _ in range(60):
            if server.poll() is not None:
                raise RuntimeError('Xvfb não abriu a superfície')
            if Path(f'/tmp/.X11-unix/X{chosen}').exists():
                env['DISPLAY']=display
                return server
            time.sleep(.1)
        raise RuntimeError('sem X11 após 6 s')
    except BaseException:
        terminate_own(server)
        raise


def main(after=None):
    """Optional callback runs only after proof and while the same display remains alive."""
    out = Path(os.environ.get('ASC_PROBE_OUTPUT','/kaggle/working'))
    out.mkdir(parents=True,exist_ok=True)
    verdict = {'valid':False,'kind':'renderer-preflight','full_game':False}
    try:
        smi = subprocess.run(['nvidia-smi','--query-gpu=name,driver_version,memory.total',
                              '--format=csv,noheader'],capture_output=True,text=True,timeout=5, check=True)
        verdict['gpus'] = smi.stdout.strip().splitlines()
        if not any('T4' in entry for entry in verdict['gpus']):
            raise RuntimeError('nenhuma T4; sem download nem importação')
        with tempfile.TemporaryDirectory(prefix='asc-gpu-') as temp:
            work = Path(temp)
            (work/'project.godot').write_text(PROJECT)
            (work/'probe.gd').write_text(SCENE)
            env = {**os.environ, 'XDG_DATA_HOME':str(work/'data'),
                   'XDG_CONFIG_HOME':str(work/'config'),'XDG_CACHE_HOME':str(work/'cache')}
            existing_nvidia_icd(work, env)
            display = env.get('DISPLAY')
            # Imagens de contêiner podem herdar DISPLAY=:0 sem servidor associado.
            # Validar sem criar janela, para escolher a superfície correta já no primeiro ensaio.
            if display and shutil.which('xdpyinfo'):
                try:
                    if subprocess.run(['xdpyinfo','-display',display],env=env,stdout=subprocess.DEVNULL,
                                      stderr=subprocess.DEVNULL,timeout=3).returncode != 0:
                        display = None
                except subprocess.TimeoutExpired:
                    display = None
            if not display:
                env.pop('DISPLAY',None)
            xserver = None
            try:
                driver = 'x11'
                driver_dirs = [Path('/usr/lib/xorg/modules/drivers'),Path('/usr/lib64/xorg/modules/drivers')]
                has_xorg = shutil.which('Xorg') and any((d/'nvidia_drv.so').is_file() for d in driver_dirs)
                verdict['surface_options'] = {'DISPLAY':bool(display),'WAYLAND_DISPLAY':bool(env.get('WAYLAND_DISPLAY')),
                                              'Xorg_NVIDIA':bool(has_xorg),'Weston':bool(shutil.which('weston'))}
                if not display and env.get('WAYLAND_DISPLAY'):
                    driver = 'wayland'
                elif not display and not has_xorg and shutil.which('Xvfb'):
                    xserver = existing_xvfb(work, env, out)
                elif not display and not has_xorg:
                    xserver = wayland_probe(work, env, out)
                    driver = 'wayland'
                elif not display:
                    # Só inicia um servidor próprio se o contêiner já tiver Xorg e o driver NVIDIA.
                    # Xvfb/llvmpipe ou a renderização Compatibility não qualificam para este ensaio.
                    chosen = next((i for i in range(81,98) if not Path(f'/tmp/.X11-unix/X{i}').exists() and not Path(f'/tmp/.X{i}-lock').exists()),None)
                    if chosen is None:
                        raise RuntimeError('sem display livre')
                    cfg = work/'xorg.conf'
                    cfg.write_text('Section "Device"\n Identifier "t4"\n Driver "nvidia"\n Option "AllowEmptyInitialConfiguration" "True"\n Option "UseDisplayDevice" "None"\nEndSection\nSection "Screen"\n Identifier "screen"\n Device "t4"\n DefaultDepth 24\n SubSection "Display"\n  Depth 24\n  Virtual 1920 1080\n EndSubSection\nEndSection\n')
                    display = f':{chosen}'
                    with (out/'probe-xorg.log').open('wb') as stream:
                        xserver = subprocess.Popen(['Xorg',display,'-noreset','-nolisten','tcp','-config',str(cfg),'-logfile',str(work/'Xorg.log')],stdout=stream,stderr=subprocess.STDOUT,start_new_session=True)
                    env['DISPLAY'] = display
                    for _ in range(50):
                        if xserver.poll() is not None:
                            raise RuntimeError('Xorg NVIDIA não iniciou')
                        if Path(f'/tmp/.X11-unix/X{chosen}').exists():
                            break
                        time.sleep(.1)
                    else:
                        raise RuntimeError('Xorg NVIDIA não abriu o display em 5 s')
                verdict['display_driver'] = driver
                exe = engine(work)
                cmd = [str(exe),'--path',str(work),'--audio-driver','Dummy','--display-driver',driver,
                       '--rendering-method','forward_plus','--rendering-driver','vulkan','--resolution',
                       '1920x1080','--script','res://probe.gd']
                verdict['proof'] = run_guarded(cmd,env,out/'probe-godot.log')
                for phase in (0,1):
                    files = list((work/'data').rglob(f'probe-{phase}.png'))
                    if len(files)!=1:
                        raise RuntimeError('captura não recuperável')
                    shutil.copyfile(files[0],out/f'probe-{phase}.png')
                verdict['valid'] = True
                if after is not None:
                    (out/'preflight.json').write_text(json.dumps(verdict,indent=2)+'\n')
                    try:
                        after(exe, env, driver, out)
                        verdict['followup_rc'] = 0
                    except (OSError, RuntimeError, subprocess.SubprocessError, ValueError) as exc:
                        verdict['followup_rc'] = 2
                        verdict['followup_reason'] = str(exc)
            finally:
                if xserver:
                    terminate_own(xserver)
    except (OSError, RuntimeError, subprocess.SubprocessError, ValueError, zipfile.BadZipFile) as exc:
        verdict['reason'] = str(exc)
    (out/'preflight.json').write_text(json.dumps(verdict,indent=2)+'\n')
    print(json.dumps(verdict),flush=True)
    return 0 if verdict['valid'] and verdict.get('followup_rc',0)==0 else 2

if __name__ == '__main__':
    sys.exit(main())
