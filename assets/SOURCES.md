# Материалы Luma Bay

Звуки игры, транспорта, шагов и меню перечислены в [аудиокаталоге](audio/SOURCES.md).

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

Для острова построены [рынок Alameda](../tools/architecture/designs/alameda_mercado.py), [двор пекарни Rosal](../tools/architecture/designs/rosal_courtyard.py), [мастерская Lirio](../tools/architecture/designs/lirio_atelier.py), [диспетчерская Cabrillo](../tools/architecture/designs/cabrillo_atc.py), [прокат Arena](../tools/architecture/designs/arena_surf_club.py) и [штабель грузовых контейнеров](../tools/architecture/designs/intermodal_stack.py). Геометрия, витрины, мебель, вывески и маркировка грузов собраны в исходниках этих моделей. Для повторной сборки партии выполните `python tools/architecture/bake.py alameda_mercado rosal_courtyard lirio_atelier cabrillo_atc arena_surf_club intermodal_stack`.

Для первого выезда в Мареа созданы [кейс с концертной катушкой](../tools/streetscape/designs/concert_reel_case.py) и [коробка афиш Solstice](../tools/streetscape/designs/solstice_posters.py). [Лея и Нико](../scripts/game/jobs/contacts.gd) и [свидетель](../scripts/game/jobs/patrol_witness.gd) используют персонажей Boardwalk. [Патруль](../scripts/game/jobs/patrol_car.gd) использует кузов и колёса Juniper. Звук сирены и [музыка Side B Records](../scripts/game/jobs/record_music.gd) синтезируются в игре.

Уличные предметы из `assets/streetscape/` смоделированы для Luma Bay. Исходники находятся в `tools/streetscape/designs/`. Команда `python tools/streetscape/bake.py` собирает отдельный GLB для каждого предмета. Материалы используют собственные цвета и перечисленные выше CC0-карты отделки. Файлы содержат геометрию в метрах, надписи и описания упрощённых коллизий. Импортёр Godot собирает из них физические формы, а у модульных секций сохраняет метаданные `snap_x`.

Бесшовная мелкая хвоя для изгороди Cypress собирается из собственной карты ветвей `landscape/shore_pine_spray.png`. Диффузную карту и карту нормалей встраивает в GLB `tools/streetscape/foliage.py`.

[Mesa Suntrail 27](../previews/mesa-suntrail.jpg) — стартовый автодом для Мареа. Кузов, эмблема, мебель и предметы быта созданы для Luma Bay. Рисунок шпона и обивки задаёт [шейдер салона](../scripts/vehicles/cabin_trim.gdshader). [Модель](vehicles/mesa_suntrail.glb) · [Исходник](../tools/vehicles/designs/mesa_suntrail.py) · [Установка и точки взаимодействия](../docs/mesa-suntrail.md)

Три катера и три яхты в `assets/vessels/` смоделированы для Luma Bay. Команда `python -B tools/vessels/bake.py` собирает GLB из авторских чертежей в метрах. Ватерлиния проходит через Y = 0, нос обращён к −Z. В каждом файле записаны материалы корпуса, координаты палубы и упрощённые коллизии. [Исходники судов](../tools/vessels/designs/) · [Импорт коллизий](../tools/vessels/import_vessel.gd)

Два вертолёта и два самолёта в `assets/aircraft/` созданы для Luma Bay. Авторские корпуса, кабины, окраска и маркировка входят в GLB. Для пересборки одного борта передайте его ID команде `python -B tools/aircraft/bake.py`. Колёса и полозья стоят на Y = 0, нос обращён к −Z. Godot добавляет коллизии при импорте. Уровни детализации можно сравнить через «Сведения» в каталоге `tools/run_city.ps1 -Aircraft`. [Исходники авиации](../tools/aircraft/designs/) · [Коллекция](../previews/luma-aircraft.jpg) · [Кабины и салоны](../previews/luma-aircraft-details.jpg)

[Aster LX](../previews/aster-lx.jpg) — частный бизнес-джет на восемь пассажиров и двух пилотов. Для совместимости с сохранёнными планами у него остался ID `aster_sj90`. [Исходник](../tools/aircraft/designs/aster_sj90.py) · [Модель](aircraft/aster_sj90.glb)

[Анимации входа и шасси](../previews/game/vehicle-motion.mp4) созданы для Luma Bay. Оси петель и последовательность движений заданы в исходниках моделей. [Сборщик клипов](../tools/vehicle_motion.py) записывает `OpenDoor` для Suntrail и четырёх летательных аппаратов, а также `RetractGear` для Aster, Cinder и Marisma. [Игровой контроллер](../scripts/game/vehicle_motion.gd) воспроизводит дорожки в обоих направлениях и перемещает коллизии вместе с деталями.

При импорте GLB в этот проект Godot создаёт статические коллизии стен, перекрытий и настилов. Скрипт `tools/architecture/import_building.gd` сохраняет проёмы мостов и галерей и исключает плоскости надписей.

Дорожные секции в `assets/roads/` смоделированы для Luma Bay по профилю оригинального моста Northspan. Городские модули используют его палитру и ту же CC0-фактуру бетона. Мастерская ссылается на исходную модель моста. Плановые иконки генерируются из геометрии секций. [Исходники и сборка](../tools/roads/) · [Геометрия Northspan](../tools/architecture/designs/northspan_crossing.py)

Пешеходная брусчатка, парковый гравий, опоры Ocean Line, своды тоннелей, эстакады и развязка созданы для проекта. Свободные кривые собираются из тех же дорожных мешей, материалов и коллизий. Библиотека фонарей использует в том числе исходную модель Marina. [Пешеходные покрытия](../tools/roads/paths.py) · [Транспортные сооружения](../tools/roads/transit_tunnels.py) · [Модель фонаря](../tools/streetscape/designs/marina_streetlamp.py)

Секции улиц, парковки, развилки, три развязки, галерея под эстакадой и береговые сооружения Northspan смоделированы для Luma Bay. Надпись TIDE на стене собрана из цветных полигонов. Модели уличной мебели, магазинов, машин и судов подгружаются из каталогов проекта. У канала, причалов и залива общий шейдер воды Джунипера. [Исходники секций](../tools/roads/) · [Шейдер воды](../locations/juniper_quay/harbor_water.gdshader) · [Игровые кадры](../previews/northspan-extensions.jpg)

[План Northspan](../tools/city_editor/examples/northspan.json), склоны, размещение посадок и маршруты созданы для Luma Bay. [Виды квартала](../previews/luma-city-planning.jpg) сняты в Godot. Геометрия скал, стен и насыпей строится из [линий рельефа](../scripts/terrain/terrain_edges.gd) с перечисленными выше картами отделки. Платан, эвкалипт, кипарис и магнолия созданы в [генераторах деревьев](../scripts/streetscape/trees/). Консольный [светофор Pacific](../tools/streetscape/designs/pacific_mast_signal.py) и [шейдер линз](../shaders/pacific_signal.gdshader) разработаны для перекрёстков Northspan.

[Ocean Line 714](../locations/ocean_line/previews/ocean-line.jpg) — трёхвагонный поезд для монорельса Luma Bay. Кузова, кабины, салоны и тележки построены в [исходнике модели](../tools/ocean_line/designs/ocean_line_train.py). [Схемы линии, табло и плакаты](../tools/ocean_line/signage.py) отрисованы в Pillow со встроенным шрифтом. При импорте используются эмаль и остекление автопарка. [GLB](../locations/ocean_line/ocean_line_train.glb) · [Сцена и сборка](../locations/ocean_line/README.md)

## Каса-де-ла-Гарса

Материалы, музыка и графика виллы описаны в [реестре локации](../locations/casa_de_la_garza/SOURCES.md).
