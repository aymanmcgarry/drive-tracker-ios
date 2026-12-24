import sys,os,time,pyarrow.dataset as ds,pyarrow.parquet as pq,pyarrow.compute as pc
from pyarrow import fs
t0=time.time()
s=fs.S3FileSystem(anonymous=True,region='us-west-2',proxy_options=os.environ.get('HTTPS_PROXY') or None)
th,ty=sys.argv[1:3]
x0,y0,x1,y1=-123.05,37.68,-122.33,38.15
d=ds.dataset(f'overturemaps-us-west-2/release/2026-12-16.0/theme={th}/type={ty}/',filesystem=s,format='parquet')
f=(pc.field('bbox','xmin')<x1)&(pc.field('bbox','xmax')>x0)&(pc.field('bbox','ymin')<y1)&(pc.field('bbox','ymax')>y0)
cols=[c for c in ['id','geometry','bbox','names','class','subtype','connectors','road_flags'] if c in d.schema.names]
t=d.to_table(columns=cols,filter=f); pq.write_table(t,ty+'.parquet'); print(ty,t.num_rows,time.time()-t0)
