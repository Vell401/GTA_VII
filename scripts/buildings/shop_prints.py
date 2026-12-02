"""Screen-printed shop posters and record sleeves for the original Luma Bay tenants."""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[2]
TILE = 256
CREAM = "#f4e4bc"
TENANTS = [
    ("ASTER", "COFFEE", "PALOMA ROASTERY", "#274e51", "#c56a44", "cup"),
    ("PALM", "BOOKS", "READING ROOM", "#974b39", "#6e9391", "pages"),
    ("BAY", "CERAMICS", "LOCAL POTTERS", "#2f6074", "#d89b55", "vase"),
    ("LUMA", "FLORAL", "STEMS IN SEASON", "#344d44", "#d47d71", "flower"),
    ("POPPY", "BAKERY", "BREAD OF THE BAY", "#b25236", "#e7b666", "loaf"),
    ("DAILY", "PRESS", "PALOMA EDITION", "#354655", "#ae6758", "pages"),
    ("HARBOR", "NOODLES", "THE LUNCH COUNTER", "#853e33", "#d6ac6c", "bowl"),
    ("WAVE", "RECORDS", "COASTAL SESSIONS", "#344b65", "#ca7557", "record"),
    ("CEDAR", "MARKET", "CALIFORNIA GROWN", "#446245", "#d29440", "orange"),
]


def typeface(size, bold=False):
    for name in (("georgiab.ttf", "DejaVuSerif-Bold.ttf") if bold else ("arial.ttf", "DejaVuSans.ttf")):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default(size=size)


def illustration(draw, symbol, ink, light):
    if symbol in ("cup", "bowl", "vase"):
        if symbol == "vase":
            draw.polygon([(105,81),(142,81),(139,103),(156,121),(146,151),(108,151),(98,123),(111,104)], fill=light)
            for y in (119, 130, 139):
                draw.arc((104,y-7,150,y+4),0,180,fill=ink,width=3)
        else:
            draw.chord((72,90,175,149),0,180,fill=light)
            draw.ellipse((72,99,175,122),fill=light)
            draw.ellipse((81,102,166,116),fill=ink)
            if symbol == "cup":
                draw.arc((154,110,190,135),253,105,fill=light,width=7)
                draw.line((84,149,167,149),fill=light,width=4)
            else:
                for x in (136,149):
                    draw.line((x,109,x+29,75),fill=light,width=4)
            for x in (100,116,132):
                draw.arc((x,77,x+11,102),68,251,fill=light,width=2)
    elif symbol == "loaf":
        draw.ellipse((65,92,190,148),fill=light)
        draw.polygon([(70,130),(182,129),(174,144),(84,145)],fill=light)
        for x in (85,108,132,155):
            draw.arc((x,100,x+24,139),200,296,fill=ink,width=5)
        draw.line((86,141,164,141),fill=ink,width=2)
    elif symbol == "pages":
        for i in range(3):
            y=94-i*4
            draw.polygon([(72,y),(99,y-7),(127,y+4),(157,y-6),(184,y),(179,y+56),(153,y+49),(127,y+59),(101,y+46),(76,y+55)],fill=ink,outline=light,width=2)
        draw.line((127,94,127,144),fill=light,width=3)
        for i in range(3):
            draw.line((83,97+i*10,100,95+i*10,118,101+i*10),fill=light,width=2)
    elif symbol == "record":
        draw.ellipse((89,76,166,153),fill=ink,outline=light,width=4)
        for r in (24,30,34):
            draw.arc((127-r,114-r,127+r,114+r),114,288,fill=light,width=1)
        draw.ellipse((115,102,140,127),fill=light)
        draw.ellipse((125,112,130,117),fill=ink)
    elif symbol == "orange":
        for x,y,r in ((136,113,28),(91,129,20),(166,134,17)):
            draw.ellipse((x-r,y-r,x+r,y+r),fill=light,outline=ink,width=2)
            draw.polygon([(x-2,y-r+3),(x+8,y-r-15),(x+19,y-r-15),(x+11,y-r-4)],fill=light)
            draw.arc((x-r+5,y-r+5,x+r-4,y+r-4),97,155,fill=ink,width=2)
    else:
        for x,y in ((96,104),(130,91),(158,110)):
            draw.line((x,y,128,154),fill=light,width=3)
            for k in range(6):
                a=k*math.tau/6
                cx,cy=x+9*math.cos(a),y+9*math.sin(a)
                draw.ellipse((cx-6,cy-6,cx+6,cy+6),fill=light)
            draw.ellipse((x-4,y-4,x+4,y+4),fill=ink)


def main():
    atlas = Image.new("RGB", (4*TILE, 4*TILE))
    for slot in range(16):
        tile = Image.new("RGB", (TILE, TILE))
        d = ImageDraw.Draw(tile)
        brand, kind, footer, dark, accent, symbol = TENANTS[slot % len(TENANTS)]
        if slot < len(TENANTS):
            d.rectangle((0,0,255,255), fill=dark)
            d.rectangle((9,9,246,246), outline=CREAM, width=2)
            d.line((25,62,231,62), fill=accent, width=3)
            d.text((128,40),brand,fill=CREAM,font=typeface(35,True),anchor="mm")
            d.ellipse((77,68,181,160),fill=accent)
            illustration(d,symbol,dark,CREAM)
            d.text((128,180),kind,fill=CREAM,font=typeface(29,True),anchor="mm")
            d.line((49,204,207,204),fill=accent,width=2)
            d.text((128,224),footer,fill=CREAM,font=typeface(13),anchor="mm")
        else:
            title = ("Ebb Tide","Solano","Headlands","Blue Hour","Arroyo","Pacific","Quiet Bay")[slot-9]
            d.rectangle((0,0,255,255),fill=CREAM)
            d.rectangle((12,12,243,185),fill=accent)
            d.ellipse((136,27,190,81),fill=CREAM)
            for i in range(4):
                points=[(x,106+i*16+15*math.sin(x/40+slot*0.6+i*0.7)) for x in range(12,245,2)]
                d.polygon([*points,(243,185),(12,185)],fill=(dark,CREAM,accent,dark)[i])
            d.text((128,215),title,fill=dark,font=typeface(28,True),anchor="mm")
        grain=random.Random(slot+5832)
        for _ in range(620):
            x,y=grain.randrange(TILE),grain.randrange(TILE)
            color=tile.getpixel((x,y))
            delta=grain.randint(-14,14)
            d.point((x,y),fill=tuple(max(0,min(255,c+delta)) for c in color))
        atlas.paste(tile, ((slot % 4)*TILE, (slot // 4)*TILE))
    atlas.save(ROOT/"assets"/"surfaces"/"shop_prints.png", optimize=True)


if __name__ == "__main__":
    main()
