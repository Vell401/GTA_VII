# Материалы Luma Bay

Фотограмметрия поверхностей и HDR-панорама взяты из библиотеки Poly Haven по лицензии CC0. Для игры использованы карты 1K и панорама 2K.

- Асфальт Charlotte Baglioni и Dario Barresi. [Asphalt 01](https://polyhaven.com/a/asphalt_01)
- Укладка тротуарного кирпича Charlotte Baglioni. [Herringbone Pavement](https://polyhaven.com/a/herringbone_pavement)
- Трава, береговой песок и штукатурка. [Grass Ground](https://polyhaven.com/a/grass_ground), [Coast Sand 02](https://polyhaven.com/a/coast_sand_02), [Clay Plaster](https://polyhaven.com/a/clay_plaster)
- Кирпич Dimitrios Savva и Rob Tuytel для городских фронтов. [Brick Wall 003](https://polyhaven.com/a/brick_wall_003)
- Выветренная порода западного обрыва. Фотосъёмка Dario Barresi, обработка Rico Cilliers. [Rock Face 03](https://polyhaven.com/a/rock_face_03)
- Древесина настилов и бетон причала Rob Tuytel. [Fine Grained Wood](https://polyhaven.com/a/fine_grained_wood), [Concrete Floor 01](https://polyhaven.com/a/concrete_floor_01)
- HDR-небо Greg Zaal и Jarod Guest. [Kloofendal 38d Partly Cloudy (Pure Sky)](https://polyhaven.com/a/kloofendal_38d_partly_cloudy_puresky)
- Цвет и маски для оригинальных мешей крон. Исходные диффузные карты и маски сведены в RGBA-текстуры. [Island Tree 01](https://polyhaven.com/a/island_tree_01), [Jacaranda Tree](https://polyhaven.com/a/jacaranda_tree), [Pine Tree 01](https://polyhaven.com/a/pine_tree_01)

[Лицензия Poly Haven](https://polyhaven.com/license)

Маски листьев финиковой пальмы и хвойных ветвей (`landscape/date_frond.png`, `landscape/shore_pine_spray.png`) и карта волн (`surfaces/bay_wave_field.png`) сгенерированы для Luma Bay. Карта ветвей дуба `landscape/live_oak_bough.png` собрана из листьев Island Tree 01 по CC0.

Карта травинок стриженого газона `surfaces/courtyard_turf_blades.png` создана для Luma Bay. Она дополняет фотограмметрию Grass Ground рисунком отдельных листьев и их наклоном. [Исходник травинок](../tools/surfaces/bake_courtyard_turf.py)

Фотография залива в гостиной Las Terrazas снята в ранней игровой сцене Luma Bay. [Текстура гостиной](../locations/las_terrazas/art/las-terrazas-print.png)

Архитектурные модели из `assets/architecture/` созданы для Luma Bay. Исходная геометрия описана в `tools/architecture/designs/`. Команда `python tools/architecture/bake.py` собирает переносимые GLB с материалами и вывесками. Для отделки использованы перечисленные выше CC0-карты штукатурки, бетона, дерева и кирпича. Надписи на вывесках растеризуются шрифтом Aileron из поставки Pillow.

Уличные предметы из `assets/streetscape/` смоделированы для Luma Bay. Исходники находятся в `tools/streetscape/designs/`. Команда `python tools/streetscape/bake.py` собирает отдельный GLB для каждого предмета. Материалы используют собственные цвета и перечисленные выше CC0-карты отделки. Файлы содержат геометрию в метрах, надписи и описания упрощённых коллизий. Импортёр Godot собирает из них физические формы, а у модульных секций сохраняет метаданные `snap_x`.

Бесшовная мелкая хвоя для изгороди Cypress собирается из собственной карты ветвей `landscape/shore_pine_spray.png`. Диффузную карту и карту нормалей встраивает в GLB `tools/streetscape/foliage.py`.

Три катера и три яхты в `assets/vessels/` смоделированы для Luma Bay. Команда `python -B tools/vessels/bake.py` собирает GLB из авторских чертежей в метрах. Ватерлиния проходит через Y = 0, нос обращён к −Z. В каждом файле записаны материалы корпуса, координаты палубы и упрощённые коллизии. [Исходники судов](../tools/vessels/designs/) · [Импорт коллизий](../tools/vessels/import_vessel.gd)

Два вертолёта и два самолёта в `assets/aircraft/` созданы для Luma Bay. Авторские корпуса, кабины, окраска и маркировка входят в GLB. Для пересборки одного борта передайте его ID команде `python -B tools/aircraft/bake.py`. Колёса и полозья стоят на Y = 0, нос обращён к −Z. Godot добавляет коллизии при импорте. Уровни детализации можно сравнить через «Сведения» в каталоге `tools/run_city.ps1 -Aircraft`. [Исходники авиации](../tools/aircraft/designs/) · [Коллекция](../previews/luma-aircraft.jpg) · [Кабины и салоны](../previews/luma-aircraft-details.jpg)

При импорте GLB в этот проект Godot создаёт статические коллизии стен, перекрытий и настилов. Скрипт `tools/architecture/import_building.gd` сохраняет проёмы мостов и галерей и исключает плоскости надписей.

Дорожные секции в `assets/roads/` смоделированы для Luma Bay по профилю оригинального моста Northspan. Городские модули используют его палитру и ту же CC0-фактуру бетона. Мастерская ссылается на исходную модель моста. Плановые иконки генерируются из геометрии секций. [Исходники и сборка](../tools/roads/) · [Геометрия Northspan](../tools/architecture/designs/northspan_crossing.py)

Пешеходная брусчатка, парковый гравий, опоры Ocean Line, своды тоннелей, эстакады и развязка созданы для проекта. Свободные кривые собираются из тех же дорожных мешей, материалов и коллизий. Библиотека фонарей использует в том числе исходную модель Marina. [Пешеходные покрытия](../tools/roads/paths.py) · [Транспортные сооружения](../tools/roads/transit_tunnels.py) · [Модель фонаря](../tools/streetscape/designs/marina_streetlamp.py)

## Каса-де-ла-Гарса

Материалы, музыка и графика виллы описаны в [реестре локации](../locations/casa_de_la_garza/SOURCES.md).
