import sys,json,subprocess
from mp import *
from concurrent.futures import ProcessPoolExecutor as PE
G=['#FF5A1F','#FF2D7A','#7A2BFF']
V=['#FF4A1C','#1F6BFF','#00A877','#FF2D7A','#7A2BFF','#FFB000']
SP=['#2E6BFF','#18D9C2','#FFE14A','#FF5A3C']
sg=dict(land='#F1F4EF',park='#CDE8C6',wat='#A8D4F5',case='#D5DBD3',road='#FFFFFF',hwy='#FFD95E',hcase='#DDB23A',lab='#23402F',wl='#2F6FA8',halo='#FFFFFF',shade=.16)
def at(k,f):
  P=smooth(RT[k],2000,1);x,y=P[int(1999*f)];R=6378137;return math.degrees(2*math.atan(math.exp(y/R))-math.pi/2),math.degrees(x/R),P[:int(1999*f)+1]
NN='San Francisco,Fairfax,San Rafael,Mill Valley,Stinson Beach,Muir Beach,Sausalito,Pacific Ocean,Mt Tamalpais'.split(',');C0=(37.895,-122.572)
TEN='tam work heads tib muir sau ggp twin bay coast'.split()
def J():
  o=[]
  def a(n,la,lo,km,h,st,r,**k):o.append((n,la,lo,km,780,h*2,st,r,k))
  la,lo,cut=at('coast',.33)
  coast=lambda **k:[('coast',k)]
  allc=[(k,dict(c=c,w=8,case='#FFFFFF')) for k,c in zip(RT,V*6)]
  a('r1',37.878,-122.572,33,560,'light',coast(c=G,w=17,case='#FFFFFF'),only=NN)
  a('r2',la-.004,lo,7.5,560,'light',[(cut,dict(c='#FF3E5F',w=20,case='#FFFFFF'))],roadsc=.8)
  a('r3',37.905,-122.572,33,470,'light',coast(c=G,w=17,case='#FFFFFF'),only=NN)
  a('r4',37.885,-122.63,56,844,'light',allc,only=['Point Reyes','Novato','Fairfax','Bolinas'])
  old=[(k,dict(c='#B9B4C6',w=5,case='#FFFFFF')) for k in RT if k not in TEN]
  a('r5',37.93,-122.63,56,480,'mist',old+[(k,dict(c=G if k=='coast' else '#FF2D7A',w=9,case='#FFFFFF')) for k in TEN],labels=False)
  yl=dict(c='#0B7A46',w=17,case='#FFFFFF')
  a('g1',37.905,-122.572,33,480,sg,coast(**yl),only=NN);a('g2',la-.004,lo,7.5,470,sg,[(cut,yl)],roadsc=.8)
  a('g3',37.905,-122.572,33,400,sg,coast(**yl),only=NN)
  a('g4',37.90,-122.63,56,844,sg,[(k,dict(c='#0B7A46',w=8,case='#FFFFFF')) for k in RT],only=['Point Reyes','Novato','Fairfax','Bolinas'])
  a('p1',37.878,-122.572,33,600,'plum',coast(speed=SP,w=14),only=NN)
  a('p2',la-.012,lo,8.5,844,'plum',[(cut,dict(speed=SP,w=20))],roadsc=.8)
  a('p3',37.905,-122.572,33,440,'plum',coast(speed=SP,w=14),only=NN)
  a('p4',37.885,-122.63,56,844,'plum',[(k,dict(speed=SP,w=7)) for k in RT],only=['Point Reyes','Novato','Fairfax','Bolinas'])
  a('p5',37.93,-122.63,56,460,'plum',[(k,dict(c='#6B4A96',w=4)) for k in RT if k not in TEN]+[(k,dict(speed=SP,w=9)) for k in TEN],labels=False)
  return o
def run(j):
  n,la,lo,km,W,H,st,r,k=j;im,_,_=draw(la,lo,km,W,H,st,r,textsz=24,**k);from PIL import Image
  Image.fromarray(im.toarray(colorType=skia.kRGBA_8888_ColorType)).convert('RGB').save(f'img/{n}.jpg',quality=92)
if __name__=='__main__':
  js=[j for j in J() if len(sys.argv)<2 or j[0] in sys.argv[1:]]
  with PE(4) as p:list(p.map(run,js))
