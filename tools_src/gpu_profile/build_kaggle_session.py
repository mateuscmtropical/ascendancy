"""Empacota código de sessão no formato script único aceito pela CLI. Não submete."""
import argparse,json
from pathlib import Path
ap=argparse.ArgumentParser()
ap.add_argument('config',type=Path)
ap.add_argument('output',type=Path)
args=ap.parse_args()
cfg=json.loads(args.config.read_text())
assert set(cfg).issubset({'dataset','archive','sha256','patches','family','only','routes','per_run_timeout','max_seconds','shader_compute'})
assert cfg['family'] in ('world','places','magic')
assert 1<=cfg['per_run_timeout']<=1200
assert 1<=cfg['max_seconds']<=4800
assert cfg['dataset'].startswith('asc-gpu-runtime-')
assert cfg['archive']=='ascendancy-base-835a7893.tar.gz'
assert all(p in {'cloud_shadow.patch','distant_haze.patch','blast_wind.patch','grass_cuts.patch'} for p in cfg['patches'])
root=Path(__file__).parent
probe=(root/'kaggle_forward_probe.py').read_text()
assert probe.count("if __name__ == '__main__':\n    sys.exit(main())")==1
probe=probe.replace("if __name__ == '__main__':\n    sys.exit(main())","")
work=(root/'kaggle_game_session.py').read_text().replace('from kaggle_forward_probe import main, sha','')
body=probe+'\nGAME_CONFIG = '+repr(cfg)+'\n'+work
compile(body,'run.py','exec')
args.output.write_text(body)
