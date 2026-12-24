from lib import *
from looks import *
f='Ovp';G='#0B7A46';YY='#FFC800';K='#14120A'
rows=[('Point Reyes','48.2'),('Lighthouse road','17.8'),('Tomales Point','7.9')]
R=''.join(f'<div class="f sb" style="font-size:23px;font-weight:750;line-height:36px"><span>{a}</span><span>{b}</span></div>' for a,b in rows)
sg=f'''<div class="a" style="right:36px;top:178px;background:{G};border-radius:10px 10px 0 0;padding:4px 4px 8px"><div style="border:2.5px solid #fff;border-bottom:0;border-radius:7px 7px 0 0;color:#fff;font-size:16px;font-weight:850;padding:3px 14px 4px">11 older drives</div></div>
<div class="a" style="left:18px;right:18px;top:210px;background:{G};border-radius:18px;padding:5px"><div style="border:3px solid #fff;border-radius:13px;color:#fff;padding:13px 14px 12px">{R}<div style="font-size:17px;font-weight:750;line-height:26px">and 8 more</div><div style="height:3px;background:#fff;margin:13px 0 10px"></div><div style="font-size:46px;font-weight:850;line-height:52px;letter-spacing:-.5px">$34.99 once</div><div style="font-size:17px;font-weight:750;line-height:24px">Yours for good. Nothing renews.</div></div></div>'''
posts=''.join(f'<div class="a" style="left:{x}px;top:475px;width:12px;height:70px;background:#666E6B"></div>' for x in(110,268))
p=phone(posts+f'<div class="a rd" style="right:18px;top:60px;background:{K};color:{YY};border-radius:12px">{ic("x")}</div>'+T('Open all your<br>older drives',24,70,46,850,K,'letter-spacing:-.8px')+sg+f'<div class="a btn" style="left:18px;right:18px;top:526px;height:62px;background:{K};color:#fff;border-radius:14px;font-size:19px;font-weight:800">Open older drives, $34.99</div>'+T('Free always opens your latest 10 drives. Your 11 older ones stay saved.',24,606,17,600,K,'line-height:1.35',338)+fine(K),bg=YY,font=f,sc=K)
open('one.html','w').write(f'<style>{CSS}</style><div data-out="pay1" style="display:inline-block;padding:30px;background:#FFF0BF">{p}</div>')
