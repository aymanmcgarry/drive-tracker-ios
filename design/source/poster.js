const W=360,H=540
const C={green:'#0B7A46',blue:'#1257D6',brown:'#7A4A1E',red:'#D9291C',yellow:'#FFC800',gray:'#666E6B',ink:'#14120A',quiet:'#5A574C',paper:'#EFEDE4'}
function decode(t){let i=0,la=0,lo=0,p=[];const n=()=>{let r=0,s=0,b;do{b=t.charCodeAt(i++)-63;r+=(b&31)*2**s;s+=5}while(b>=32);return r&1?-((r+1)/2):r/2};while(i<t.length){la+=n();lo+=n();p.push([la/1e5,lo/1e5])}return p}
function fit(paths,w,h){const m=paths[0][0][0],q=Math.cos(m*Math.PI/180);const f=paths.map(p=>p.map(a=>[a[1]*q,-a[0]]));const X=f.flat().map(a=>a[0]),Y=f.flat().map(a=>a[1]);
 const x0=Math.min(...X),x1=Math.max(...X),y0=Math.min(...Y),y1=Math.max(...Y);const s=Math.min(w/Math.max(x1-x0,1e-6),h/Math.max(y1-y0,1e-6));return f.map(p=>p.map(a=>[(a[0]-(x0+x1)/2)*s+w/2,(a[1]-(y0+y1)/2)*s+h/2]))}
function P(c){return{
 rect(col,x,y,w,h,r=0){c.fillStyle=col;c.beginPath();c.roundRect(x,y,w,h,r);c.fill()},
 frame(col,x,y,w,h,r,lw){c.strokeStyle=col;c.lineWidth=lw;c.beginPath();c.roundRect(x,y,w,h,r);c.stroke()},
 lines(L,col,lw,x=0,y=0,dash=[]){c.strokeStyle=col;c.lineWidth=lw;c.lineJoin=c.lineCap='round';if(dash.length)c.lineCap='butt';c.setLineDash(dash);c.beginPath();for(const p of L)p.forEach((a,i)=>c[i?'lineTo':'moveTo'](a[0]+x,a[1]+y));c.stroke();c.setLineDash([])},
 text(t,x,y,size,col,w=0,al='left',face='XB'){c.font=`${size}px ${face}`;while(w&&c.measureText(t).width>w&&size>8){size-=.5;c.font=`${size}px ${face}`}c.fillStyle=col;c.textAlign=al;c.textBaseline='alphabetic';c.fillText(t,x,y);return c.measureText(t).width}}}
const num=d=>{const v=d/1609.344;return v>=99.95?Math.round(v).toLocaleString():v.toFixed(1)}
function logo(c,x,y,s){const p=P(c);p.rect(C.green,x,y,s,s,s*.225);c.save();c.translate(x+s/2,y+s/2);c.rotate(Math.PI/4);p.rect(C.yellow,-s*.305,-s*.305,s*.61,s*.61,s*.07);c.restore();c.save();c.translate(x+s/2,y+s*.22);const a=(u,v)=>[u*s*.56,v*s*.56];c.beginPath();c.moveTo(...a(0,1));c.bezierCurveTo(...a(0,.82),...a(-.16,.75),...a(-.16,.61));c.bezierCurveTo(...a(-.16,.47),...a(.16,.43),...a(.16,.29));c.bezierCurveTo(...a(.16,.16),...a(0,.14),...a(0,0));c.strokeStyle=C.ink;c.lineWidth=s*.086;c.lineCap='butt';c.stroke();c.restore()}
// m: {name,year,first(weekday 0-6),days,drives:[{name,day,meters,path}],meters,hours}
const styles={
 guide(c,m){const p=P(c);p.rect(C.green,0,0,W,H);p.frame('#fff',12,12,336,516,22,4)
  p.text(m.name,32,72,46,'#fff',220);p.text(m.year,328,71,24,'#fff',0,'right','B')
  p.lines(fit(m.drives.map(d=>d.path),276,262),'#fff',4,42,100)
  p.rect('#fff',32,392,296,3)
  p.text('Miles',32,434,30,'#fff',0,'left','B');p.text(num(m.meters),328,434,30,'#fff',200,'right','B')
  p.text('Drives',32,468,30,'#fff',0,'left','B');p.text(''+m.drives.length,328,468,30,'#fff',0,'right','B')
  p.text('Hours',32,502,30,'#fff',0,'left','B');p.text(m.hours,328,502,30,'#fff',0,'right','B')},
 night(c,m){const p=P(c);p.rect('#0B0D12',0,0,W,H)
  const L=fit(m.drives.map(d=>d.path),268,300);p.lines(L,'#3A3F49',13,46,112);p.lines(L,'#23262E',10,46,112);p.lines(L,C.yellow,1.8,46,112,[7,6])
  p.text(num(m.meters)+' miles',24,62,42,C.yellow,312);p.text('after '+m.drives.length+(m.drives.length==1?' drive':' drives'),24,88,19,'#fff',0,'left','B')
  p.text(m.name,24,496,34,'#fff',230);p.text(m.year,24,518,16,'#B9BDC6',0,'left','B');logo(c,296,478,40)},
 trail(c,m){const p=P(c);p.rect(C.brown,0,0,W,H);p.frame('#F6EBD6',12,12,336,516,10,3)
  p.text(m.name+' '+m.year,180,60,32,'#F6EBD6',300,'center')
  const D=[...m.drives].sort((a,b)=>b.meters-a.meters).slice(0,12),n=D.length,cols=n<=1?1:n<=4?2:3,rows=Math.ceil(n/cols),gw=304,gh=376,g=10,cw=(gw-g*(cols-1))/cols,ch=(gh-g*(rows-1))/rows
  D.forEach((d,i)=>{const row=Math.floor(i/cols),inRow=row==rows-1?n-cols*(rows-1):cols,x=28+(gw-inRow*cw-(inRow-1)*g)/2+(i%cols)*(cw+g),y=80+row*(ch+g);p.rect('#F6EBD6',x,y,cw,ch,8);p.lines(fit([d.path],cw-26,ch-44),C.brown,3,x+13,y+12);p.text(num(d.meters),x+cw/2,y+ch-9,15,C.brown,cw-10,'center')})
  p.text(num(m.meters)+' miles, '+m.drives.length+(m.drives.length==1?' drive':' drives'),180,500,23,'#F6EBD6',300,'center')},
 calendar(c,m){const p=P(c);p.rect('#fff',0,0,W,H);p.rect(C.red,0,0,W,96);p.text(m.name,24,66,46,'#fff',230);p.text(m.year,336,65,24,'#fff',0,'right','B')
  const cw=312/7,rows=Math.ceil((m.first+m.days)/7),ch=Math.min(58,318/rows);['S','M','T','W','T','F','S'].forEach((d,i)=>p.text(d,24+cw*(i+.5),122,14,C.quiet,0,'center','B'))
  for(let d=1;d<=m.days;d++){const k=m.first+d-1,x=24+(k%7)*cw,y=132+Math.floor(k/7)*ch,D=m.drives.filter(e=>e.day==d);if(D.length){p.rect(C.red,x+2,y+2,cw-4,ch-4,7);p.lines(fit(D.map(e=>e.path),cw-18,ch-18),'#fff',2.2,x+9,y+9)}else p.text(''+d,x+cw/2,y+ch/2+5,14,'#A9A69B',0,'center','B')}
  p.rect(C.ink,24,464,312,3);p.text(num(m.meters)+' miles',24,502,30,C.ink,220);p.text(m.drives.length+(m.drives.length==1?' drive':' drives'),24,522,15,C.quiet,0,'left','B');logo(c,296,480,40)},
 roadwork(c,m){const p=P(c);p.rect('#F07C00',0,0,W,H);const O='#F07C00'
  c.save();c.beginPath();c.rect(0,0,W,34);c.rect(0,H-34,W,34);c.clip();c.fillStyle=C.ink;for(let x=-60;x<W+60;x+=44){for(const y of [0,H-34]){c.beginPath();c.moveTo(x,y+34);c.lineTo(x+34,y);c.lineTo(x+56,y);c.lineTo(x+22,y+34);c.fill()}}c.restore()
  c.save();c.translate(180,236);c.rotate(Math.PI/4);p.rect(C.ink,-122,-122,244,244,22);p.rect(O,-116,-116,232,232,17);p.frame(C.ink,-107,-107,214,214,11,4);c.restore()
  p.lines(fit(m.drives.map(d=>d.path),158,158),C.ink,4,101,157)
  p.text(m.name.toUpperCase(),24,456,40,C.ink,240);p.text(m.year,336,455,24,C.ink,0,'right','B');p.text('Road work done: '+num(m.meters)+' miles',24,484,19,C.ink,312,'left','B')},
 sunset(c,m){const p=P(c);['#FFD166','#FFB347','#FB8B3C','#EF5D3C','#C93A4B','#8C2A54'].forEach((k,i)=>p.rect(k,0,i*62,W,63));p.rect('#3B1D3F',0,372,W,168)
  c.fillStyle='#FFF3D6';c.beginPath();c.arc(180,262,110,Math.PI,0);c.lineTo(290,372);c.lineTo(70,372);c.fill()
  ;[300,322,342,359].forEach((y,i)=>p.rect(['#C93A4B','#8C2A54','#8C2A54','#8C2A54'][i],60,y,240,5+i*1.5))
  const L=fit(m.drives.map(d=>d.path),250,250);p.lines(L,'#3B1D3F',5,55,72)
  p.text(m.name,24,436,48,'#FFD166',312);p.text(num(m.meters)+' miles on the road',24,466,20,'#FFF3D6',312,'left','B');p.text(m.year,24,510,18,'#FFB347',0,'left','B');logo(c,296,480,40)},
 longroad(c,m){const p=P(c);p.rect('#CFE3EE',0,0,W,H);p.rect('#8DB36B',0,118,W,H)
  c.fillStyle='#3B3F42';c.beginPath();c.moveTo(14,H);c.lineTo(84,118);c.lineTo(100,118);c.lineTo(170,H);c.fill()
  c.fillStyle='#fff';for(let i=0;i<9;i++){const a=118+422*((i/9)**1.6),b=118+422*(((i+.5)/9)**1.6),w=y=>(y-118)/422*7+1;c.beginPath();c.moveTo(92-w(a)/2,a);c.lineTo(92+w(a)/2,a);c.lineTo(92+w(b)/2,b);c.lineTo(92-w(b)/2,b);c.fill()}
  p.text(m.name,24,56,40,C.ink,220);p.text(m.year,336,55,22,C.ink,0,'right','B');p.text(num(m.meters)+' miles, one after another',24,84,17,C.ink,312,'left','B')
  let D=[...m.drives].sort((a,b)=>b.meters-a.meters).slice(0,7);D=m.drives.filter(d=>D.includes(d));let run=0;const at=new Map();for(const d of m.drives){run+=d.meters;at.set(d,run)}
  const n=D.length;D.forEach((d,i)=>{const y=H-24-(n==1?0:i*(330/Math.max(n-1,3)))-34;p.rect(C.gray,196,y+30,5,18);p.rect(C.gray,321,y+30,5,18);p.rect(C.green,180,y,162,36,7);p.frame('#fff',183,y+3,156,30,5,1.5);p.text(d.name,190,y+23.5,14,'#fff',104,'left','B');p.text(num(at.get(d)),332,y+24,15,'#fff',0,'right')})}
}
