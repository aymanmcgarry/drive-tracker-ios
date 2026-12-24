import numpy as np,requests,io,pickle,rasterio,math
from PIL import Image
from concurrent.futures import ThreadPoolExecutor as T
import pyarrow.parquet as pq, shapely, networkx as nx
from pyproj import Transformer
from rasterio.warp import reproject,Resampling
from rasterio.transform import from_bounds
R=6378137
def m(lon,lat): return R*np.radians(lon),R*np.log(np.tan(np.pi/4+np.radians(lat)/2))
x0,y0=m(-123.3,37.5);x1,y1=m(-122.05,38.42)
def dem():
  z=12;n=2**z;C=2*math.pi*R
  tx=lambda x:(x/C+.5)*n; ty=lambda y:(.5-y/C)*n
  a,b,c,d=int(tx(x0)),int(tx(x1)),int(ty(y1)),int(ty(y0))
  out=np.zeros(((d-c+1)*256,(b-a+1)*256),'f4')
  def g(k):
    i,j=k;im=np.asarray(Image.open(io.BytesIO(requests.get(f'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{z}/{i}/{j}.png').content)).convert('RGB')).astype('f4')
    out[(j-c)*256:(j-c+1)*256,(i-a)*256:(i-a+1)*256]=im[...,0]*256+im[...,1]+im[...,2]/256-32768
  with T(12) as t: list(t.map(g,[(i,j) for i in range(a,b+1) for j in range(c,d+1)]))
  ext=((a/n-.5)*C,(.5-(d+1)/n)*C,((b+1)/n-.5)*C,(.5-c/n)*C)
  np.savez('dem.npz',z=out,ext=ext);print('dem',out.shape,out.max())
def sat():
  res=16;W,H=int((x1-x0)/res),int((y1-y0)/res);out=np.zeros((3,H,W),'u1')
  for t in('EG','EH'):
    u=f'https://sentinel-cogs.s3.us-west-2.amazonaws.com/sentinel-s2-l2a-cogs/10/S/{t}/2026/3/S2C_10S{t}_20260324_0_L2A/TCI.tif'
    with rasterio.open('/vsicurl/'+u,OVERVIEW_LEVEL=0) as s:
      dst=np.zeros((3,H,W),'u1')
      reproject(s.read(),dst,src_transform=s.transform,src_crs=s.crs,dst_transform=from_bounds(x0,y0,x1,y1,W,H),dst_crs='EPSG:3857',resampling=Resampling.cubic)
    k=dst.max(0)>0;out[:,k]=dst[:,k]
  dst=out
  Image.fromarray(dst.transpose(1,2,0)).save('sat.png');np.save('sat_ext.npy',(x0,y0,x1,y1));print('sat',W,H)
def vec():
  t=pq.read_table('segment.parquet').to_pydict();roads=[]
  for g,s,c,nm,cn in zip(t['geometry'],t['subtype'],t['class'],t['names'],t['connectors']):
    if s!='road':continue
    p=shapely.get_coordinates(shapely.from_wkb(g));X,Y=m(p[:,0],p[:,1])
    roads.append((c,(nm or {}).get('primary'),np.c_[X,Y],[(k['connector_id'],k['at']) for k in cn or []]))
  pickle.dump(roads,open('roads.pkl','wb'))
  for ty in('water','land_use'):
    t=pq.read_table(ty+'.parquet').to_pydict();o=[]
    for g,s,c in zip(t['geometry'],t['subtype'],t['class']):
      g=shapely.from_wkb(g)
      if 'Polygon' in g.geom_type:
        o.append((s,c,[[np.c_[m(*np.array(r.coords)[:,:2].T)] for r in [q.exterior,*q.interiors]] for q in (g.geoms if hasattr(g,'geoms') else [g])]))
    pickle.dump(o,open(ty+'.pkl','wb'));print(ty,len(o),{(a,b) for a,b,_ in o} if ty=='water' else '')
  print('roads',len(roads))
if __name__=='__main__':
  with T(3) as p:
    for f in [p.submit(k) for k in(dem,sat)]:f.result()
