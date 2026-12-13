"""Side-by-side sheet, reference | ours. Usage:
reference_sheet.py out.jpg "title" ref_file ref_flip(0/1) ours_file ours_crop(w:h:x:y) row...   row = label;ref_seconds;ref_crop(w:h:x:y);ours_seconds
Frames are cut and joined by ffmpeg (hstack); PIL only stacks the rows and writes the labels."""
import subprocess, sys, tempfile, pathlib
from PIL import Image, ImageDraw, ImageFont

out, title, ref, flip, ours, ours_crop, *rows = sys.argv[1:]
font = ImageFont.load_default(22)
H = 330
tiles = []
with tempfile.TemporaryDirectory() as folder:
    for index, row in enumerate(rows):
        label, ref_t, ref_crop, ours_t = row.split(";")
        pair = pathlib.Path(folder) / f"{index}.png"
        ref_filter = f"crop={ref_crop}," + ("hflip," if flip == "1" else "") + f"scale=-2:{H},pad=600:{H}:(ow-iw)/2:0:black"
        ours_filter = f"crop={ours_crop},eq=gamma=1.5,scale=-2:{H},pad=600:{H}:(ow-iw)/2:0:black"
        ref_in = ["-ss", ref_t, "-i", ref] if ref_t != "-" else ["-i", ref]
        subprocess.run(["ffmpeg", "-v", "error", "-y", *ref_in, "-ss", ours_t, "-i", ours, "-filter_complex",
                        f"[0:v]{ref_filter}[a];[1:v]{ours_filter}[b];[a][b]hstack=2", "-frames:v", "1", str(pair)], check=True)
        tiles.append((label + f"   (ref {ref_t} s | nosso {ours_t} s)", Image.open(pair).copy()))
sheet = Image.new("RGB", (1200, 40 + len(tiles) * (H + 30)), "black")
draw = ImageDraw.Draw(sheet)
draw.text((8, 6), title + "   |   esquerda: referencia   direita: nosso lobo", fill="white", font=font)
for index, (label, tile) in enumerate(tiles):
    top = 40 + index * (H + 30)
    draw.text((8, top + 2), label, fill="yellow", font=font)
    sheet.paste(tile, (0, top + 30))
sheet.save(out, quality=88)
print("SHEET", out, sheet.size)
