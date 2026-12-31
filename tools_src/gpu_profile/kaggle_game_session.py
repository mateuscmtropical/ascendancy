#!/usr/bin/env python3
"""Fase de jogo: só prossegue depois da função de preflight compartilhada."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import tempfile
from kaggle_forward_probe import main, sha

# O arquivo da sessão de jogo deverá especificar um dataset privado por nome
# e o SHA-256 de um pacote preparado e validado localmente. Nada de baixar o jogo ou áudio.
def run_game(exe, env, display_driver, out):
    args = GAME_CONFIG
    matches = [p for p in Path('/kaggle/input').rglob(args['archive'])
               if p.is_file() and args['dataset'] in p.parts]
    if len(matches) != 1 or sha(matches[0]) != args['sha256']:
        raise RuntimeError('pacote privado ausente ou hash incorreto')
    source = matches[0]
    work = Path(tempfile.mkdtemp(prefix='asc-game-pair-'))
    try:
        base = work/'A'
        base.mkdir()
        # Restringir o empacotamento à estrutura preparada e rejeitar links/caminhos externos.
        import tarfile
        with tarfile.open(source,'r:gz') as archive:
            for member in archive.getmembers():
                if (Path(member.name).is_absolute() or '..' in Path(member.name).parts or
                    not (member.isfile() or member.isdir())):
                    raise RuntimeError('arquivo não permitido no pacote')
                if any(part in ('.git','.kaggle','credentials.json','access_token') for part in Path(member.name).parts):
                    raise RuntimeError('arquivo fora do escopo')
            archive.extractall(base,filter='data')
        # A árvore pré-importada precisa ter o layout original (sem este .tres os
        # testes de áudio cairiam em Master). Nunca trocar buses nem mascarar erros.
        layout = base/'default_bus_layout.tres'
        if not layout.is_file() or sha(layout) != 'd87594831a50084239554744d491dd8911e3d9cc9f462c0092b9ccec5c9a9a06':
            raise RuntimeError('layout de áudio original ausente/diferente')
        fixture_log = out/'fixture-layout.log'
        with fixture_log.open('wb') as log:
            subprocess.run([str(exe),'--headless','--render-thread','safe','--audio-driver','Dummy',
                 '--path',str(base),'--script','res://tools_src/gpu_profile/check_fixture_layout.gd'],
                 env=env,stdout=log,stderr=subprocess.STDOUT,timeout=45,check=True)
        if 'ASC_FIXTURE_LAYOUT_OK' not in fixture_log.read_text(errors='replace'):
            raise RuntimeError('fixture/layout não confirmado')
        # Candidato separado; Godot não deve compartilhar caches editáveis entre A e B.
        candidate = work/'B'
        subprocess.run(['cp','-a','--reflink=auto',str(base),str(candidate)],timeout=120,check=True)
        patches = args['patches']
        for patchname in patches:
            patch = base/'bench_candidates'/patchname
            if patch.parent != base/'bench_candidates' or patch.suffix!='.patch':
                raise RuntimeError('patch fora do pacote')
            subprocess.run(['git','apply','--check',str(patch)],cwd=candidate,timeout=8,check=True)
            subprocess.run(['git','apply',str(patch)],cwd=candidate,timeout=8,check=True)
        # Opcional, na MESMA sessão, antes do jogo: custo/igualdade de cada função
        # GLSL isolada. Não é FPS Forward+; nenhuma segunda execução é criada.
        if args.get('shader_compute'):
            probe = base/'tools_src/gpu_profile/measure_shader_kernels.py'
            gl_env = dict(env)
            gl_env.pop('LIBGL_ALWAYS_SOFTWARE',None)
            gl_env['EGL_PLATFORM'] = 'surfaceless'
            setup_log = out/'shader-compute-setup.log'
            data = None
            try:
                import importlib.util
                if importlib.util.find_spec('moderngl') is None or importlib.util.find_spec('glcontext') is None:
                    deps = work/'gl-deps'
                    with setup_log.open('wb') as stream:
                        subprocess.run([sys.executable,'-m','pip','install','-q','--disable-pip-version-check',
                            '--no-deps','--only-binary=:all:','--target',str(deps),
                            'moderngl==5.12.0','glcontext==3.3.0'],env=gl_env,
                            stdout=stream,stderr=subprocess.STDOUT,timeout=25,check=True)
                    gl_env['PYTHONPATH'] = str(deps)+os.pathsep+gl_env.get('PYTHONPATH','')
                with (out/'shader-compute.json').open('wb') as report, (out/'shader-compute.log').open('wb') as stderr:
                    timed = subprocess.run([sys.executable,str(probe),str(base),str(candidate)],env=gl_env,
                            stdout=report,stderr=stderr,timeout=75)
                if timed.returncode not in (0,2):
                    raise RuntimeError('ensaio compute indisponível neste backend; sem valores')
                data = json.loads((out/'shader-compute.json').read_text())
                if data.get('kind') != 'gpu-compute-GLSL' or data.get('is_game_fps') is not False:
                    raise RuntimeError('ensaio compute sem identidade de GPU comprovada')
            except (RuntimeError,OSError,ValueError,subprocess.SubprocessError) as exc:
                data = None
                (out/'shader-compute-status.json').write_text(json.dumps({'reason':str(exc)},indent=2))
                # Não converter um problema opcional de EGL em FPS de software.
            if data is not None:
                rejected = set(r['domain'] for r in data['rows'] if r['different_bits'])
                mapping = {'cloud':'cloud_shadow.patch','haze':'distant_haze.patch',
                           'blast':'blast_wind.patch','cut':'grass_cuts.patch'}
                # Sem aceitar mudança numérica demonstrada no hardware. Falha ao
                # reverter não é opcional e impede a entrada na comparação do jogo.
                for domain in sorted(rejected):
                    name = mapping[domain]
                    if name in patches:
                        patch = str(base/'bench_candidates'/name)
                        subprocess.run(['git','apply','-R','--check',patch],cwd=candidate,timeout=8,check=True)
                        subprocess.run(['git','apply','-R',patch],cwd=candidate,timeout=8,check=True)
                        patches = [p for p in patches if p != name]
                (out/'shader-compute-status.json').write_text(json.dumps(dict(rc=timed.returncode,
                    rejected_numeric=sorted(rejected),remaining_patches=patches),indent=2))
                if not patches:
                    raise RuntimeError('nenhum patch passou o controle numérico na GPU')
        (out/'patches-in-ABBA.json').write_text(json.dumps({'patches':patches},indent=2))
        profiler = base/'tools_src/gpu_profile/run_abba.py'
        # Rodar a família escolhida, usando a GPU do preflight, em ordem A/B/B/A.
        cmd = [sys.executable,str(profiler),'--engine',str(exe),'--base',str(base),
               '--candidate',str(candidate),'--preflight',str(out/'preflight.json'),
               '--out',str(out/'comparison'), '--family',args['family'],'--timeout',str(args['per_run_timeout'])]
        if args.get('only'):cmd.extend(['--only',args['only']])
        if args.get('routes'):cmd.extend(['--routes',args['routes']])
        env=dict(env)
        with (out/'comparison-launch.log').open('wb') as f:
            completed=subprocess.run(cmd,env=env,stdout=f,stderr=subprocess.STDOUT,
                                     timeout=args['max_seconds'],check=True)
        # A saída contém recibos/logs, não o pacote de 1 GB ou dados persistentes do usuário.
    finally:
        shutil.rmtree(work,ignore_errors=True)

if __name__=='__main__':
    if 'GAME_CONFIG' not in globals():
        sys.exit('Falta a configuração explícita da sessão de jogo; não executar')
    sys.exit(main(after=run_game))
