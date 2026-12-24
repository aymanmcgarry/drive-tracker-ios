import maps
from maps import *
import maps as M
o=[]
def a(n,la,lo,km,h,k,**kw):o.append((n,la,lo,km,780,h*2,sg,k,kw))
yl=dict(c='#0B7A46',w=17,case='#FFFFFF');gr=dict(c='#8F9A96',w=9,case='#FFFFFF');g=lambda w=8:dict(c='#0B7A46',w=w,case='#FFFFFF')
on=['Point Reyes','Novato','Fairfax','Bolinas']
la,lo,cut=at('coast',.012)
a('h0',la-.002,lo,5,480,[(cut,yl)],roadsc=.8)
a('h9',37.90,-122.63,56,844,[(k,g()) for k in TEN],only=on)
a('h11',37.90,-122.63,56,844,[('reyes',gr)]+[(k,g()) for k in TEN if k!='coast']+[('coast',g())],only=on)
a('h21',37.90,-122.63,56,844,[(k,gr) for k in RT if k not in TEN]+[(k,g()) for k in TEN],only=on)
P=smooth(RT['tam'],400,1);c=(P.min(0)+P.max(0))/2;R=6378137
clat=math.degrees(2*math.atan(math.exp(c[1]/R))-math.pi/2);clon=math.degrees(c[0]/R);sp=(P.max(0)-P.min(0))/1000
km=max(sp[0]*.8*1.45,sp[1]*.8*390/400*1.4);print(sp,km)
a('h6',clat-.003,clon,km,480,[('tam',yl)],roadsc=.8)
a('hc',37.878,-122.572,36,488,[('coast',dict(c='#0B7A46',w=19,case='#FFFFFF'))],only=NN)
if __name__=='__main__':
  with PE(4) as p:list(p.map(run,o))
