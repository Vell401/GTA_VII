"""Original Casa de la Garza woodblock prints, woven wool and glazed encaustic tile."""
from pathlib import Path
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

out = Path(__file__).resolve().parents[2] / "assets/estate/domestic"
rng = random.Random(7384)
noise = np.random.default_rng(873)

def finish(im, name, strength):
    a = np.asarray(im.convert("RGB"), dtype=float)
    a += noise.normal(0, strength, (*a.shape[:2], 1))
    Image.fromarray(np.uint8(a.clip(0,255))).save(out / (name + ".jpg"), quality=93)

def landscape():
    w, h = 1280, 670
    im = Image.new("RGB",(w,h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = min(y / 430,1)
        d.line((0,y,w,y), fill=tuple(int(a+(b-a)*t) for a,b in zip((190,114,83),(245,203,145))))
    d.ellipse((775,77,936,238), fill="#f3d9ac")
    for j in range(3):
        pts = [(x, int(250+j*33+44*math.sin(x/182+j)+19*math.cos(x/87+j*1.6)+7*math.sin(x/34))) for x in range(-4,w+6,3)]
        d.polygon([*pts,(w,h),(0,h)], fill=["#aa8391","#807a88","#596d76"][j])
    d.rectangle((0,369,w,h),fill="#8da9a0")
    for j in range(1150):
        x=rng.randrange(w); y=rng.randrange(371,h)
        d.line((x,y,x+rng.randint(2,30),y),fill=rng.choice(("#b9c0a3","#72928e","#e1cc9f")),width=rng.choice((1,1,2)))
    for j in range(6):
        x=80+j*151+rng.randrange(62); y=397+rng.randrange(66); size=rng.randrange(11,28)
        d.polygon([(x,y),(x,y-size),(x-size*.47,y-2)],fill="#ece0c2")
        d.polygon([(x+2,y-2),(x+2,y-size*.82),(x+size*.35,y-3)],fill="#b66d50")
        d.line((x-size*.55,y+1,x+size*.43,y+1),fill="#384851",width=2)
    d.polygon([(-10,290),(45,334),(76,372),(145,390),(201,434),(278,452),(376,502),(430,518),(515,576),(648,670),(0,670)],fill="#445c57")
    for j in range(125):
        x=rng.randrange(-40,430); y=rng.randrange(int(365+x*.60),680)
        d.line((x,y,x+14,y+3),fill="#637362",width=2)
    # Wind-bent cypress with fine branch silhouettes and broken sprays.
    for cx,cy,s in [(90,451,1),(258,503,.63),(32,440,.65)]:
        def branch(x,y,angle,length,level):
            ex=x+math.cos(angle)*length; ey=y+math.sin(angle)*length
            d.line((x,y,ex,ey),fill="#3e4d47",width=max(2,int(length*.12)))
            if level:
                branch(ex,ey,angle+rng.uniform(-.62,-.22), length*.70,level-1)
                branch(ex,ey,angle+rng.uniform(.25,.68), length*.72,level-1)
            else:
                for q in range(7):
                    tx=ex+rng.gauss(0,8*s); ty=ey+rng.gauss(0,4*s)
                    d.ellipse((tx-11*s,ty-4*s,tx+15*s,ty+5*s),fill=rng.choice(("#354b48","#40574f","#516253")))
        branch(cx,cy,-1.7,66*s,5)
    finish(im,"estero_evening",4)
landscape()

def rug():
    w,h=768,512
    im=Image.new("RGB",(w,h),"#a85e47"); d=ImageDraw.Draw(im)
    cream="#e2bb88"; dark="#394d54"; red="#b86d53"; blue="#627a79"
    def diamond(x,y,r,c,ratio=1):
        d.polygon([(x-r,y),(x,y-r*ratio),(x+r,y),(x,y+r*ratio)],fill=c)
    for inset,col in [(6,cream),(10,dark),(17,cream),(21,dark),(40,cream),(44,red),(51,dark),(55,red)]:
        d.rectangle((inset,inset,w-inset,h-inset),outline=col,width=3)
    for x in range(23,w-20,14):
        for y in (30,h-30): diamond(x,y,6,cream,.7)
    for y in range(55,h-48,14):
        for x in (29,w-29): diamond(x,y,6,cream,.7)
    for j in range(5):
        for k in range(9):
            x=95+k*72; y=83+j*85
            diamond(x,y,18,dark,1.3); diamond(x,y,11,cream,1.3); diamond(x,y,6,blue,1.3)
    for x in (203,384,565):
        for r,c in [(90,dark),(82,cream),(75,red),(64,blue),(53,dark),(37,cream),(28,red),(13,dark)]:
            diamond(x,256,r,c,1.22)
    a=np.asarray(im).astype(float); yy,xx=np.indices((h,w))
    a+=((xx%3-1)*3+(yy%2-.5)*8)[:,:,None]
    finish(Image.fromarray(a.clip(0,255).astype('uint8')),"kilim",4)
rug()

def tile():
    im=Image.new("RGB",(256,256),"#e5d7af"); d=ImageDraw.Draw(im)
    for cx,cy in [(0,0),(0,256),(256,0),(256,256)]:
        for r,c in ((94,"#326676"),(81,"#d4b87b"),(73,"#3d7784"),(62,"#e3d8b8"),(36,"#bd8350"),(27,"#345f6a")):
            d.ellipse((cx-r,cy-r,cx+r,cy+r), fill=c)
    for i in range(8):
        a=i*math.pi/4
        def p(u,v):return (128+u*math.cos(a)-v*math.sin(a),128+u*math.sin(a)+v*math.cos(a))
        d.polygon([p(14,0),p(46,-17),p(87,0),p(46,17)],fill="#497987")
        d.polygon([p(24,0),p(46,-8),p(67,0),p(46,8)],fill="#dac792")
    d.ellipse((109,109,147,147),fill="#b58652"); d.rectangle((0,0,255,255),outline="#b2a68a",width=5)
    finish(im,"azulejo",4)
tile()
def cloth():
    yy,xx=np.indices((256,256))
    z=np.sin(xx*np.pi/2)*10+np.cos(yy*np.pi/3)*8+np.cos((xx//4+yy//6)*np.pi)*5+noise.normal(0,3,(256,256))
    a=np.clip(222+z,0,255).astype(np.uint8)
    Image.fromarray(a).save(out/"flax.jpg",quality=95)
cloth()

def covers():
    palette=[("#cf9b66","#274b53","#e1bd81","#873d37"),("#41666b","#d4ab71","#d7cdb5","#293d44"),("#ad6754","#3d5558","#f2cd96","#873f36")]
    for j in range(3):
        bg, ink, light, shade=palette[j]
        im=Image.new("RGB",(512,512),bg); d=ImageDraw.Draw(im)
        if j==0:
            # Relief-print heron, poised beside the tidal marsh.
            for k in range(50):
                x=rng.randint(10,504); y=rng.randint(270,475)
                d.line((x,y,x+rng.randint(4,40),y),fill=light,width=2)
            for k in range(18):
                x=rng.randint(45,470)
                d.line((x,438,x+rng.randint(-22,22),rng.randint(320,400)),fill=ink,width=2)
            d.polygon([(174,285),(236,229),(263,226),(289,202),(260,167),(257,145),(282,126),(309,132),(349,136),(307,143),(280,153),(279,163),(305,199),(303,218),(269,252),(246,277),(203,298),(155,305)],fill=ink)
            d.polygon([(176,287),(237,238),(253,239),(221,274)],fill=shade)
            d.ellipse((288,133,295,140),fill=light)
            for x in (210,227): d.line((x,285,x-8,342,x+8,371),fill=ink,width=4)
        elif j==1:
            for i in range(13):
                x,y=120+i*7,98+i*8
                d.arc((x,y,426,407),start=45,end=298,fill=light,width=4)
            for i in range(14):
                x=72+i*24
                d.line((x,320,x+65,332+(i%3)*15),fill=ink,width=3)
        else:
            d.ellipse((260,92,425,257),fill=light)
            for i in range(5):
                d.polygon([(31,290+i*17),(162,155+i*40),(292,304+i*10),(411,228+i*30),(480,290+i*20),(480,390),(31,390)],fill=[ink,bg,shade,light,ink][i])
        font_path=Path("C:/Windows/Fonts/georgia.ttf")
        font=ImageFont.truetype(str(font_path),32) if font_path.exists() else ImageFont.load_default(size=32)
        small=ImageFont.truetype(str(font_path),14) if font_path.exists() else ImageFont.load_default(size=14)
        d.text((35,30),["AVES DEL ESTERO","MAREA BAJA","COSTA INTERIOR"][j],font=font,fill=ink)
        d.line((36,82,477,82), fill=ink,width=2)
        d.text((36,454),["CUADERNO DE CAMPO   •   1984","TRÍO PALOMA   /   LADO A","LUCÍA SOLANO   /   EN VIVO"][j],font=small,fill=ink)
        d.rectangle((19,17,492,493),outline=ink,width=2)
        finish(im,"print_"+str(j),4)
covers()

def other_weaves():
    for bedroom in [True,False]:
        w,h=768,(512 if bedroom else 160)
        im=Image.new("RGB",(w,h), "#c3ae93" if bedroom else "#748883")
        d=ImageDraw.Draw(im)
        if bedroom:
            for i in range(-1,11):
                for j in range(-1,7):
                    x=i*94+(j%2)*47; y=j*89
                    for shift,col in [(0,"#948975"),(5,"#ac9277")]:
                        d.line([(x-44,y+shift),(x,y-41+shift),(x+45,y+shift),(x,y+40+shift),(x-44,y+shift)], fill=col,width=3)
            for inset in (7,14,24):
                d.rectangle((inset,inset,w-inset,h-inset),outline="#967f69",width=3)
        else:
            for i in range(0,w,8):
                d.line((i,0,i,h),fill="#85958b",width=2)
            for y in [12,16,24,136,144,148]:
                d.line((0,y,w,y),fill="#d2c8a9",width=3)
            for x in range(18,w,44):
                d.line([(x,80),(x+12,68),(x+24,80),(x+12,92),(x,80)], fill="#aaa992",width=2)
        a=np.asarray(im).astype(float); yy,xx=np.indices((h,w))
        a+=((xx%3-1)*3+(yy%2-.5)*8)[:,:,None]
        finish(Image.fromarray(a.clip(0,255).astype('uint8')),"oat_wool" if bedroom else "galley_runner",4)
other_weaves()

def cable_channel():
    w,h=768,576
    im=Image.new("RGB",(w,h),"#243f55"); d=ImageDraw.Draw(im)
    serif=Path("C:/Windows/Fonts/georgia.ttf"); sans=Path("C:/Windows/Fonts/arial.ttf")
    def font(n,face=sans):
        return ImageFont.truetype(str(face),n) if face.exists() else ImageFont.load_default(size=n)
    d.rectangle((19,22,748,553),outline="#758c96",width=2)
    d.text((46,42),"CANAL  8     /     BAHÍA",font=font(19),fill="#d8c6a9")
    d.text((45,83),"Boletín costero",font=font(50,serif),fill="#ebe2c6")
    d.line((46,159,718,159),fill="#cba974",width=3)
    d.text((485,46),"18:25   •   LOCAL",font=font(21),fill="#e1c4a4")
    for x in range(53,434,38): d.line((x,189,x,475),fill="#36566a",width=1)
    for y in range(190,477,26): d.line((52,y,438,y),fill="#36566a",width=1)
    edge=[(58,215),(112,217),(143,249),(198,265),(220,292),(197,325),(227,351),(273,337),(307,358),(315,390),(360,409),(377,431),(439,452)]
    d.polygon([(54,473),(55,215),*edge,(440,474)],fill="#899481")
    for i in range(4):
        pts=[(x+10*i,y-10*i) for x,y in edge]
        d.line(pts,fill=("#b9bca1","#728e90","#577a83","#486b78")[i], width=3)
    d.ellipse((260,330,274,344),fill="#e6b577")
    d.text((275,298),"Luma",font=font(21),fill="#e2d5b1")
    for i,(label,value) in enumerate([("VIENTO","SO  12 kt"),("OLEAJE","0,8 m"),("VISIBILIDAD","12 km")]):
        y=190+i*96
        d.text((473,y),label,font=font(17),fill="#cba974")
        d.text((471,y+25),value,font=font(31),fill="#e7e1c8")
    d.line((46,495,718,495),fill="#b1ae91",width=2)
    d.text((47,512),"RADIOFARO  •  PUERTO  PALOMA",font=font(17),fill="#ded2ba")
    a=np.asarray(im).astype(float); a[::3]*=.93
    finish(Image.fromarray(a.clip(0,255).astype('uint8')),"canal_ocho",3)
cable_channel()

def bed_weaves():
    for band in [False,True]:
        w,h=768,512
        yy,xx=np.indices((h,w))
        base=np.empty((h,w,3));base[:]=[211,194,163] if not band else [144,79,61]
        twill=(xx%3-1)*3+(yy%2-.5)*8+np.cos(((xx+yy)%8)*np.pi/4)*3
        base+=twill[:,:,None]
        if not band:
            for axis in (xx+yy,xx-yy):
                dist=np.minimum(axis%111,111-axis%111)
                relief=np.exp(-((dist/3)**2))
                base-=relief[:,:,None]*21
                base+=((dist==0)&((xx//3)%2==0))[:,:,None]*18
        else:
            for t in (.73,.75,.765,.875,.90):
                base[abs(yy/h-t)<.006]=[202,158,103]
            for i in range(-1,15):
                d=np.abs(np.abs(xx-(i*58+29))/28 + np.abs(yy/h-.815)/.041 -1)
                base[d<.14]=[211,177,125]
        finish(Image.fromarray(base.clip(0,255).astype('uint8')),"rust_border" if band else "stitched_quilt",3)
bed_weaves()

def long_play():
    w=768
    yy,xx=np.indices((w,w))
    r=np.hypot(xx-w/2,yy-w/2); angle=np.arctan2(yy-w/2,xx-w/2)
    bands=(3.8*np.sin(r*2.7+.28*np.sin(angle))+13*np.cos(angle+1.4)**18)*np.clip((r-125)/50,0,1)
    rings=np.where(((r.astype(int)%53)<2)&(r>145),6,0)
    a=np.stack([20+bands+rings,23+bands+rings,27+bands+rings],axis=-1)
    im=Image.fromarray(np.uint8(a.clip(0,255))); d=ImageDraw.Draw(im)
    d.ellipse((257,257,511,511),fill="#af5d43")
    d.pieslice((258,258,510,510),180,360,fill="#dac5a0")
    font_file=Path("C:/Windows/Fonts/georgia.ttf")
    def f(sz): return ImageFont.truetype(str(font_file),sz) if font_file.exists() else ImageFont.load_default(size=sz)
    for txt,y,sz,ink in [("MAREA",296,23,"#334a50"),("TRÍO PALOMA",329,14,"#334a50"),("LADO    A",394,14,"#f2dfb6"),("ESTERO  33⅓",424,14,"#f2dfb6")]:
        d.text((384,y),txt,font=f(sz),anchor="mt",fill=ink)
    d.ellipse((374,374,394,394),fill="#342b29")
    finish(im,"marea_lp",1)
long_play()

def notation():
    im=Image.new("RGB",(576,768),"#e2d5b7")
    d=ImageDraw.Draw(im)
    face=Path("C:/Windows/Fonts/georgia.ttf")
    def f(n): return ImageFont.truetype(str(face),n) if face.exists() else ImageFont.load_default(size=n)
    d.text((56,42),"Nocturno del Estero",fill="#49443a",font=f(34))
    d.text((57,101),"Andante     •     para piano",fill="#696256",font=f(16))
    for system in range(5):
        y=180+system*112
        for line in range(5):
            d.line((53,y+line*7,530,y+line*7),fill="#8a8273",width=1)
        for bar in range(4):
            x=59+bar*116
            d.line((x,y,x,y+28),fill="#5d584d",width=1)
            for i in range(3):
                sx=x+16+i*29
                sy=y+7+rng.choice([-6,-3,0,3,7,10,14])
                d.ellipse((sx-5,sy-2,sx+5,sy+3),fill="#43413b")
                d.line((sx+4,sy,sx+4,sy-26),fill="#43413b",width=2)
                if i==0: d.line((sx+4,sy-26,sx+11,sy-18),fill="#43413b",width=2)
    finish(im,"nocturno",2)
notation()
