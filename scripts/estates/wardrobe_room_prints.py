"""Original catalogue, provenance and textile artwork for Casa de la Garza."""
from pathlib import Path
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFont

out = Path(__file__).resolve().parents[2] / "assets/estate/wardrobe"
rng = np.random.default_rng(1408)
def face(size, italic=False):
    for path in [Path("C:/Windows/Fonts") / ("georgiai.ttf" if italic else "georgia.ttf"), Path("/usr/share/fonts/truetype/dejavu") / ("DejaVuSerif-Italic.ttf" if italic else "DejaVuSerif.ttf")]:
        if path.exists(): return ImageFont.truetype(str(path),size)
    return ImageFont.load_default(size=size)
def print_sheet(im, name, strength):
    a=np.asarray(im).astype(float)
    paper=rng.normal(0,strength,(*a.shape[:2],1))
    Image.fromarray((a+paper).clip(0,255).astype("uint8")).save(out/name, quality=92)
def text(d,at,s,sz,ink,italic=False):
    d.text(at,s,font=face(sz,italic),fill=ink,anchor="mm")
def heron(d,x,y,scale,ink):
    points=[(-100,48),(-62,20),(-14,-7),(13,-25),(26,-53),(9,-76),(-3,-93),(1,-109),(19,-122),(42,-120),(62,-112),(112,-107),(59,-103),(37,-105),(21,-99),(29,-88),(47,-65),(49,-52),(36,-22),(10,22),(-26,49),(-70,62),(-103,67)]
    d.polygon([(x+u*scale,y+v*scale) for u,v in points],fill=ink)
    for dx in [-34,-15]:
        d.line([(x+dx*scale,y+46*scale),(x+(dx-8)*scale,y+77*scale),(x+(dx+6)*scale,y+109*scale),(x+(dx+18)*scale,y+109*scale)],fill=ink,width=max(1,int(3*scale)))
def crest():
    w,h=768,680
    im=Image.new("RGB",(w,h),"#243f40"); d=ImageDraw.Draw(im); gold="#d3b785"; dark="#799389"
    for q in range(3,660,12):
        points=[(x,q+9*math.sin(x/47+q*.029)+3*math.sin(x/17)) for x in range(0,w+6,3)]
        d.line(points,fill="#304c49",width=1)
    for k in (18,23,33):d.rectangle((k,k,w-k,h-k),outline=gold,width=2)
    for side in (-1,1):
        for j in range(21):
            a=math.radians(25+5.25*j)
            x=384+side*167*math.cos(a); y=264+155*math.sin(a)
            if j<17:
                d.line((x,y,x+side*21*math.cos(a+.52),y+22*math.sin(a+.52)),fill=dark,width=7)
            d.line((x,y,x-side*14*math.cos(a-.61),y-17*math.sin(a-.61)),fill=gold,width=4)
    d.ellipse((265,168,505,408),outline=dark,width=3)
    heron(d,383,291,.92,gold)
    text(d,(384,88),"CASA  DE  LA  GARZA",39,gold)
    text(d,(384,479),"ARMERÍA",56,gold)
    text(d,(384,535),"COLECCIÓN FAMILIAR",22,gold)
    d.line((223,574,545,574),fill=dark,width=2)
    text(d,(384,608),"MCMXXXII   ·   LOMAS DEL SOL",18,gold)
    print_sheet(im,"family_seal.jpg",2)
def catalogue():
    w,h=640,810
    im=Image.new("RGB",(w,h),"#dfd2ad");d=ImageDraw.Draw(im); ink="#494437"; faded="#887758"
    for k in [23,29]: d.rectangle((k,k,w-k,h-k),outline=faded,width=2)
    text(d,(320,77),"FONDO DE LA CASA",26,ink)
    text(d,(320,136),"Registro de depósitos",39,ink,True)
    text(d,(320,187),"LOMAS DEL SOL      •      HOJA  03",16,faded)
    d.line((61,218,579,218),fill=ink,width=2)
    for i,(l,r) in enumerate([("01","Vitrina norte"),("02","Gabinete de nogal"),("03","Vitrina de viaje"),("04","Estuche de terciopelo"),("05","Caja de correspondencia")]):
        y=261+i*66
        d.text((63,y-10),l,font=face(18),fill=ink)
        d.text((127,y-10),r,font=face(21),fill=ink)
        d.line((63,y+30,575,y+30),fill=faded,width=1)
    text(d,(320,622),"Traslado al museo municipal",21,ink,True)
    text(d,(320,661),"18 de junio de 1984",17,ink)
    d.ellipse((457,681,554,758),outline="#98774d",width=3)
    heron(d,506,721,.25,"#98774d")
    print_sheet(im,"collection_record.jpg",3)
def velvet():
    h=w=512; y,x=np.indices((h,w))
    a=222+4*np.sin(y*np.pi/2)+3*np.sin(x*np.pi/2)+3*np.cos((x*.032+y*.023))+rng.normal(0,4,(h,w))
    im=Image.fromarray(np.uint8(a.clip(0,255)));im.save(out/"baize.jpg",quality=92)
crest()
catalogue()
velvet()

def runner():
    w,h=384,1024
    im=Image.new("RGB",(w,h),"#345655"); d=ImageDraw.Draw(im)
    for k,c,weight in [(5,"#526661",4),(15,"#c1ac84",3),(25,"#b19b75",1),(33,"#71847a",2),(45,"#776650",4)]:
        d.rectangle((k,k,w-k,h-k),outline=c,width=weight)
    for cy in range(116,950,134):
        for cx in [91,192,293]:
            cy2=cy+(36 if cx==192 else 0)
            for radius,col in [(24,"#849088"),(19,"#485e5b"),(12,"#aa9676"),(7,"#355451")]:
                d.polygon([(cx-radius,cy2),(cx,cy2-radius*1.3),(cx+radius,cy2),(cx,cy2+radius*1.3)],fill=col)
    a=np.asarray(im).astype(float); y,x=np.indices((h,w))
    a+=((x%3-1)*3+(y%2-.5)*8)[:,:,None]
    print_sheet(Image.fromarray(a.clip(0,255).astype("uint8")),"hall_runner.jpg",4)
runner()
