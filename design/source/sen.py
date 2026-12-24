import requests,re
from concurrent.futures import ThreadPoolExecutor as T
B='https://sentinel-cogs.s3.us-west-2.amazonaws.com/'
L=[]
for y in (2026,2025,2024):
  for m in (3,4,5):
    L+=re.findall(r'<Prefix>([^<]*/S2[^<]*)',requests.get(B,params={'list-type':2,'prefix':f'sentinel-s2-l2a-cogs/10/S/EH/{y}/{m}/','delimiter':'/'}).text)
def f(p):
  try:
    j=requests.get(B+p+p.split('/')[-2]+'.json').json()['properties'];return j.get('eo:cloud_cover',99),j.get('s2:nodata_pixel_percentage',99),p
  except Exception as e:return 999,0,p
with T(8) as t:
  for r in sorted(t.map(f,L))[:8]:print(r)
