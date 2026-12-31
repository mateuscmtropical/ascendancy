"""Comparação PNG da execução visual separada, nunca imagens sintetizadas do jogo."""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageChops,ImageDraw

def read(p):
    with Image.open(p) as im:
        if im.size!=(1920,1080) or im.format!='PNG':
            raise ValueError(f'{p.name}: exige PNG original 1920x1080')
        return np.asarray(im.convert('RGB'),dtype=np.int16)

def compare(a,b):
    if a.shape!=b.shape:raise ValueError('dimensão diferente')
    diff=np.abs(a.astype(np.int16)-b.astype(np.int16))
    mse=np.mean(diff.astype(np.float64)**2)
    return dict(pixels=int(np.prod(a.shape[:2])),changed_pixels=int(np.count_nonzero(np.any(diff!=0,axis=-1))),
                max_delta=int(np.max(diff)),mae=float(np.mean(diff)),
                psnr_db=None if mse==0 else float(10*math.log10(255*255/mse)))

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('a',type=Path)
    ap.add_argument('b',type=Path)
    ap.add_argument('aa',type=Path,help='controle repetido da base')
    ap.add_argument('out',type=Path)
    args=ap.parse_args()
    stages=[{p.name:p for p in d.glob('*.png')} for d in (args.a,args.b,args.aa)]
    if not stages[0] or any(set(d)!=set(stages[0]) for d in stages[1:]):
        ap.error('mesmas etapas exigidas nos 3 lados')
    args.out.mkdir(exist_ok=False,parents=True)
    all_results={}
    for name in sorted(stages[0]):
        a,b,aa=[read(d[name]) for d in stages]
        ab=compare(a,b);control=compare(a,aa)
        all_results[name]=dict(AB=ab,AA=control,
            disposition='idêntico' if not ab['changed_pixels'] else
                        ('diverge com controle estável; não aceitar sem investigar' if not control['changed_pixels']
                         else 'controle varia; atribuição pendente'))
        # Prancha vertical para celular. Salvar PNG de referência no formato original também.
        # Diferença pixel a pixel amplificada, só para localizar divergências.
        board=Image.new('RGB',(960,540*3+96),(16,20,28))
        font=ImageDraw.Draw(board)
        for i,(tag,array) in enumerate([('A (base)',a),('B (candidato)',b),('Diferença A/B ×8',np.minimum(255,np.abs(a-b)*8))]):
            y=i*(540+32)
            font.text((12,y+8),tag,fill=(255,255,255))
            board.paste(Image.fromarray(array.astype(np.uint8)).resize((960,540),Image.Resampling.LANCZOS),(0,y+32))
        board.save(args.out/name)
    (args.out/'pixels.json').write_text(json.dumps(all_results,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(all_results,ensure_ascii=False,indent=2))

if __name__=='__main__':main()
