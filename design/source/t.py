from logos import *
h='<style>'+CSS+'</style><div data-out="logos" style="display:flex;gap:30px;padding:40px;width:1400px;background:#eceef3;align-items:end">'+''.join(f'<div>{icon(s,230)}<div style="display:flex;gap:14px;margin-top:20px;align-items:end">{icon(s,80)}{icon(s,40)}{icon(s,24)}</div></div>' for _,_,s,_ in L)+'</div>'
open('t.html','w').write(h)
