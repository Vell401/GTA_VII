"""Publish the catalog and the street-level before/after comparison from actual Godot captures."""
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools"))
from architecture.contact_sheet import ACCENT, PAPER, WHITE, font, make_sheet, save_plate


def comparison(rows, title, output, columns=(("before-{}", "До"), ("after-{}", "После"))):
    if not all((base / state.format(time) / f"approach-{frame}.jpg").is_file()
               for state, _heading in columns for base, time, frame, _label in rows):
        return
    image = Image.new("RGB", (1920, 1376), PAPER)
    draw = ImageDraw.Draw(image)
    draw.text((32, 18), "LUMA BAY", font=font(18, True), fill=ACCENT)
    draw.text((30, 43), title, font=font(43, True), fill=WHITE)
    for column, (state, heading) in enumerate(columns):
        x = 26 + column * 945
        draw.text((x, 108), heading, font=font(23, True), fill=WHITE)
        for row, (base, time, frame, label) in enumerate(rows):
            y = 143 + row * 613
            with Image.open(base / state.format(time) / f"approach-{frame}.jpg") as view:
                image.paste(ImageOps.contain(view, (922, 576), method=Image.Resampling.LANCZOS),
                            (x, y))
            draw.text((x, y + 579), label, font=font(18), fill=ACCENT)
    save_plate(image, output)


if __name__ == "__main__":
    make_sheet(ROOT / "assets/streetscape", ROOT / ".godot/streetscape-preview/forward_plus",
               ROOT / "previews/luma-streetscape.jpg", "Городское благоустройство", {})
    for location, title, name in (("stop", "Остановка на Астер-авеню", "street"),
                                 ("quay", "Пешеходная дорожка Восточного причала", "quay")):
        base = ROOT / f".godot/street-{location}/forward_plus"
        comparison([(base, "day", 1, "Днём"), (base, "evening", 1, "Вечером")], title,
                   ROOT / f"previews/luma-streetscape-{name}.jpg")
    comparison([(ROOT / ".godot/street-home/forward_plus", "day", 1, "Жилая улица"),
                (ROOT / ".godot/street-court/forward_plus", "day", 0, "Площадь Тайд-Корт")],
               "Во дворе и на площади", ROOT / "previews/luma-streetscape-neighborhoods.jpg")
    comparison([(ROOT / ".godot/street-crossing/forward_plus", "", 1, "С тротуара"),
                (ROOT / ".godot/street-crossing-return/forward_plus", "", 2, "С пешеходного перехода")],
               "Перекрёсток на Астер-авеню", ROOT / "previews/luma-streetscape-crossing.jpg",
               columns=(("after-day", "Днём"), ("after-evening", "Вечером")))
