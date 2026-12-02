"""Rebuild the original paper chart, receiver face, signs and bunk textiles."""
from math import cos, sin, pi
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[2] / "assets" / "estate" / "refugio"
OUT.mkdir(parents=True, exist_ok=True)
FONTS = Path("C:/Windows/Fonts")
INK = "#263f40"
RED = "#923e30"


def font(size, name="consola"):
    return ImageFont.truetype(str(next(FONTS.glob(name+".tt?"))), size)


def finish(image, filename, grain=5):
    rng = Random(filename)
    noise = Image.frombytes("L", image.size, bytes(rng.randrange(128-grain, 129+grain) for _ in range(image.width*image.height)))
    from PIL import ImageChops
    image = ImageChops.add(image, noise.convert("RGB"), offset=-128)
    image.save(OUT / (filename + ".jpg"), quality=91, subsampling=0)


def chart():
    image = Image.new("RGB", (1100, 770), "#ded3ae")
    d = ImageDraw.Draw(image)
    d.rectangle((19, 19, 1080, 750), outline=INK, width=3)
    d.rectangle((27, 27, 1072, 742), outline=INK)
    d.text((54, 37), "DERROTERO DE LA BAHÍA", font=font(54, "cambria"), fill=INK)
    d.text((57, 110), "OFICINA DEL PUERTO   /   Hoja manuscrita Nº 7", font=font(19), fill=INK)
    d.text((906, 49), "1963", font=font(46, "georgia"), fill=RED)
    d.line((43, 149, 1055, 149), fill=INK, width=2)
    coast = [(50,295),(142,275),(187,294),(257,277),(323,320),(371,289),(412,301),(485,249),(563,272),(658,230),(715,246),(791,210),(881,222),(939,196),(1049,204)]
    d.polygon([(50,163),(1049,163),*reversed(coast)], fill="#aaa992")
    for band in range(13):
        points = [(x, y+band*14+int(5*sin(i*1.6+band*.43)*band/4)) for i,(x,y) in enumerate(coast)]
        d.line(points, fill=INK if band == 0 else "#93aaa0", width=4 if band==0 else 1)
    for x in range(60,1060,85):
        d.line((x,169,x,615), fill="#a5ad99")
    for y in range(175,621,70):
        d.line((49,y,1050,y), fill="#a5ad99")
    rng = Random(63)
    for _ in range(64):
        x,y = rng.randrange(70,1020),rng.randrange(348,610)
        d.text((x,y), str(rng.randrange(8,78)), font=font(12), fill="#718a85")
    for x,y,name in [(164,243,"PALOMA"),(538,221,"PUNTA COBRE"),(821,174,"LAS GARZAS")]:
        d.text((x,y),name,font=font(16,"cambriab"),fill=INK)
    d.text((430,458),"Ensenada de Luma",font=font(38,"cambriai"),fill="#456861")
    route = [(170,361),(333,420),(565,378),(728,304),(858,268)]
    d.line(route,fill=RED,width=3)
    for x,y in route:
        d.ellipse((x-6,y-6,x+6,y+6),fill="#ede2c2",outline=RED,width=3)
    d.text((827,285),"Aquí a las 04:17",font=font(19,"cambriai"),fill=RED)
    for i in range(16):
        a = i * pi/8
        x,y = 933,522
        radius = 52 if i%2==0 else 25
        d.line((x,y,x+radius*sin(a),y-radius*cos(a)),fill=INK,width=2)
    d.text((924,451),"N",font=font(18,"cambria"),fill=INK)
    d.line((47,630,1052,630),fill=INK,width=2)
    d.text((53,645),"CUADERNO DE GUARDIA",font=font(23,"cambriab"),fill=INK)
    d.text((54,689),"XXIII / IX   •   altura del agua al amanecer",font=font(18),fill=INK)
    curve = [(597+i,685+int(16*sin(i*.031)+7*sin(i*.085))) for i in range(405)]
    d.line(curve,fill=RED,width=2)
    finish(image,"bay_chart")


def receiver():
    image=Image.new("RGB",(1140,510),"#353e36")
    d=ImageDraw.Draw(image)
    d.rounded_rectangle((14,13,1125,495),20,outline="#8d8a70",width=4)
    for x in (37,1100):
        for y in (35,473):
            d.ellipse((x-9,y-9,x+9,y+9),fill="#919581",outline="#111a17",width=2)
            d.line((x-5,y+5,x+5,y-5),fill="#242f2c",width=3)
    d.text((66,32),"ORILLA     /     RECEPTOR MARÍTIMO",font=font(34,"cambriab"),fill="#e1d3a6")
    d.text((871,38),"SERIE  07",font=font(23),fill="#abae92")
    d.rounded_rectangle((67,119,1072,365),12,fill="#0b181a",outline="#a49572",width=4)
    for row,(unit,color) in enumerate([("OL","#efc484"),("OM","#a9d8bd"),("OC","#afc6c1")]):
        y=155+row*66
        d.text((87,y+7),unit,font=font(23),fill=color)
        for k in range(81):
            xx=151+k*11
            d.line((xx,y+3,xx,y+12+(10 if k%4==0 else 0)),fill=color,width=2)
            if k%8==0:
                d.text((xx-13,y+25),str(15+row*20+k),font=font(17),fill=color)
    for x,caption in [(100,"GANANCIA"),(375,"LLAMADA"),(670,"BANDA"),(920,"SINTONÍA")]:
        d.text((x,409),caption,font=font(21),fill="#ded0a7")
    finish(image,"receiver")


def sign():
    image=Image.new("RGB",(512,480),"#264546")
    d=ImageDraw.Draw(image)
    d.rounded_rectangle((9,9,502,470),23,outline="#b6ba9d",width=5)
    d.text((35,32),"GUARDIA COSTERA",font=font(37,"cambriab"),fill="#e5ddbc")
    d.line((36,91,474,91),fill="#d3cba4",width=3)
    d.text((46,88),"07",font=font(211,"cambriab"),fill="#e5d9ad")
    d.text((55,343),"REFUGIO DE MAREAS",font=font(34,"cambria"),fill="#e5ddbc")
    d.text((59,411),"SERVICIO DE BAHÍA   ·   1963",font=font(20),fill="#b8bd9e")
    finish(image,"station_enamel",8)


def textile():
    image=Image.new("RGB",(512,512),"#728275")
    d=ImageDraw.Draw(image)
    for i in range(0,512,128):
        d.rectangle((i+26,0,i+50,511),fill="#525f58")
        d.rectangle((0,i+26,511,i+50),fill="#576a61")
        d.rectangle((i+67,0,i+72,511),fill="#a9996b")
        d.rectangle((0,i+67,511,i+72),fill="#a69c78")
        for j in range(0,512,128):
            d.rectangle((i+26,j+26,i+50,j+50),fill="#455953")
    for i in range(0,512,4):
        d.line((0,i,511,i),fill="#6b7972")
        for j in range((i%8)//2,512,6):
            d.point((j,i+1),fill="#a7aa8f")
    finish(image,"tartan",9)


def quartermaster():
    for code, name, subtitle, colour in [
            ("C-4","CAFÉ DEL MUELLE","Tostado del puerto  /  Lote 12", "#394647"),
            ("A-7","AGUA DULCE","Reserva de guardia  /  Serie 04", "#345063"),
            ("L-2","LINTERNA","Servicio de faros  /  Núm. 23", "#814b35")]:
        r = Random(code)
        p = Image.new("RGB",(576,270),"#d8caa4")
        pen = ImageDraw.Draw(p)
        pen.rectangle((8,8,568,262),outline=colour,width=6)
        pen.rectangle((13,13,563,59),fill=colour)
        pen.text((32,21),"ALMACÉN DE LA BAHÍA",font=font(24,"cambriab"),fill="#e1d7b6")
        pen.text((463,15),code,font=font(33,"consolab"),fill="#eee0bf")
        pen.text((28,76),name,font=font(52,"cambriab"),fill=colour)
        pen.text((31,160),subtitle,font=font(23,"cambriai"),fill=INK)
        pen.line((29,205,546,205),fill=colour,width=2)
        pen.text((32,217),"VISTO BUENO    /    M. COSTA, 1963",font=font(18),fill=RED)
        for i in range(90):
            x,y=r.randrange(8,567),r.choice([r.randrange(7,18),r.randrange(252,265)])
            pen.line((x,y,x+r.randint(1,11),y+1),fill="#d8caa4",width=r.randint(1,3))
        finish(p,"store_"+code.lower(),9)
    sheet=Image.new("RGB",(630,780),"#ddd2ae")
    d=ImageDraw.Draw(sheet)
    d.text((34,34),"CUARTO DE GUARDIA",font=font(48,"cambriab"),fill=INK)
    d.text((36,110),"SEMANA DEL 23 AL 29   ·   SEPTIEMBRE 1963",font=font(21),fill=RED)
    for i,watch in enumerate(["Alba         M. Costa","Mañana       V. Paz","Tarde        A. Garza","Noche        J. Morán"]):
        y=179+i*83
        d.line((33,y-11,598,y-11),fill="#9a9982")
        d.text((42,y),watch,font=font(26,"consola"),fill=INK)
        d.text((488,y+4),str((4+i*6)%24).zfill(2)+":00",font=font(21),fill=INK)
    d.line((33,536,598,536),fill=RED,width=2)
    d.text((38,575),"Dejo el café en el estante.",font=font(32,"cambriai"),fill="#675446")
    d.text((115,653),"Hasta el alba.   M.",font=font(32,"cambriai"),fill="#675446")
    finish(sheet,"watchbill",7)


if __name__=="__main__":
    chart()
    receiver()
    sign()
    textile()
    quartermaster()
