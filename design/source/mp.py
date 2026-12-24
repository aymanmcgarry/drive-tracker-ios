import pickle,numpy as np,skia,math
from prep import m
roads=pickle.load(open('roads.pkl','rb'));RT=pickle.load(open('routes.pkl','rb'))
BB=[(r[2].min(0),r[2].max(0)) for r in roads];BB=np.array([[a[0],a[1],b[0],b[1]] for a,b in BB])
water=pickle.load(open('water.pkl','rb'));land=pickle.load(open('land_use.pkl','rb'))
def pbb(ps): 
  a=np.vstack([p[0] for p in ps]);return np.r_[a.min(0),a.max(0)]
WB=np.array([pbb(w[2]) for w in water]);LB=np.array([pbb(w[2]) for w in land])
C=lambda h,a=255:skia.Color(int(h[1:3],16),int(h[3:5],16),int(h[5:7],16),a)
ST=dict(
 light=dict(land='#F4F2EC',park='#CFE9BE',wat='#9FDCF5',case='#D9D5CB',road='#FFFFFF',hwy='#FFE08A',hcase='#EDC65A',lab='#4B4A46',wl='#2F87A8',halo='#FFFFFF',shade=.16),
 mist=dict(land='#F6F7FB',park='#E3F1E4',wat='#D3E6FB',case='#E3E6EE',road='#FFFFFF',hwy='#E9ECF5',hcase='#D3D8E6',lab='#667089',wl='#7FA3CC',halo='#FFFFFF',shade=.13),
 dark=dict(land='#20222C',park='#1D2D2B',wat='#10131C',case='#20222C',road='#383C4A',hwy='#565C70',hcase='#20222C',lab='#A9AFC2',wl='#56607A',halo='#14161E',shade=.3),
 plum=dict(land='#2A1445',park='#34195A',wat='#170A2B',case='#2A1445',road='#4B2B78',hwy='#6E42A8',hcase='#2A1445',lab='#CDB6EE',wl='#6F51A0',halo='#1D0D33',shade=.4),
 cobalt=dict(land='#2347F5',park='#1D3EE6',wat='#1530C4',case='#2347F5',road='#5774FF',hwy='#8BA0FF',hcase='#2347F5',lab='#DCE3FF',wl='#8FA4FF',halo='#1D3BDB',shade=.25),
)
PL=[('Sausalito',37.859,-122.4853,0),('Mill Valley',37.906,-122.545,0),('Stinson Beach',37.9005,-122.644,0),('Bolinas',37.909,-122.686,0),('Fairfax',37.987,-122.589,0),('San Rafael',37.9735,-122.531,0),('San Francisco',37.7749,-122.431,1),('Point Reyes',38.069,-122.807,0),('Olema',38.041,-122.788,2),('Nicasio',38.062,-122.699,2),('Muir Beach',37.8606,-122.5757,2),('Tiburon',37.8735,-122.456,2),('Novato',38.107,-122.57,0),('Berkeley',37.8715,-122.273,1),('Daly City',37.687,-122.47,0),('Richmond',37.936,-122.348,0),('Mt Tamalpais',37.9235,-122.5965,2),('Pacific Ocean',37.80,-122.72,3)]
D=np.load('dem.npz');DZ,DE=D['z'],D['ext']
def path(P,closed=False):
  p=skia.Path();p.addPoly([skia.Point(float(a),float(b)) for a,b in P],closed);return p
def simp(P,t=.6):
  k=[0]
  for i in range(1,len(P)):
    if abs(P[i]-P[k[-1]]).max()>=t:k.append(i)
  if k[-1]!=len(P)-1:k.append(len(P)-1)
  return P[k]
def smooth(P,n=1200,s=6):
  d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))];u=np.linspace(0,d[-1],n);Q=np.c_[np.interp(u,d,P[:,0]),np.interp(u,d,P[:,1])]
  from scipy.ndimage import gaussian_filter1d as g
  a,b=Q[0].copy(),Q[-1].copy();Q=np.c_[g(Q[:,0],s,mode='nearest'),g(Q[:,1],s,mode='nearest')];Q[0],Q[-1]=a,b;return Q
def speed(P):
  P=smooth(P,900,2);v=np.diff(P,axis=0);a=np.unwrap(np.arctan2(v[:,1],v[:,0]));k=np.abs(np.gradient(a))
  from scipy.ndimage import gaussian_filter1d as g
  s=1/(1+9*g(k,9));s=(s-s.min())/(np.ptp(s)+1e-9);return P,np.r_[s,s[-1]]
def lerp(cs,t):
  cs=np.array([[int(c[i:i+2],16) for i in(1,3,5)] for c in cs],float);x=np.clip(t,0,1)*(len(cs)-1);i=min(int(x),len(cs)-2);f=x-i;r=cs[i]*(1-f)+cs[i+1]*f;return skia.Color(*[int(q) for q in r])
def shade(cv,T,W,H,x0,y1,sc,al,bg=None):
  h,w=DZ.shape;res=(DE[2]-DE[0])/w
  gy,gx=np.gradient(DZ,res);L=(-gx*.7+gy*.7)*1.6;L=np.where(DZ>1,L,0);a=np.clip(np.abs(L),0,1)*al*255
  im=np.zeros((h,w,4),'u1');v=np.where(L>0,0,255).astype('u1')
  im[...,0]=im[...,1]=im[...,2]=(v*(a/255)).astype('u1');im[...,3]=a.astype('u1')
  I=skia.Image.fromarray(im.copy(),colorType=skia.kRGBA_8888_ColorType)
  cv.drawImageRect(I,skia.Rect((DE[0]-x0)*sc,(y1-DE[3])*sc,(DE[2]-x0)*sc,(y1-DE[1])*sc),skia.SamplingOptions(skia.CubicResampler.Mitchell()))
def draw(lat,lon,wkm,W,H,style,routes=[],labels=True,out=None,roadsc=1.,marks=[],lw=None,textsz=26,only=None):
  """routes: list of (key, dict(c=color|list, w=px, case=color, a=alpha, speed=list))"""
  s=ST[style] if isinstance(style,str) else style
  cx,cy=m(lon,lat);wm=wkm*1000/math.cos(math.radians(lat));sc=W/wm;x0,y1=cx-wm/2,cy+H/sc/2;x1,y0=x0+wm,y1-H/sc
  T=lambda P:np.c_[(P[:,0]-x0)*sc,(y1-P[:,1])*sc]
  sf=skia.Surface(W,H);cv=sf.getCanvas();cv.clear(C(s['land']))
  vis=lambda B:np.where((B[:,0]<x1)&(B[:,2]>x0)&(B[:,1]<y1)&(B[:,3]>y0))[0]
  P=lambda c,w=0,a=255:skia.Paint(AntiAlias=True,Color=C(c,a),Style=skia.Paint.kStroke_Style if w else skia.Paint.kFill_Style,StrokeWidth=w,StrokeCap=skia.Paint.kRound_Cap,StrokeJoin=skia.Paint.kRound_Join)
  def poly(ps,c):
    p=skia.Path()
    for rings in ps:
      for r in rings:
        q=simp(T(r),.5)
        if len(q)>2:p.addPath(path(q,True))
    p.setFillType(skia.PathFillType.kEvenOdd);cv.drawPath(p,P(c))
  for i in vis(LB):
    a,b,ps=land[i]
    if a in('park','protected','recreation') or b in('forest','grass','nature_reserve','national_park','golf_course','park'):
      if a!='protected' or 'marine' not in str(b):poly(ps,s['park'])
  shade(cv,T,W,H,x0,y1,sc,s['shade'])
  for i in vis(WB):
    a,b,ps=water[i]
    if a in('ocean','lake','reservoir','river','water','physical') and b not in('swimming_pool',):poly(ps,s['wat'])
  mpp=1/sc
  wd={'motorway':3.4,'trunk':3.1,'primary':2.5,'secondary':2.1,'tertiary':1.6,'residential':.95,'unclassified':1.1,'living_street':.8}
  z=roadsc*max(.75,min(6,(30/mpp)**.6))*W/900
  lv=lambda c:{'residential':mpp<34,'unclassified':mpp<60,'living_street':mpp<15}.get(c,True)
  idx=vis(BB);sel=[(roads[i][0],simp(T(roads[i][2]))) for i in idx if roads[i][0] in wd and lv(roads[i][0])]
  od=['living_street','residential','unclassified','tertiary','secondary','primary','trunk','motorway'];sel.sort(key=lambda r:od.index(r[0]))
  hw=('motorway','trunk')
  for k in(0,1):
    g={}
    for c,p in sel:g.setdefault(c,skia.Path()).addPath(path(p))
    for c in od:
      if c in g:
        w=wd[c]*z
        if k==0:cv.drawPath(g[c],P(s['hcase'] if c in hw else s['case'],w+1.6*W/900+w*.25))
        else:cv.drawPath(g[c],P(s['hwy'] if c in hw else s['road'],w))
  ends={}
  for key,o in routes:
    R=RT[key] if isinstance(key,str) else key
    q=T(R);w=o.get('w',10)
    if o.get('speed'):
      Q,v=speed(R);q=T(Q)
      if o.get('case'):cv.drawPath(path(q),P(o['case'],w*1.7))
      for i in range(len(q)-1):cv.drawLine(*map(float,q[i]),*map(float,q[i+1]),skia.Paint(AntiAlias=True,Color=lerp(o['speed'],v[i]),StrokeWidth=w,StrokeCap=skia.Paint.kRound_Cap))
    else:
      q=simp(q,1.2)
      if o.get('glow'):
        pp=P(o['glow'],w*2.6,150);pp.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle,w*1.1));cv.drawPath(path(q),pp)
      if o.get('case'):cv.drawPath(path(q),P(o['case'],w*1.65))
      if isinstance(o['c'],str):cv.drawPath(path(q),P(o['c'],w,o.get('a',255)))
      else:
        q=T(smooth(R,1400,1.5));n=len(q)
        if o.get('upto'):q=q[:int(n*o['upto'])]
        for i in range(len(q)-1):cv.drawLine(*map(float,q[i]),*map(float,q[i+1]),skia.Paint(AntiAlias=True,Color=lerp(o['c'],i/n),StrokeWidth=w,StrokeCap=skia.Paint.kRound_Cap))
    ends[str(key)[:9]]=(q[0],q[-1])
  if labels:
    tf=skia.Typeface('Inter',skia.FontStyle(600,5,skia.FontStyle.kUpright_Slant))
    for n,la,lo,k in PL:
      if only and n not in only:continue
      x,y=T(np.array([m(lo,la)]))[0]
      if not(60<x<W-60 and 30<y<H-30):continue
      f=skia.Font(tf,textsz*{0:1,1:1.35,2:.85,3:1.1}[k]);w=f.measureText(n)
      x=min(max(x-w/2,8),W-w-8)
      if k!=3:cv.drawString(n,x,y,f,P(s['halo'],textsz*.22,225))
      cv.drawString(n,x,y,f,P(s['wl'] if k==3 else s['lab']))
  im=sf.makeImageSnapshot()
  if out:im.save(out,skia.kPNG)
  return im,ends,T
if __name__=='__main__':
  import time;t=time.time()
  draw(37.895,-122.575,34,1170,1500,'light',[('coast',dict(c=['#FF5A1F','#FF2D7A','#7A2BFF'],w=15,case='#FFFFFF'))],out='a.png');print(time.time()-t)
  draw(37.895,-122.575,34,1170,1500,'plum',[('coast',dict(speed=['#3D7BFF','#22E0C0','#FFE14A','#FF5A3C'],w=13))],out='b.png')
  draw(37.92,-122.65,62,1170,1500,'cobalt',[(k,dict(c='#FFD21F',w=6)) for k in RT],out='c.png')
  draw(37.92,-122.65,62,1170,1500,'mist',[(k,dict(c=c,w=7)) for k,c in zip(RT,['#FF4A1C','#1F6BFF','#00A877','#FF2D7A','#7A2BFF','#FFB000']*6)],out='d.png');print(time.time()-t)
