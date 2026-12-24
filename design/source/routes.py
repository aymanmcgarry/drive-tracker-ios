import pickle,numpy as np,networkx as nx,json
from prep import m
from scipy.spatial import cKDTree
roads=pickle.load(open('roads.pkl','rb'))
cost={'motorway':.45,'trunk':.55,'primary':.6,'secondary':.7,'tertiary':.85,'residential':1.6,'unclassified':1.0,'living_street':3}
G=nx.Graph();pos={}
for c,n,P,cn in roads:
  if c not in cost or len(cn)<2:continue
  d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]
  if d[-1]<=0:continue
  cn=sorted(cn,key=lambda k:k[1])
  for (a,s),(b,e) in zip(cn,cn[1:]):
    i,j=s*d[-1],e*d[-1]
    if j<=i:continue
    pt=lambda q:np.array([np.interp(q,d,P[:,0]),np.interp(q,d,P[:,1])])
    seg=np.vstack([pt(i),P[(d>i)&(d<j)],pt(j)])
    w=(j-i)*cost[c]
    if G.has_edge(a,b) and G[a][b]['w']<=w:continue
    G.add_edge(a,b,w=w,g=seg,a=a);pos[a]=seg[0];pos[b]=seg[-1]
cc=max(nx.connected_components(G),key=len);G=G.subgraph(cc);ids=list(G);K=cKDTree([pos[i] for i in ids])
def route(*ll):
  ns=[ids[K.query(m(lo,la))[1]] for la,lo in ll];out=[]
  for s,t in zip(ns,ns[1:]):
    p=nx.shortest_path(G,s,t,weight='w')
    for a,b in zip(p,p[1:]):
      e=G[a][b];g=e['g'] if e['a']==a else e['g'][::-1];out.append(g)
  return np.vstack(out)
home=(37.7935,-122.4395)
S=dict(
coast=[home,(37.8080,-122.4750),(37.8325,-122.4805),(37.8800,-122.5160),(37.8606,-122.5750),(37.8990,-122.6420),(37.9365,-122.6970),(37.9480,-122.6480),(37.9870,-122.5880),(37.9430,-122.5130),(37.8325,-122.4805),home],
tam=[(37.9060,-122.5470),(37.9040,-122.6040),(37.9110,-122.6130),(37.9270,-122.5800)],
reyes=[(37.9870,-122.5880),(38.0410,-122.7880),(38.0690,-122.8070),(38.0620,-122.6990),(38.0250,-122.6400),(37.9870,-122.5880)],
light=[(38.0410,-122.7880),(38.0980,-122.8560),(38.0440,-122.9890)],
heads=[home,(37.8325,-122.4805),(37.8290,-122.4990),(37.8240,-122.5290),(37.8330,-122.4830)],
ocean=[home,(37.7800,-122.5130),(37.7350,-122.5060),(37.7080,-122.4850)],
work=[home,(37.7890,-122.3970)],work2=[home,(37.7650,-122.4190),(37.7600,-122.3890)],
bay=[home,(37.8000,-122.3700),(37.8520,-122.3000)],
twin=[home,(37.7540,-122.4470),(37.7400,-122.4560)],
airport=[(37.7650,-122.4190),(37.6900,-122.3950)],
tib=[(37.8800,-122.5160),(37.8740,-122.4560)],
rafael=[(37.9430,-122.5130),(37.9740,-122.5270),(38.0070,-122.5400),(38.0230,-122.5950),(38.0620,-122.6990)],
novato=[(37.9740,-122.5270),(38.1070,-122.5690)],rich=[(37.9430,-122.5130),(37.9360,-122.4000),(37.9150,-122.3700)],
tomales=[(38.0690,-122.8070),(38.1400,-122.8800)],bol=[(37.9365,-122.6970),(37.9090,-122.6860)],
muir=[(37.8606,-122.5750),(37.8920,-122.5710),(37.9040,-122.6040)],
ggp=[home,(37.7690,-122.4830),(37.7690,-122.5100)],mission=[(37.7650,-122.4190),(37.7330,-122.4060),(37.7080,-122.4500)],
sau=[(37.8325,-122.4805),(37.8590,-122.4850),(37.8800,-122.5160)])
o={}
for k,v in S.items():
  try:o[k]=route(*v);d=np.hypot(*np.diff(o[k],axis=0).T).sum()*np.cos(np.radians(37.9))/1609;print(k,round(d,1),'mi',len(o[k]))
  except Exception as e:print(k,'ERR',e)
pickle.dump(o,open('routes.pkl','wb'))
