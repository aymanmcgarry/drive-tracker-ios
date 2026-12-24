import pickle,numpy as np
from mp import smooth
RT=pickle.load(open('/tmp/w/routes.pkl','rb'))
def d(k,w,h,pad=0,n=260,s=3,rot=0):
  P=k if isinstance(k,np.ndarray) else smooth(RT[k],n,s);P=P*[1,-1];P=P-P.min(0);mx=P.max(0);sc=min((w-2*pad)/mx[0],(h-2*pad)/mx[1]);P=P*sc+[(w-mx[0]*sc)/2,(h-mx[1]*sc)/2]
  return 'M'+'L'.join(f'{a:.1f} {b:.1f}' for a,b in P),P
def glyph(k,s=44,c='#fff',w=3.4,pad=8,bg=None,r=12):
  p,_=d(k,s,s,pad,90,1.5);return f'<svg width="{s}" height="{s}" viewBox="0 0 {s} {s}" style="flex:none;border-radius:{r}px;background:{bg or "none"}"><path d="{p}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/></svg>'
def echo(k,w,h,cols,step,core,pad,st='',dot=None):
  p,P=d(k,w,h,pad,300,4);n=len(cols);o=''.join(f'<path d="{p}" stroke="{c}" stroke-width="{core+step*(n-i)*2}"/>' for i,c in enumerate(cols[:-1]))
  e=f'<circle cx="{P[-1][0]}" cy="{P[-1][1]}" r="{core*1.1}" fill="{dot}"/>' if dot else ''
  return f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block;{st}"><g fill="none" stroke-linejoin="round" stroke-linecap="round">{o}<path d="{p}" stroke="{cols[-1]}" stroke-width="{core}"/></g>{e}</svg>'
def ic(n,s=20,c='currentColor',w=2):
  D=dict(x='M5 5l14 14M19 5L5 19',gear='M4 7h10M18 7h2M4 17h2M10 17h10M16 4.5v5M8 14.5v5',share='M12 15V4M8 7.5L12 3.5l4 4M6 11H5v9h14v-9h-1',chev='M9 5l7 7-7 7',back='M15 5l-7 7 7 7',check='M4.5 12.5l5 5L19.5 7',lock='M7 11V8a5 5 0 0110 0v3M5.5 11h13v9h-13z',list='M4 7h16M4 12h16M4 17h16',arrow='M5 12h14M13 6l6 6-6 6',pen='M4 20l1-4L16.5 4.5l3 3L8 19z',trash='M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13',cal='M5 6h14v14H5zM5 10h14M9 3.5V7M15 3.5V7',car='M4 16v-4l2-5h12l2 5v4zM4 12h16M7 16v2.5M17 16v2.5',play='M8 5l11 7-11 7z')
  return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" style="flex:none"><path d="{D[n]}"/></svg>'
def status(c):
  return f'<div class="st" style="color:{c}"><span>9:41</span><span class="r"><svg width="18" height="12" fill="{c}"><rect y="8" width="3" height="4" rx=".8"/><rect x="5" y="5.5" width="3" height="6.5" rx=".8"/><rect x="10" y="3" width="3" height="9" rx=".8"/><rect x="15" width="3" height="12" rx=".8"/></svg><svg width="17" height="12" viewBox="0 0 17 12" fill="none" stroke="{c}" stroke-width="1.9" stroke-linecap="round"><path d="M1.2 4.2a10.4 10.4 0 0114.6 0M3.9 7a6.6 6.6 0 019.2 0"/><circle cx="8.5" cy="10.1" r=".7" fill="{c}"/></svg><svg width="27" height="13"><rect x=".5" y=".5" width="23" height="12" rx="3.8" fill="none" stroke="{c}" opacity=".45"/><rect x="2" y="2" width="20" height="9" rx="2.4" fill="{c}"/><rect x="25" y="4.3" width="1.6" height="4.4" rx=".8" fill="{c}" opacity=".5"/></svg></span></div>'
def phone(body,bg='#fff',sc='#000',home=None,font='Inter',cls=''):
  return f'<div class="ph"><div class="scr {cls}" style="background:{bg};font-family:{font}">{body}{status(sc)}<i class="isl"></i><i class="hm" style="background:{home or sc}"></i></div></div>'
def leg(c='#0009',b=8,l=12): return f'<div style="position:absolute;left:{l}px;bottom:{b}px;font:500 9.5px Inter;color:{c}">Maps&nbsp;&nbsp;<u>Legal</u></div>'
F='/tmp/w/np/node_modules/@fontsource-variable/'
def ff(n,f,a='wght',ex='',it=''): return f"@font-face{{font-family:'{n}';src:url('file://{F}{f}/files/{f}-latin-{a}-normal.woff2');font-weight:100 900;{ex}}}"
CSS=ff('RHD','red-hat-display')+ff('Arc','archivo','standard','font-stretch:62% 125%')+ff('Ins','instrument-sans','standard','font-stretch:75% 100%')+ff('Ovp','overpass')+ff('Sora','sora')+ff('Hk','hanken-grotesk')+'''
*{box-sizing:border-box;margin:0;padding:0}body{font-family:Inter;word-spacing:.05em;-webkit-font-smoothing:antialiased}
.ph{width:414px;height:868px;border-radius:66px;background:#0b0b0d;padding:12px;box-shadow:0 0 0 2px #3a3b40,0 24px 50px -18px #0006;flex:none}
.scr{position:relative;width:390px;height:844px;border-radius:54px;overflow:hidden;line-height:1.3}
.st{position:absolute;top:0;left:0;right:0;height:54px;padding:19px 30px 0 48px;display:flex;justify-content:space-between;font:600 17px Inter;line-height:20px;z-index:9}.st .r{display:flex;gap:6px;align-items:center;height:20px}.st svg{display:block}
.isl{position:absolute;top:12px;left:133px;width:124px;height:36px;border-radius:20px;background:#000;z-index:10}.hm{position:absolute;bottom:8px;left:125px;width:140px;height:5px;border-radius:3px;z-index:10}
.a{position:absolute}.f{display:flex;align-items:center}.sb{justify-content:space-between}
img{display:block}.btn{display:flex;align-items:center;justify-content:center;height:56px;border-radius:28px;font-weight:700;font-size:17px;white-space:nowrap}
.rd{width:44px;height:44px;border-radius:22px;display:flex;align-items:center;justify-content:center;flex:none}
.tn{font-variant-numeric:tabular-nums}
'''
def img(n,st='',ext='jpg'): return f'<img src="file:///tmp/w/img/{n}.{ext}" style="{st}">'
