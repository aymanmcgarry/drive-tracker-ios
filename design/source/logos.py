from lib import *
def S(b,defs=''): return f'<svg viewBox="0 0 1024 1024" xmlns="http://www.w3.org/2000/svg" width="100%" height="100%" style="display:block"><defs>{defs}</defs>{b}</svg>'
def lg(i,cs,x2=0,y2=1): return f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}">'+''.join(f'<stop offset="{k/(len(cs)-1)}" stop-color="{c}"/>' for k,c in enumerate(cs))+'</linearGradient>'

def taper(pts,w0,w1,n=160):
  from scipy.interpolate import CubicSpline
  pts=np.array(pts,float);t=np.linspace(0,1,len(pts));cs=CubicSpline(t,pts);u=np.linspace(0,1,n);P=cs(u);T=cs(u,1);N=np.c_[-T[:,1],T[:,0]]/np.hypot(*T.T)[:,None];w=(w0+(w1-w0)*u**.8)[:,None]/2
  Q=np.r_[P+N*w,(P-N*w)[::-1]];return 'M'+'L'.join(f'{x:.1f} {y:.1f}' for x,y in Q)+'Z'
rd=taper([(330,1120),(520,850),(770,690),(560,520),(330,410),(500,290),(600,205),(612,120)],330,30)
A=S(f'<rect width="1024" height="1024" fill="url(#a1)"/><path d="{rd}" fill="#fff" stroke="#fff" stroke-width="8" stroke-linejoin="round"/>',lg('a1',['#7A2BFF','#FF2D7A','#FF6A1F'],.35,1))
bp='M-60 760C140 900 330 860 380 690S330 420 470 300s330-40 300 130-60 270 60 330 200 10 300-60'
B=S('<rect width="1024" height="1024" fill="#1B2BFF"/><g fill="none" stroke-linecap="round" stroke-linejoin="round">'+''.join(f'<path d="{bp}" stroke="{c}" stroke-width="{w}"/>' for w,c in[(500,'#5B2BFF'),(384,'#B01FE6'),(274,'#FF2E8A'),(170,'#FF8A1F'),(70,'#FFF3D6')])+'</g>')
# C: one road drawing an R, land and sea
R='M336 850V236h206a176 176 0 010 352H336M520 588c150 20 90 180 210 262'
C=S(f'<rect width="1024" height="1024" fill="#0A5B8C"/><path d="M1024 0H470c-60 120 70 190 30 320-34 112-190 120-210 260-18 128 90 190 60 300-12 60-50 100-60 144h734z" fill="#1F8A3E"/><path d="M1024 0H760c-60 130 60 220 10 350-40 104-170 150-170 280 0 150 110 230 80 394h344z" fill="#166B31"/><path d="M470 0c-60 120 70 190 30 320-34 112-190 120-210 260-18 128 90 190 60 300-12 60-50 100-60 144" fill="none" stroke="#F4E3B2" stroke-width="16"/><path d="{R}" fill="none" stroke="#0B2E3A" stroke-opacity=".35" stroke-width="124" stroke-linejoin="round" stroke-linecap="round" transform="translate(10 18)"/><path d="{R}" fill="none" stroke="#FFD21F" stroke-width="116" stroke-linejoin="round" stroke-linecap="round"/>')

dm=lambda q,r:f'<rect x="{512-q}" y="{512-q}" width="{2*q}" height="{2*q}" rx="{r}" transform="rotate(45 512 512)"'
wr=taper([(512,800),(508,730),(430,640),(460,545),(570,480),(590,390),(516,300),(512,226)],88,88)
D_=S('<rect width="1024" height="1024" fill="#0B7A46"/>'+dm(318,70)+' fill="#0A1F16" opacity=".28" />'.replace('/>','/>')+dm(312,66)+' fill="#FFC800"/>'+dm(284,46)+' fill="none" stroke="#14120A" stroke-width="16"/>'+'<path d="M512 806C512 700 420 660 420 580S604 470 604 390 512 300 512 218" fill="none" stroke="#14120A" stroke-width="88"/>')
R4=[(-420,900),(-60,930),(260,830),(420,610),(580,390),(790,180),(1110,90),(1450,120)]
def lane(o,c):
  from scipy.interpolate import CubicSpline
  p=np.array(R4,float);cs=CubicSpline(np.linspace(0,1,len(p)),p);u=np.linspace(0,1,300);P=cs(u);T=cs(u,1);N=np.c_[-T[:,1],T[:,0]]/np.hypot(*T.T)[:,None];Q=P+N*o
  return '<path d="M'+'L'.join(f'{x:.1f} {y:.1f}' for x,y in Q)+f'" fill="none" stroke="{c}" stroke-width="104"/>'
E_=S('<rect width="1024" height="1024" fill="#2A0F52"/>'+lane(-204,'#FF5A3C')+lane(-68,'#FFC21F')+lane(68,'#19D3B5')+lane(204,'#3D7BFF'))
L=[('A','Open road',A,'A white road running to the horizon on hot color.'),('B','Echo',B,'A route with color spreading out from it, like a print.'),('C','Coast road',C,'A yellow road draws the R where land meets sea.'),('D','Winding road',D_,'The yellow road sign every driver knows.'),('E','Four lanes',E_,'Four bright lanes taking the same corner.')]
def icon(svg,s,r=.225): return f'<div style="width:{s}px;height:{s}px;border-radius:{s*r}px;overflow:hidden;flex:none;box-shadow:0 {s*.06}px {s*.16}px -{s*.05}px #0005">{svg}</div>'
