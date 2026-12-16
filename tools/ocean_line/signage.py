"""Original wayfinding, line crest, operator instruments and two local posters."""
from math import cos, sin, pi
from PIL import Image, ImageDraw, ImageFont

INK = "#102934"
TEAL = "#057675"
GOLD = "#ffb245"
IVORY = "#fcf3d9"
SEA = "#65ded0"


def word(draw, text, bounds, color, weight=1, tracking=0):
    """Fit the built-in Pillow face; no host fonts are involved."""
    x0, y0, x1, y1 = bounds
    font = ImageFont.load_default(size=96)
    pen = 0
    glyphs = []
    for char in text:
        glyphs.append((char, pen))
        pen += font.getlength(char) + tracking
    mask = Image.new("L", (int(pen)+24, 164))
    d = ImageDraw.Draw(mask)
    for char, pen in glyphs:
        d.text((pen+8, 8), char, font=font, fill=255, stroke_width=weight, stroke_fill=255)
    mask = mask.crop(mask.getbbox()).resize((x1-x0, y1-y0), Image.Resampling.LANCZOS)
    draw.bitmap((x0, y0), mask, fill=color)


def crest(d, x, y, w, color=IVORY):
    # Twin rising ribbons from the illuminated crest of the ticket machine.
    for i in [-1, 1]:
        h = y + .17*i*w
        d.polygon([(x-.5*w, h+.10*w), (x+.10*w, h+.10*w),
                   (x+.5*w, h-.10*w), (x-.10*w, h-.10*w)], color)


def route():
    img = Image.new("RGB", (1024, 256), "#07161c")
    d = ImageDraw.Draw(img)
    for i, stop in enumerate(("BASIN GATE", "CABRILLO")):
        y = 128*i
        d.rounded_rectangle((14, y+10, 168, y+118), 26, SEA)
        word(d, "01", (43, y+29, 137, y+99), INK, 3)
        word(d, stop, (213, y+26, 993, y+102), "#ffcb68", 3, 10)
    return "Destination", img, {"terminal": (0, 0, 1, .5)}


def transfers():
    img = Image.new("RGBA", (1024, 256))
    d = ImageDraw.Draw(img)
    crest(d, 104, 67, 181, TEAL)
    word(d, "OCEAN", (236, 19, 643, 111), INK, 4, 5)
    word(d, "LINE", (688, 19, 999, 111), TEAL, 1, 11)
    word(d, "LB 714", (16, 158, 325, 228), IVORY, 3, 8)
    word(d, "STAND CLEAR", (373, 163, 999, 224), IVORY, 3, 12)
    return "Transfers", img, {"line": (0, 0, 1, .5), "fleet": (0, .5, .338, 1), "clear": (.34, .5, 1, 1)}


def diagram(d):
    d.rectangle((0, 0, 1023, 193), IVORY)
    d.rectangle((0, 0, 175, 193), TEAL)
    crest(d, 88, 52, 107)
    word(d, "Ocean Line", (17, 116, 158, 139), IVORY, 2)
    word(d, "L U M A   B A Y", (32, 151, 144, 164), IVORY)
    d.line((282, 89, 869, 89), TEAL, 12)
    for i, name in enumerate(("Cabrillo", "Mercado", "Basin Gate")):
        x = 299 + 286*i
        d.ellipse((x-25, 64, x+25, 114), INK)
        d.ellipse((x-18, 71, x+18, 107), GOLD if i == 1 else IVORY)
        word(d, f"0{i+1}", (x-18, 21, x+18, 45), TEAL, 2)
        w = 11 * len(name)
        word(d, name, (x-w, 132, x+w, 170), INK, 2)


def posters(d):
    # Mercado's citrus stall, viewed through the stripes of a market awning.
    d.rectangle((0, 211, 499, 777), "#ffdc97")
    d.rectangle((11, 222, 488, 766), "#ea7744")
    for x in range(24, 480, 90):
        d.polygon([(x+20, 231), (x+61, 231), (x+48, 289), (x, 289)], IVORY)
    word(d, "MERCADO", (45, 326, 456, 400), IVORY, 4, 3)
    word(d, "F A R M E R S   M A R K E T", (96, 421, 405, 443), INK, 2)
    for x, y, r in ((72, 577, 70), (173, 639, 98), (391, 593, 93), (290, 596, 116)):
        d.ellipse((x-r, y-r, x+r, y+r), IVORY)
        d.ellipse((x-r+10, y-r+10, x+r-10, y+r-10), GOLD)
        for k in range(8):
            a = k*pi/4 + x/30
            d.line((x, y, x + r*cos(a), y + r*sin(a)), IVORY, 5)
        d.polygon([(x, y-r), (x+35, y-r-25), (x+75, y-r-21), (x+44, y-r)], TEAL)
    d.rectangle((0, 705, 499, 777), INK)
    word(d, "SATURDAYS    /    8 AM TO 2 PM", (63, 726, 434, 753), IVORY, 2)
    # A sail over the breakwater at Basin Gate.
    d.rectangle((524, 211, 1023, 777), INK)
    d.rectangle((536, 222, 1011, 766), "#72c8bf")
    d.ellipse((621, 284, 897, 560), "#ffd573")
    d.polygon([(536, 495), (670, 444), (818, 486), (910, 436), (1011, 403),
               (1011, 661), (536, 661)], "#24858c")
    for i in range(4):
        y = 540 + i*31
        d.polygon([(536, y), (1011, y-18), (1011, y+54), (536, y+54)], (9, 97-12*i, 110-10*i))
    d.polygon([(626, 561), (892, 561), (859, 584), (676, 584)], IVORY)
    d.polygon([(643, 548), (788, 309), (788, 548)], IVORY)
    d.polygon([(797, 352), (893, 548), (797, 548)], "#ef844b")
    for x, y in ((590, 303), (633, 280), (890, 364)):
        d.line((x-22, y-7, x, y, x+22, y-10), INK, 6)
    d.rectangle((536, 640, 1011, 766), INK)
    word(d, "BASIN GATE", (567, 655, 980, 715), IVORY, 4, 3)
    word(d, "S A I L   T H E   B A Y", (645, 735, 900, 755), SEA, 1)


def instruments(d):
    d.rectangle((0, 798, 1023, 1023), "#07181d")
    for j in range(31):
        a = (147 + j*8.2)*pi/180
        r = 99
        d.line((134 + .86*r*cos(a), 916 + .86*r*sin(a), 134 + r*cos(a), 916 + r*sin(a)),
               GOLD if j > 24 else SEA, 4 if j % 3 else 7)
    word(d, "ATO", (80, 890, 188, 928), IVORY, 3)
    word(d, "LINE 01", (87, 947, 182, 965), SEA, 1)
    word(d, "OCEAN LINE", (286, 824, 528, 850), SEA, 2, 8)
    for i, name in enumerate(("CABRILLO", "MERCADO", "BASIN GATE")):
        y = 885 + i*48
        if i < 2:
            d.line((294, y, 294, y+48), SEA, 5)
        d.ellipse((281, y-13, 307, y+13), IVORY)
        word(d, name, (330, y-10, 330+17*len(name), y+10), IVORY)
    word(d, "TRACTION", (609, 824, 756, 842), GOLD, 2)
    for i in range(11):
        d.rectangle((610+i*14, 861, 619+i*14, 904), "#3eb5a5" if i < 8 else "#35535a")
    word(d, "AIR", (829, 824, 878, 842), GOLD, 2)
    word(d, "8.0 bar", (827, 867, 981, 904), IVORY, 2)
    for i in range(3):
        x = 658 + i*122
        d.rounded_rectangle((x-56, 937, x+56, 989), 6, TEAL)
        for j in range(4):
            d.rectangle((x-41+j*22, 951, x-25+j*22, 973), SEA)


def printwork():
    img = Image.new("RGB", (1024, 1024), INK)
    d = ImageDraw.Draw(img)
    diagram(d)
    posters(d)
    instruments(d)
    return "Wayfinding", img, {
        "map": (0, 0, 1, 192/1024),
        "market": (0, 212/1024, 499/1024, 776/1024),
        "harbor": (525/1024, 212/1024, 1, 776/1024),
        "cab": (0, 799/1024, 1, 1),
    }


def atlas():
    return route(), transfers(), printwork()
