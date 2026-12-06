"""Assemble the Forward+ renders from review.gd into the collection's preview plate."""
from functools import lru_cache
from io import BytesIO
from math import ceil
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools"))
from gltf_binary import read_gltf, replace_if_changed
RENDERS = ROOT / ".godot/architecture-preview/forward_plus"
OUTPUT = ROOT / "previews/luma-architecture.jpg"
ORDER = {kind: i for i, kind in enumerate(("Высотка", "Жильё", "Магазин", "Общественное здание", "Инфраструктура"))}
PAPER, WHITE, MUTED, ACCENT = "#19252e", "#f3eee1", "#b2bec4", "#9bccba"


@lru_cache(maxsize=None)
def font(size, bold=False):
    for family in (("seguisb.ttf", "DejaVuSans-Bold.ttf") if bold else ("segoeui.ttf", "DejaVuSans.ttf")):
        try:
            return ImageFont.truetype(family, size)
        except OSError:
            continue
    raise RuntimeError("The sheet needs Segoe UI or DejaVu Sans for its Cyrillic labels")


def read_model(path):
    doc = read_gltf(path)
    model = doc["scenes"][doc["scene"]]["extras"]
    positions = [doc["accessors"][p["attributes"]["POSITION"]] for p in doc["meshes"][0]["primitives"]]
    height = max(a["max"][1] for a in positions) - min(a["min"][1] for a in positions)
    return model, height


def save_plate(image, path):
    buffer = BytesIO()
    image.save(buffer, format="JPEG", quality=92, optimize=True, subsampling=0)
    replace_if_changed(path, buffer.getvalue())


def make_sheet(assets=ROOT / "assets/architecture", renders=RENDERS, output=OUTPUT,
               heading="Архитектура побережья", order=ORDER):
    models = sorted((read_model(p) for p in assets.glob("*.glb")),
                    key=lambda pair: (order.get(pair[0]["category"], len(order)), pair[0]["category"], pair[0]["title"]))
    columns = min(5, len(models))
    if not columns:
        raise ValueError("No architectural models have been baked")
    margin, gutter = 42, 18
    tile_w, photo_h, row_h = 416, 281, 375
    width = 2*margin + columns*tile_w + (columns-1)*gutter
    top = 140
    sheet = Image.new("RGB", (width, top + ceil(len(models)/columns)*row_h + 8), PAPER)
    draw = ImageDraw.Draw(sheet)
    draw.text((margin, 24), "LUMA BAY", font=font(18, True), fill=ACCENT)
    draw.text((margin-2, 48), heading, font=font(47, True), fill=WHITE)
    draw.text((width-margin, 78), f"Объектов   {len(models)}", anchor="rm", font=font(24), fill=MUTED)
    draw.line((margin, 120, width-margin, 120), fill="#52616a", width=1)
    for i, (model, height) in enumerate(models):
        x = margin + (i % columns)*(tile_w+gutter)
        y = top + (i // columns)*row_h
        with Image.open(renders / (model["id"]+".png")) as photo:
            sheet.paste(ImageOps.fit(photo.convert("RGB"), (tile_w, photo_h),
                                     method=Image.Resampling.LANCZOS), (x, y))
        title = model["title"]
        size = 25
        while draw.textlength(title, font=font(size, True)) > tile_w and size > 15:
            size -= 1
        draw.text((x, y+photo_h+10), title, font=font(size, True), fill=WHITE)
        if model.get("snap_x"):
            dimension = ("шаг %g м" % model["snap_x"]).replace(".", ",")
        else:
            amount, unit = (height * 100, "см") if height < .10 else (height, "м")
            value = f"{amount:.1f}".rstrip("0").rstrip(".").replace(".", ",")
            dimension = f"{value} {unit}"
        draw.text((x, y+photo_h+45), f"{model['category']}   ·   {dimension}", font=font(18), fill=MUTED)
    save_plate(sheet, output)
    print(f"{output.name}: {len(models)} models, {sheet.width} x {sheet.height}")
    if output == OUTPUT:
        make_frontages([model for model, _height in models])


def make_frontages(models):
    examples = [(m, RENDERS / (m["id"]+"-street-1.jpg")) for m in models]
    examples = [(m, file) for m, file in examples if file.is_file()]
    if not examples:
        return
    width, height = 750, 422
    sheet = Image.new("RGB", (1604, 142 + ceil(len(examples)/2)*(height+68)), PAPER)
    draw = ImageDraw.Draw(sheet)
    draw.text((42, 22), "LUMA BAY", font=font(18, True), fill=ACCENT)
    draw.text((40, 48), "С уровня улицы", font=font(45, True), fill=WHITE)
    draw.text((1562, 75), "Высота камеры   1,65 м", font=font(23), anchor="rm", fill=MUTED)
    for i, (model, path) in enumerate(examples):
        x, y = 42 + (i % 2)*770, 130 + (i // 2)*(height+68)
        with Image.open(path) as photo:
            sheet.paste(ImageOps.fit(photo, (width, height), method=Image.Resampling.LANCZOS), (x, y))
        draw.text((x, y+height+7), model["title"], font=font(25, True), fill=WHITE)
    save_plate(sheet, OUTPUT.with_name("luma-architecture-facades.jpg"))


if __name__ == "__main__":
    make_sheet()
