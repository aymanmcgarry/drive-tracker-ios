from PIL import Image,ImageDraw,ImageFont
import glob
D='pictures/'
P=[('First open','01-first-open'),('Why it asks','01b-why-location'),('Allow location','02-allow-location'),('Only if you said no','03-location-off'),('Recording starts','04-recording'),('Phone locked','05-phone-locked'),
('Open it on the way','06-on-the-way'),('End the drive','07-end'),('If you forget to end it','08-saved-for-you'),('Drive saved','09-saved'),('Share it','11-share'),('Your map fills in','12-your-map'),
('Open an old drive','14-old-drive'),('Your 11th drive','15-eleventh-drive'),('Tap a gray drive','16-paid-screen'),('Every road turns green','17-every-road-green'),('Your road sign','20-road-sign'),('Road posters','19-road-posters'),
('Lock Screen button','13-lock-button'),('Start with your car','18d-start-with-your-car'),('Settings','18-settings'),('Privacy','18c-privacy'),('Plan cancelled','17a-cancelled'),('Plan ended','17b-plan-ended')]
f=[x for x in glob.glob('**/*verpass*',recursive=True) if x.endswith(('.ttf','.otf'))]
font=ImageFont.truetype(sorted(f,key=lambda x:'Bold' not in x)[0],30)
w,h,g,t=420,913,50,60
W=Image.new('RGB',(6*(w+g)+g,4*(h+t+g)+g),(253,238,188));d=ImageDraw.Draw(W)
m=Image.new('L',(w,h),0);ImageDraw.Draw(m).rounded_rectangle((0,0,w,h),56,fill=255)
for i,(n,p) in enumerate(P):
  x=g+i%6*(w+g);y=g+i//6*(h+t+g)
  d.text((x+4,y),n,font=font,fill=(22,20,12))
  W.paste(Image.open(D+p+'.png').convert('RGB').resize((w,h),Image.LANCZOS),(x,y+t-8),m)
W.save('design/app-screens.jpg',quality=88)
