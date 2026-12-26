"""Export an existing standalone Boardwalk Studio with local Godot 4.7.2 templates."""

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
SCENE = "scenes/boardwalk_studio.tscn"
VERSION = "4.7.2.stable"
PRESET = """[preset.0]

name="Boardwalk"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
script_export_mode=2

[preset.0.options]

custom_template/release={template}
debug/export_console_wrapper=0
binary_format/embed_pck=false
binary_format/architecture="x86_64"
application/modify_resources=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
"""

# This script runs beside the export in an empty project. Mount the actual
# release PCK so a loose file from the source project cannot mask a missing
# resource, particularly the catalog loaded on demand.
CHECK_PACK = """extends SceneTree

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    if not ProjectSettings.load_resource_pack(args[0]):
        quit(1)
        return
    for path in ["res://scenes/boardwalk_studio.tscn", "res://assets/people/lineup.jpg",
                 "res://assets/people/residents.jpg"]:
        if load(path) == null:
            push_error("Missing export resource " + path)
            quit(1)
            return
    var out := FileAccess.open(args[1], FileAccess.WRITE)
    if out == null:
        quit(1)
        return
    out.store_string(JSON.stringify({
        "version": Engine.get_version_info().string,
        "godot": Engine.get_license_text(),
        "components": Engine.get_copyright_info(),
        "licenses": Engine.get_license_info(),
    }))
    out.close()
    quit(0)
"""

INSTRUCTIONS = r"""LUMA BAY BOARDWALK
Гардероб для Windows x86-64

Распакуйте весь архив в одну папку и дважды щёлкните Boardwalk.exe.
Оставьте Boardwalk.pck рядом с программой. Установка Godot и Python не требуется.

Выбор образа
Нажмите «Все образы» или переключайте персонажей стрелками влево и вправо.
На первой странице 17 базовых комплектов, на второй 18 жителей.
Клавиша Tab в каталоге переключает эти страницы.
На вкладках «Внешность», «Волосы» и «Одежда» подберите детали и цвета.
Tab переключает вкладки, R подбирает случайный вариант для текущего персонажа.

Просмотр
Потяните мышью за персонажа с нажатой левой кнопкой или нажимайте Q и E.
Колесо мыши, двойной щелчок или Z переключают портрет и вид в полный рост.
Кнопка «Шаг» включает и останавливает ходьбу. Пробел запускает приветствие.
L меняет освещение между закатом, днём и вечером.
Клавиша M перебирает выражения лица. Клавиша P или «Снимок»
открывает сохранение PNG с прозрачным фоном. Портрет имеет размер
1440 × 1800, фигура в полный рост 1200 × 1800. Выражение лица, ракурс
и освещение относятся к примерке и не изменяют код одежды.

Сохранение и обмен
Выберите слот клавишами 1–4 перед редактированием. Нажмите «Применить»
или Enter, чтобы записать образ в выбранный слот. Esc закрывает каталог
или отменяет несохранённые изменения.
Кнопка «Копировать» помещает код образа в буфер обмена. Чтобы открыть
полученный код, скопируйте его и нажмите «Вставить», затем «Применить».
Файл слотов хранится в %APPDATA%\Luma Bay Boardwalk\boardwalk-outfits.json

Персонажи, костюмы и анимации созданы для Luma Bay.
Фон «Терраса» подготовлен из изображения Pacific, созданного встроенным
генератором изображений OpenAI по макету Pacific 2.0 для Luma Bay.
Сведения об авторах и лицензиях Godot и библиотек находятся в LICENSES.txt.
"""


def _template(godot: Path) -> Path:
    folders = [godot.parent / "editor_data", Path.home() / "AppData/Roaming/Godot"]
    if "APPDATA" in os.environ:
        folders.insert(0, Path(os.environ["APPDATA"]) / "Godot")
    for folder in folders:
        template = folder / "export_templates" / VERSION / "windows_release_x86_64.exe"
        if template.is_file():
            return template.resolve()
    raise FileNotFoundError(f"Local Godot {VERSION} Windows x86_64 release template not found")


def _copy_project(studio: Path, project: Path) -> None:
    # Follow the entry scene and its literal resource references, including
    # on-demand loads and shader includes. No generators, benchmarks, avatar
    # controller, street audio, editor caches or unrelated user files.
    pending = {"project.godot", "default_bus_layout.tres", SCENE}
    copied = set()
    while pending:
        name = pending.pop()
        if name in copied:
            continue
        src = studio / name
        if ".." in src.parts or not src.resolve().is_relative_to(studio):
            raise ValueError(f"Resource outside the standalone studio: {name}")
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dest)
        copied.add(name)
        if src.suffix in (".glb", ".jpg", ".png"):
            pending.add(name + ".import")
        if src.suffix in (".gd", ".gdshader", ".gdshaderinc"):
            pending.add(name + ".uid")
        if src.suffix in (".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres"):
            pending.update(re.findall(r'''["']res://([\w./-]+\.\w+)["']''', dest.read_text("utf-8")))
    if 'run/main_scene="res://' + SCENE + '"' not in (project / "project.godot").read_text("utf-8"):
        raise ValueError(f"Expected a standalone Boardwalk Studio at {studio}")


def _run(godot: Path, work: Path, project: Path, name: str, *args: str) -> None:
    log = work / (name + ".log")
    command = [str(godot), "--headless", "--path", str(project), "--log-file", str(log), *args]
    env = dict(os.environ, APPDATA=str(work / "app"), TEMP=str(work), TMP=str(work))
    if godot.suffix.lower() == ".exe":
        env["LOCALAPPDATA"] = env["APPDATA"]
    result = subprocess.run(command, cwd=work, env=env, capture_output=True, timeout=300,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    report = log.read_text("utf-8", errors="replace") if log.exists() else ""
    errors = [line for line in report.splitlines() if "ERROR:" in line]
    if result.returncode or errors or not report:
        detail = "\n".join(errors) or (result.stderr or result.stdout).decode("utf-8", "replace")
        raise RuntimeError(f"Godot {name} failed ({result.returncode})\n{detail}")


def _credits(data: dict) -> str:
    if not data["godot"] or not data["components"] or not data["licenses"]:
        raise ValueError("Incomplete license information from Godot")
    lines = ["GODOT ENGINE " + data["version"], "https://godotengine.org/", "", data["godot"],
             "", "COMPONENTS AND COPYRIGHT NOTICES"]
    for component in data["components"]:
        lines += ["", component["name"]]
        for part in component["parts"]:
            lines += ["  Files: " + ", ".join(part["files"])]
            lines += ["  Copyright " + holder for holder in part["copyright"]]
            lines += ["  License: " + part["license"]]
    lines += ["", "LICENSE TEXTS"]
    for name, text in sorted(data["licenses"].items()):
        lines += ["", name, "", text]
    return "\n".join(lines) + "\n"


def export_windows(studio: Path, output: Path, godot: Path) -> None:
    """Write a release build without importing or modifying the input studio."""
    studio, output, godot = studio.resolve(strict=True), output.resolve(), godot.resolve(strict=True)
    if output.exists() or output.is_relative_to(studio) or ".git" in output.parts:
        raise ValueError(f"Choose a new output directory outside the studio: {output}")
    template = _template(godot)
    cache = ROOT / ".godot"
    if output.is_relative_to(cache):
        cache = output.parent
    cache.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="boardwalk-win-", dir=cache) as temp:
        work = Path(temp)
        project, release, probe = work / "studio", work / "release", work / "probe"
        for directory in (project, release, probe, work / "app"):
            directory.mkdir()
        _copy_project(studio, project)
        preset = PRESET.format(template=json.dumps(template.as_posix(), ensure_ascii=False))
        (project / "export_presets.cfg").write_text(preset, encoding="utf-8")
        _run(godot, work, project, "import", "--editor", "--import")
        exe, pck = release / "Boardwalk.exe", release / "Boardwalk.pck"
        _run(godot, work, project, "export", "--export-release", "Boardwalk", str(exe))
        if not exe.stat().st_size or not pck.stat().st_size:
            raise ValueError("Empty Godot Windows export")

        (probe / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        check, credits = work / "check_pack.gd", work / "credits.json"
        check.write_text(CHECK_PACK, encoding="utf-8")
        _run(godot, work, probe, "check", "--script", str(check), "--", str(pck), str(credits))
        data = json.loads(credits.read_text("utf-8"))
        if not data["version"].startswith("4.7.2-stable"):
            raise ValueError(f"Expected Godot {VERSION}, got {data['version']}")
        (release / "LICENSES.txt").write_text(_credits(data), encoding="utf-8-sig")
        (release / "README.txt").write_text(INSTRUCTIONS, encoding="utf-8-sig")
        shutil.copytree(release, output)
    print(f"Boardwalk for Windows x86_64 ({data['version']})")
    for path in sorted(output.iterdir()):
        print(f"{path.name}  {path.stat().st_size:,} bytes")
    print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studio", required=True, type=Path, help="Standalone Boardwalk project")
    parser.add_argument("--output", required=True, type=Path, help="New Windows release directory")
    parser.add_argument("--godot", required=True, type=Path, help="Local Godot 4.7.2 executable")
    args = parser.parse_args()
    try:
        export_windows(args.studio, args.output, args.godot)
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as error:
        parser.exit(1, f"Boardwalk Studio: {error}\n")
