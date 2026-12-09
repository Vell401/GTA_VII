# Структура проекта Luma Bay

Luma Bay — редактор прибрежного города на Godot. Файл [project.godot](project.godot) содержит настройки проекта и назначает главную сцену. По **F5** открывается редактор города с готовым кварталом Мареа. Режимы запуска перечислены в [AGENTS.md](AGENTS.md), а их переключение реализовано в [tools/run_city.ps1](tools/run_city.ps1).

## Карта папок

| Папка | Что в ней лежит |
| --- | --- |
| [scenes/](scenes/) | Точки входа в редактор города, дорожную мастерскую, 3D-каталог и выставочный квартал. |
| [tools/](tools/) | Код редактора и каталогов, генераторы моделей, импортёры Godot, проверки и скрипты съёмки. |
| [scripts/](scripts/) | Общая логика для сцен и инструментов. Здесь собираются дороги, создаются экземпляры моделей, настраиваются окружение, прохожие и управление посетителем. |
| [assets/](assets/) | Общие модели, текстуры и готовые ресурсы, которые можно использовать в разных сценах. |
| [locations/](locations/) | Отдельные места и крупные объекты со своими сценами, логикой и локальными ресурсами. |
| [shaders/](shaders/) | Общие шейдеры неба, растительности, витрин, фонарей, площадки редактора и дорожного освещения. Шейдеры отдельных моделей и локаций также лежат рядом с их кодом. |
| [docs/](docs/) | [Управление редактором и работа с файлами](docs/city-editor.md), [руководство по моделированию](docs/model-design.md). |
| [previews/](previews/) | Кадры из Luma Bay и листы моделей. Материалы для просмотра конкретной локации могут лежать рядом с ней. |
| [Dev Examples/](<Dev Examples/>) | Внешние визуальные референсы и примеры карты и интерфейса редактора. |

## Сцены и код, который их запускает

| Что открыть | Сцена | Где искать код |
| --- | --- | --- |
| Редактор города (**F5** или `-DevTool`) | [city_editor.tscn](scenes/city_editor.tscn) | [tools/city_editor/](tools/city_editor/) |
| Дорожная мастерская Northspan (`-RoadKit`) | [road_workshop.tscn](scenes/road_workshop.tscn) | [workshop.gd](tools/roads/workshop.gd), общие модули в [scripts/roads/](scripts/roads/) |
| 3D-каталог (`-Architecture`, `-Streetscape`, `-Vehicles`) | [asset_browser.tscn](scenes/asset_browser.tscn) | [asset_browser.gd](tools/asset_browser.gd) и [asset_browser_catalog.gd](tools/asset_browser_catalog.gd) |
| Прогулка по выставочному кварталу (`-ArchitectureTour`) | [architecture_district.tscn](scenes/architecture_district.tscn) | [district.gd](tools/architecture/district.gd) |
| Прогулка по Каса-де-ла-Гарса (`-Villa`) | [visit.tscn](locations/casa_de_la_garza/visit.tscn) | [visit.gd](locations/casa_de_la_garza/visit.gd) и [скрипты виллы](locations/casa_de_la_garza/scripts/) |

### Что лежит в `tools/city_editor/`

| Файл | За что отвечает |
| --- | --- |
| [city_editor.gd](tools/city_editor/city_editor.gd) | Связывает сцену, интерфейс, план и инструменты. |
| [shell.gd](tools/city_editor/shell.gd), [panels.gd](tools/city_editor/panels.gd) | Оболочка интерфейса, меню, панели и настройки их видимости. |
| [document.gd](tools/city_editor/document.gd) | Данные плана, отмена и повтор действий, чтение и запись JSON, экспорт сцены. |
| [starter_block.gd](tools/city_editor/starter_block.gd), [ground.gd](tools/city_editor/ground.gd) | Стартовый квартал Мареа и поверхность строительной площадки соответственно. |
| [navigation.gd](tools/city_editor/navigation.gd), [placement.gd](tools/city_editor/placement.gd) | Камера и пеший режим редактора, установка и перемещение объектов. |
| [catalog.gd](tools/city_editor/catalog.gd), [road_tool.gd](tools/city_editor/road_tool.gd) | Каталог размещаемых элементов, укладка модульных секций и рисование дорожных кривых. |

Редактируемый план сохраняется в `.json`. Экспортированный `.tscn` можно подключить к другой сцене Godot вместе с геометрией, коллизиями и освещением. Диалог сохранения нового плана начинает с `user://`, пользовательской папки Godot для этого проекта. [Работа с файлами](docs/city-editor.md#файлы)

## Модели, исходники и общая логика

| Что ищешь | Готовые ресурсы | Исходники и сборка | Код в Godot |
| --- | --- | --- | --- |
| Здания, витрины, мосты и другие архитектурные модели | [assets/architecture/](assets/architecture/) | [designs/](tools/architecture/designs/), [bake.py](tools/architecture/bake.py) | [scripts/buildings/](scripts/buildings/) |
| Лавки, остановки, фонари, ограждения и другие уличные предметы | [assets/streetscape/](assets/streetscape/) | [designs/](tools/streetscape/designs/), [bake.py](tools/streetscape/bake.py) | [scripts/streetscape/](scripts/streetscape/) |
| Автомобили и городской автопарк | [assets/vehicles/](assets/vehicles/) | [designs/](tools/vehicles/designs/), [bake.py](tools/vehicles/bake.py) | [scripts/vehicles/](scripts/vehicles/) |
| Дороги Northspan, пешеходные дорожки, тоннели, эстакады и секции под монорельс | [assets/roads/](assets/roads/), включая [освещение тоннеля](assets/roads/lighting/) | [tools/roads/](tools/roads/), сборка через [bake.py](tools/roads/bake.py) | [scripts/roads/](scripts/roads/) |
| Растительность | [assets/landscape/](assets/landscape/) хранит текстуры крон и ветвей | | [streetscape_builder.gd](scripts/streetscape/streetscape_builder.gd) собирает растения |
| Прохожие | [assets/people/](assets/people/) хранит модели и графику одежды | [make_walker_models.py](scripts/life/make_walker_models.py) | [scripts/life/](scripts/life/) хранит логику прохожих и их шейдеры |
| Поверхности и небо | [assets/surfaces/](assets/surfaces/) хранит текстуры покрытий и воды, [assets/sky/](assets/sky/) — HDR-панораму | | [scripts/world/](scripts/world/) настраивает общие материалы, свет и подсветку витрин |

Модель обычно можно найти по её ID в обеих папках. Например, у здания `citrus_market` исходник описывает геометрию, а GLB загружает Godot. Дорожные модули описаны группами в файлах мастерской, например покрытия и пешеходные соединения в `paths.py`. [Исходник здания](tools/architecture/designs/citrus_market.py) · [GLB здания](assets/architecture/citrus_market.glb) · [Исходники дорожек](tools/roads/paths.py)

В дорожном коде `road_parts.gd` содержит каталог секций, `kit_layout.gd` отвечает за раскладку и стыки, `road_curve.gd` — за свободные кривые, а `city_road_network.gd` собирает сеть по опорным точкам. [Каталог секций](scripts/roads/road_parts.gd) · [Раскладка](scripts/roads/kit_layout.gd) · [Кривые](scripts/roads/road_curve.gd) · [Сеть](scripts/roads/city_road_network.gd)

Файлы `.import` рядом с ресурсами хранят параметры импорта, а `.uid` рядом со скриптами и шейдерами — идентификаторы Godot. Происхождение материалов и лицензии записаны в [assets/SOURCES.md](assets/SOURCES.md).

## Отдельные локации

| Папка | Что в ней лежит |
| --- | --- |
| [locations/casa_de_la_garza/](locations/casa_de_la_garza/) | Вилла с двором, гаражом и интерьерами. [villa.tscn](locations/casa_de_la_garza/villa.tscn) можно поставить на карту. [visit.tscn](locations/casa_de_la_garza/visit.tscn) запускает отдельную прогулку. |
| [locations/las_terrazas/](locations/las_terrazas/) | Пентхаус Las Terrazas, локальная графика в `art/` и проверка пешего маршрута. |
| [locations/harbor_fleet/](locations/harbor_fleet/) | Катер, паром и контейнеровозы Madrigal и Juniper Sound. У каждого судна своя сцена. |
| [locations/mirador_observatory/](locations/mirador_observatory/) | Сцена и код обсерватории Мирадор. |
| [locations/ocean_line/](locations/ocean_line/) | Сцена и код поезда Ocean Line. Дорожные секции с направляющей лежат в [assets/roads/](assets/roads/). |
| [locations/paloma_wheel/](locations/paloma_wheel/) | Сцена и код колеса обозрения Палома. |

Внутри папки виллы `art/` содержит графику, материалы и звук в `art/audio/`. В `scripts/` лежит код помещений и механизмов, в `checks/` — проверки дома и проходов, в `tools/` — генераторы графики и скрипт съёмки, в `previews/` — кадры и ролики. Вилла и выставочный квартал используют общий контроллер посетителя. [Маршрут по вилле](locations/casa_de_la_garza/README.md) · [Контроллер посетителя](scripts/player/visitor.gd)

## Проверки и служебные папки

- Полный набор проверок запускается командой `powershell -ExecutionPolicy Bypass -File tools/run_city.ps1 -Check`. Список сценариев находится в [run_city.ps1](tools/run_city.ps1). Сами проверки лежат рядом с кодом редактора, дорожной мастерской, каталогов, прохожих и отдельных локаций.
- `.godot/` содержит локальный кэш редактора, импортированные ресурсы и журналы проверок. Там же могут быть временные кадры и материалы ревью.
- `.tools/` содержит локальные вспомогательные инструменты. Обе папки исключены из Git через [.gitignore](.gitignore).
- `export_templates/`, `feature_profiles/`, `script_templates/` и `text_editor_themes/` сейчас пустые. `.git/` хранит историю и метаданные репозитория.
