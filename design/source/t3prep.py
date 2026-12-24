import numpy as np,json,pickle
from PIL import Image,ImageEnhance
from scipy.ndimage import map_coordinates,gaussian_filter
from prep import m
D=np.load('dem.npz');Z,E=D['z'],D['ext'];x0,y0,x1,y1=np.load('sat_ext.npy')
S=Image.open('sat.png')
a=np.asarray(S).astype('f4')/255
a=np.clip(a*1.45,0,1)**.82
g=a.mean(2,keepdims=True);a=np.clip(g+(a-g)*1.35,0,1)
# deepen the sea
h,w=a.shape[:2];ys,xs=np.mgrid[0:h,0:w];X=x0+(xs+.5)/w*(x1-x0);Y=y1-(ys+.5)/h*(y1-y0)
H,W=Z.shape
def el(X,Y):return map_coordinates(Z,[(E[3]-Y)/(E[3]-E[1])*H-.5,(X-E[0])/(E[2]-E[0])*W-.5],order=1,mode='nearest')
nod=a.max(2)<.01;sea=gaussian_filter((el(X,Y)<.8).astype('f4'),1.5)[...,None]
sea[nod]=1
a=a*(1-sea)+sea*(a*.55+np.array([.02,.20,.34])*.6)
Image.fromarray((a*255).astype('u1')).resize((8192,8192),Image.LANCZOS).save('np/tex.jpg',quality=92)
n=1000;gx=np.linspace(x0,x1,n);gy=np.linspace(y1,y0,n);GX,GY=np.meshgrid(gx,gy)
hh=np.maximum(el(GX,GY),0).astype('f4');hh.tofile('np/h.bin')
from mp import smooth
cx,cy=(x0+x1)/2,(y0+y1)/2;o={'w':x1-x0,'h':y1-y0,'n':n,'r':{}}
for k,R in pickle.load(open('routes.pkl','rb')).items():
  P=smooth(R,900 if k in('coast','reyes') else 400,2);z=np.maximum(el(P[:,0],P[:,1]),0);z=gaussian_filter(z,1.5)
  o['r'][k]=np.c_[P[:,0]-cx,P[:,1]-cy,z].round(1).tolist()
json.dump(o,open('np/r.json','w'))
