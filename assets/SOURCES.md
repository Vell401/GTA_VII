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

Керамическое панно с белой цаплей для двора Каса-де-ла-Гарса создано для проекта с помощью ImageGen. Игровая текстура находится в `surfaces/casa-garza-mural.png`.

Маски листьев финиковой пальмы и хвойных ветвей (`landscape/date_frond.png`, `landscape/shore_pine_spray.png`) и карта волн (`surfaces/bay_wave_field.png`) сгенерированы для Luma Bay. Карта ветвей дуба `landscape/live_oak_bough.png` собрана из листьев Island Tree 01 по CC0.

Фотография залива в гостиной Las Terrazas снята в самой игровой сцене Luma Bay.

Плакаты девяти магазинов, книжные обложки и конверты пластинок нарисованы для Luma Bay. Атлас `surfaces/shop_prints.png` воспроизводит `scripts/buildings/shop_prints.py`.

Архитектурные модели из `assets/architecture/` созданы для Luma Bay. Исходная геометрия описана в `tools/architecture/designs/`. Команда `python tools/architecture/bake.py` собирает переносимые GLB с материалами и вывесками. Для отделки использованы перечисленные выше CC0-карты штукатурки, бетона, дерева и кирпича. Надписи на вывесках растеризуются шрифтом Aileron из поставки Pillow.

В стёклах моделей 3D-каталога отражается Астер-авеню. Панораму `sky/aster_avenue_reflections.jpg` снимает в игровой сцене скрипт `tools/architecture/capture_reflection.gd`.

Уличные предметы из `assets/streetscape/` смоделированы для Luma Bay. Исходники находятся в `tools/streetscape/designs/`. Команда `python tools/streetscape/bake.py` собирает отдельный GLB для каждого предмета. Материалы используют собственные цвета и перечисленные выше CC0-карты отделки. Файлы содержат геометрию в метрах, надписи и описания упрощённых коллизий. Импортёр Godot собирает из них физические формы, а у модульных секций сохраняет метаданные `snap_x`.

Бесшовная мелкая хвоя для изгороди Cypress собирается из собственной карты ветвей `landscape/shore_pine_spray.png`. Диффузную карту и карту нормалей встраивает в GLB `tools/streetscape/foliage.py`.

При импорте GLB в этот проект Godot создаёт статические коллизии стен, перекрытий и настилов. Скрипт `tools/architecture/import_building.gd` сохраняет проёмы мостов и галерей и исключает плоскости надписей.

Дорожные секции в `assets/roads/` смоделированы для Luma Bay по профилю оригинального моста Northspan. Городские модули используют его палитру и ту же CC0-фактуру бетона. Мастерская ссылается на исходную модель моста. Плановые иконки генерируются из геометрии секций. [Исходники и сборка](../tools/roads/) · [Геометрия Northspan](../tools/architecture/designs/northspan_crossing.py)

## Усадьба Каса-де-ла-Гарса

Пять наборов фотоматериалов Poly Haven использованы в разрешении 1K. Для каждого сохранены диффузный цвет, нормали OpenGL и шероховатость. [Терракота](https://polyhaven.com/a/terracotta_floor_tiles) · [Паркет](https://polyhaven.com/a/herringbone_parquet) · [Мрамор](https://polyhaven.com/a/marble_01) · [Дубовый шпон](https://polyhaven.com/a/oak_veneer_01) · [Коричневая кожа](https://polyhaven.com/a/brown_leather) · [CC0](https://polyhaven.com/license)

Музыка «Orilla» написана для дома. Это восьмитактовая гитарная пьеса с басом. Звуки перелива также синтезированы для проекта. Аудио хранится в `estate/audio/`. Печатная графика комнат, чертежи, текстиль и обложки созданы для обстановки Luma Bay.

Для пяти скрытых механизмов записаны отдельные синтезированные серии защёлки, движения и остановки. Позывной маяка, звон заводной цапли, аккорд оптического фильтра и шум вентилятора созданы для игры. Графика гербария, герба и реестра оружейной, морская карта 1963 года, расписание вахты, шкала радиоприёмника, этикетки и ткань коек также оригинальные. Художественные исходники находятся в `estate/glasshouse/`, `estate/wardrobe/` и `estate/refugio/`. Печатные формы убежища воспроизводит `scripts/estates/tidal_prints.py`.

Роспись для ванной `estate/azulejo.png` и вымышленная семейная фотография `estate/la-botadura.png` созданы встроенным ImageGen. Фотография «La botadura, 1963» висит в галерее напротив аркады. Изображения служат материалами видимых в игре предметов.

<details>
<summary>Промпты ImageGen для обеих игровых текстур</summary>

`azulejo.png`

> A single perfectly seamless square Iberian / Mexican hacienda azulejo floor repeat, actual game texture albedo. Top-down flat orthographic scan of four-by-four handcrafted square ceramic tiles, no outer border. Elegant antique design of late 1920s coastal California: flowing cobalt and soft petrol blue vine curlicues and acanthus petals over warm ivory glaze, a tiny muted saffron blossom at the center, fine double indigo pinline. Graceful high-contrast large-scale graphic, intricate individual real brushwork with uneven ink intensity and small authentic misregistrations, hairline craquelure and speckle, subtle handmade tile edges. A continuous seamless carpet of repeating quatrefoil interlocking elements with matching opposite edges, 4x4 total square tiles, equal grout lines, perpendicular, level, full bleed. Diffuse albedo only. No drawing-room presentation, shadows, highlights, type, text, frame, props, angle, side by side objects or mockup. This should look like genuine antique glazed Spanish artisan tile from an architectural salvage yard, not a cheap digital mandala.

`la-botadura.png`

> A single original historical family photograph for an art restorers’ California-Mexican coastal hacienda, landscape 3:2, printed on warm silver-gelatin paper, the photograph fills the whole frame without edges. 1963, the day a cedar launch was finished: a dignified middle-aged Latina woman in rolled ivory work sleeves and her young adult brother with a straw hat, natural faces in a candid half-length portrait beside their handmade wooden motor launch in a sunlit coastal boatyard. Natural happy but understated expressions, not posing theatrically, a coil of rope on the bow, curved clinker cedar planks in the near foreground. Soft distant arcade of their white mission courtyard, cypress and palm. Composition of a skilled documentary film still, period-correct clothing, warm sepia grey monochrome, rich blacks and soft silver highlights, light grain and gentle aging, amazingly specific human detail, not distressed to illegibility. Straight orthographic scan of the photographic print, full bleed image, no room mockup, no frame, no words, no logo. The people and scene are fictional and original.

</details>
