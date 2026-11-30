"""Render representative pages, including age boundaries and symbol-heavy content."""
import subprocess
from pathlib import Path
from PIL import Image, ImageOps, ImageDraw

ROOT=Path(__file__).parent
OUT=ROOT.parent/'tmp'/'quiz_qa'
OUT.mkdir(parents=True,exist_ok=True)
PDF=ROOT.parent/'output'/'pdf'/'quiz_1500.pdf'
pages=[1,2,24,42,65,103,104,145,180,211,212,245,280,300,323,324,325]
for number in pages:
    subprocess.run(['pdftoppm','-f',str(number),'-l',str(number),'-scale-to','1200','-singlefile','-png',str(PDF),str(OUT/f'page-{number:03}')],check=True,capture_output=True)
for offset in range(0,len(pages),6):
    subset=pages[offset:offset+6]
    canvas=Image.new('RGB',(1080,1040),'#dfe5e8')
    draw=ImageDraw.Draw(canvas)
    for j,p in enumerate(subset):
        image=Image.open(OUT/f'page-{p:03}.png').convert('RGB')
        image.thumbnail((340,480))
        x=(j%3)*360+10;y=(j//3)*520+28
        canvas.paste(image,(x,y))
        draw.text((x,y-20),f'PDF page {p}',fill='black')
    canvas.save(OUT/f'contact-{offset//6+1}.png')
print('Rendered pages:',pages)
