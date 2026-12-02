#!/usr/bin/env python3
"""Иконка приложения: коробка склада + нота. Запуск: python tools/generate_icon.py <корень проекта>"""
import cairosvg, io, sys
from PIL import Image
def svg(bg=True, pad=0):
    # изометрическая коробка + двойная нота, выходящая из коробки
    s=f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs>
<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#174A66"/><stop offset="1" stop-color="#0B2233"/></linearGradient>
<radialGradient id="glow" cx="0.78" cy="0.18" r="0.6"><stop offset="0" stop-color="#F99D1B" stop-opacity="0.22"/><stop offset="1" stop-color="#F99D1B" stop-opacity="0"/></radialGradient>
<linearGradient id="top" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFC46E"/><stop offset="1" stop-color="#F99D1B"/></linearGradient>
<linearGradient id="left" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F99D1B"/><stop offset="1" stop-color="#E8871A"/></linearGradient>
<linearGradient id="right" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#D96629"/><stop offset="1" stop-color="#B8501E"/></linearGradient>
<linearGradient id="note" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#D8F1F4"/></linearGradient>
</defs>'''
    g=''
    if bg:
        g+='<rect x="0" y="0" width="1024" height="1024" rx="232" fill="url(#bg)"/><rect x="0" y="0" width="1024" height="1024" rx="232" fill="url(#glow)"/>'
    # коробка: центр низа (512, 860), ширина граней
    cx, top_y = 512, 560   # центр верхней грани
    w, h, dh = 250, 145, 230  # полуширина, полувысота ромба, высота коробки
    T=(cx, top_y-h); R=(cx+w, top_y); B=(cx, top_y+h); L=(cx-w, top_y)
    pts=lambda *p: ' '.join(f'{x},{y}' for x,y in p)
    box=''
    box+=f'<polygon points="{pts(L,B,(B[0],B[1]+dh),(L[0],L[1]+dh))}" fill="url(#left)"/>'
    box+=f'<polygon points="{pts(B,R,(R[0],R[1]+dh),(B[0],B[1]+dh))}" fill="url(#right)"/>'
    # открытые клапаны
    box+=f'<polygon points="{pts(L,T,(T[0]-40,T[1]-70),(L[0]-55,L[1]-60))}" fill="#E8871A"/>'
    box+=f'<polygon points="{pts(T,R,(R[0]+55,R[1]-60),(T[0]+40,T[1]-70))}" fill="#C85C24"/>'
    box+=f'<polygon points="{pts(L,T,R,B)}" fill="#7A3A12"/>'  # тёмное нутро
    # нота (двойная, ♫) выходит из коробки
    note=('<g fill="url(#note)">'
          '<rect x="430" y="210" width="34" height="330" rx="12"/>'
          '<rect x="640" y="170" width="34" height="320" rx="12"/>'
          '<polygon points="430,210 674,170 674,250 430,290"/>'
          '<ellipse cx="392" cy="540" rx="78" ry="58" transform="rotate(-22 392 540)"/>'
          '<ellipse cx="602" cy="492" rx="78" ry="58" transform="rotate(-22 602 492)"/>'
          '</g>')
    # передняя кромка коробки поверх ноты (нота «в коробке»)
    front=f'<polygon points="{pts(L,B,R,(R[0]-30,R[1]+6),(B[0],B[1]-24),(L[0]+30,L[1]+6))}" fill="#F2A33A"/>'
    tape=f'<polygon points="{pts((cx-28,B[1]),(cx+28,B[1]),(cx+28,B[1]+120),(cx-28,B[1]+120))}" fill="#12354E" opacity="0.85"/>'
    # маленькая этикетка-штрихкод на левой грани
    label='<g transform="translate(300 690) skewY(30)"><rect width="120" height="74" rx="8" fill="#fff"/>' + ''.join(f'<rect x="{14+i*9}" y="14" width="{4 if i%3 else 6}" height="46" fill="#12354E"/>' for i in range(11)) + '</g>'
    g+=f'<g transform="translate(0 {pad})">{box}{note}{front}{tape}{label}</g>'
    return s+g+'</svg>'
def png(svgtext,size):
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svgtext.encode(),output_width=size,output_height=size))).convert('RGBA')
png(svg(),1024).save('logo_1024.png')
import os
O=__import__('sys').argv[1] if len(__import__('sys').argv) > 1 else '.'
os.makedirs(O+'/web/icons',exist_ok=True); os.makedirs(O+'/assets/images',exist_ok=True); os.makedirs(O+'/windows/runner/resources',exist_ok=True)
full=png(svg(),1024)
full.save(O+'/assets/images/logo.png'.replace('logo.png','logo.png')) if False else full.resize((512,512),Image.LANCZOS).save(O+'/assets/images/logo.png')
for n in (192,512): full.resize((n,n),Image.LANCZOS).save(f'{O}/web/icons/Icon-{n}.png')
full.resize((64,64),Image.LANCZOS).save(O+'/web/favicon.png')
# maskable: фон на весь квадрат, рисунок в безопасной зоне 80 %
m=svg().replace('rx="232"','rx="0"')
m=m.replace('<g transform="translate(0 0)">','<g transform="translate(102 102) scale(0.8)">')
mk=png(m,1024)
for n in (192,512): mk.resize((n,n),Image.LANCZOS).save(f'{O}/web/icons/Icon-maskable-{n}.png')
for d,n in (('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)):
    os.makedirs(f'{O}/android/app/src/main/res/mipmap-{d}',exist_ok=True)
    full.resize((n,n),Image.LANCZOS).save(f'{O}/android/app/src/main/res/mipmap-{d}/ic_launcher.png')
full.save(O+'/windows/runner/resources/app_icon.ico',sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
print('done')
