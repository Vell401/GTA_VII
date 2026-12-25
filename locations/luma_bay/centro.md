# Сентро · деловой район

[![Общий вид застроенного Сентро с юго-востока](previews/centro/centro.jpg)](previews/centro/centro.jpg)

В редакторе откройте **Файл → Остров Лума-Бэй**. Камера смотрит на станцию с высоты 61 м у юго-восточного края района. Для освещения как на панораме выберите **Настройки → Время суток** и выставьте **17:42**. Через 13 секунд игрового времени после открытия примера два поезда разъезжаются по обе стороны станции. **Home** показывает весь остров. Откройте **Game → Играть на плане**, чтобы начать прогулку на площади Suncrest. **V** меняет вид, **Tab** открывает транспорт.

## От площади к кафе

1. Обойдите бассейн со стороны банка. За ним видны стеклянный переход Twin Gate и красные стальные рамы Pacific Plaza.
2. По тротуару вдоль проспекта идите на восток до светофора. Перейдите проспект по зебре и поверните направо к лестнице станции Centro. Обе лестницы ведут на галерею, откуда можно выйти на любую платформу.
3. С южной стороны станции пройдите между террасами к угловому зданию Nopal Corner. Вдоль торговой улицы расположены книжный Paper Nautilus, кафе, велопарковки и два служебных переулка.
4. Для поездки на машине выберите `juniper` в меню **Tab**. Она появится на проспекте у станции, если полоса свободна.

[![Уровень глаз у банка Suncrest](previews/centro/pool.jpg)](previews/centro/pool.jpg)

## Торговая улица

[![Кофейная тележка на входе во двор Сентро](previews/centro/paloma.jpg)](previews/centro/paloma.jpg)

У Bayglass на краю тротуара стоит [стойка с букетами](previews/centro/bayglass.jpg). На восток от неё под красно-кремовыми маркизами Paper Nautilus продают [подержанные книги](previews/centro/nautilus.jpg). Второй прилавок находится у читальной галереи. Дальше, на углу у Nopal, [кофейная тележка Paloma](previews/centro/paloma.jpg) отмечает вход во двор. В сумерках ярче светят [гирлянды над столиками](previews/centro/arcade-evening.jpg).

| Модель в каталоге | Идентификатор | Треугольники от LOD 0 до последнего уровня | Коллизии |
| --- | --- | --- | ---: |
| [Стойка Bayglass](previews/centro/bayglass_flower_stand.png) | `bayglass_flower_stand` | 13 694 → 6 030 → 4 262 → 3 790 | 5 |
| [Книжная тележка](previews/centro/nautilus_book_cart.png) | `nautilus_book_cart` | 9 506 → 4 328 → 1 902 → 812 → 666 | 10 |
| [Кофейная тележка](previews/centro/paloma_coffee_cart.png) | `paloma_coffee_cart` | 16 540 → 7 917 → 4 023 → 2 497 → 1 895 → 1 839 | 17 |

Откройте **Благоустройство Luma Bay → Уличная торговля** в каталоге моделей. Прилавки сохраняются как обычные объекты плана. Это декорации без взаимодействия с продавцом.

[Озеленение, навесы и террасы](previews/centro/terraces.jpg) следуют за зданиями в Сентро. Для сдвинутой или удалённой опоры соответствующие пролёты гирлянды убираются. [Декоративный слой](terraces.gd) виден в редакторе и игре, не создаёт коллизий и не входит в экспорт плана. У витрин сохраняется отражение неба, а рисунок противоположных фасадов имитирует шейдер. Геометрия книжных полок и прилавков остаётся за стеклом.


## Кадры из Godot

| Вид | Снимки |
| --- | --- |
| С высоты | [Все четыре квартала](previews/centro/aerial.jpg) · [Вид сверху](previews/centro/plan.jpg) · [Станция и площадь](previews/centro/square.jpg) · [Западная часть](previews/centro/west.jpg) |
| По улицам | [Проспект](previews/centro/avenue.jpg) · [Вид с платформы](previews/centro/station.jpg) · [Пальмы у кафе](previews/centro/paseo.jpg) · [Перекрёсток под эстакадой](previews/centro/crossing.jpg) · [Жилая улица](previews/centro/walk.jpg) · [Пальмы](previews/centro/palms.jpg) |
| Площадь и первые этажи | [Скульптура](previews/centro/suncrest.jpg) · [Вход в Twin Gate](previews/centro/gate.jpg) · [Променад](previews/centro/promenade.jpg) · [У кафе](previews/centro/cafe.jpg) · [Терраса](previews/centro/terrace.jpg) |
| Игровой режим | [Старт у банка](previews/centro/start.jpg) · [Место водителя на проспекте](previews/centro/car.jpg) |
| Вечер | [Панорама](previews/centro/night.jpg) · [Книжный магазин](previews/centro/books.jpg) · [У бассейна](previews/centro/evening.jpg) |

Кадры сняты в Godot 4.7.2, Forward+, на RTX 5070. В редакторе размер кадра 1920 × 1080, в игровом режиме 1728 × 1080. На главном снимке прошло 792 кадра при фиксированном шаге 60 Гц. После смены ракурса редактор отрисовал ещё по 14 кадров. Для поездов на панораме используется обычное движение по расписанию. Остальные виды района сняты с прогревом от 7 кадров в редакторе и 12 кадров в игре.

## Как район устроен

[План острова](island.json) хранит застройку в штатных слоях редактора. На участке размещены 257 экземпляров архитектуры 44 типов. Вдоль домов проложены тротуары и дворы из 688 участков покрытия. По площади, дворам и торговым улицам идут 40 пешеходных маршрутов. Два дополнительных пути связывают станцию с северной стороной проспекта через переход у восточного перекрёстка. На шести автомобильных маршрутах работают 76 машин. Три линии Baylink обслуживают 8 автобусов. Оба поезда Ocean Line в предпросмотре начинают рейс из Сентро. В игре сохранены нумерация станций и подача поезда с улицы на Cabrillo.

В библиотеку добавлены две оригинальные модели. [Бассейн Suncrest](../../assets/streetscape/suncrest_mirror_pool.glb) размером 48 × 14 м собран вместе со скульптурой и подсветкой. [Столик с тремя креслами и зонтом](../../assets/streetscape/centro_cafe_terrace.glb) использован в 29 местах. Оба исходника используют генератор уличной мебели Luma Bay и общие материалы проекта. [Геометрия бассейна](../../tools/streetscape/designs/suncrest_mirror_pool.py) · [Геометрия террасы](../../tools/streetscape/designs/centro_cafe_terrace.py)

### Проверка

[Проверка Сентро](checks/check_centro.gd) загружает остров в игровом режиме. Она проверяет старт, опору и боковые просветы для пешеходов, проход с двух платформ на площадь и к магазинам, обход бассейна, подходы к прилавкам с обеих сторон и подачу машины. Физические проходы проверяются между тактами симуляции, без движения транспорта. Для запуска из корня проекта используйте команду

```powershell
godot_console.cmd --headless --path . --fixed-fps 60 --script res://locations/luma_bay/checks/check_centro.gd
```

## Сверка с референсом

| Концепт | Тот же ракурс в Godot, 61 м, 17:30 |
| --- | --- |
| [![Концепт района](previews/centro-concept.png)](previews/centro-concept.png) | [![Фактическая застройка на острове](previews/centro/reference-view.jpg)](previews/centro/reference-view.jpg) |

Сохранены габариты, расположение и порядок основных башен. Для выхода на площадь банк и Pacific Plaza развёрнуты фасадами к станции. Улица и монорельс проходят по исходным осям. На снимках первой версии за Сентро видны условные дома и рощи. Теперь редактор и игра показывают только застройку и посадки из плана. Свободные участки видны и с высоты, и с тротуара.

## Участок

[![Граница по осям четырёх проспектов, ориентиры и точка съёмки](previews/centro-site.png)](previews/centro-site.png)

Четыре крупных квартала занимают **32,5 га** вместе с улицами. Жёлтая линия идёт по осям крайних проспектов. Бирюзовая обозначает действующую кольцевую линию Ocean Line 714. Белая стрелка показывает направление взгляда с высоты 61 м. [Границы, координаты и камера](centro-site.json)

| № | Место | Что увидит игрок |
| --- | --- | --- |
| 1 | Suncrest Exchange | Напротив станции за пальмами открывается площадь с неглубоким бассейном. Бронзовая скульптура повторяет рисунок восходящего солнца на крыше банка. До главного входа ведёт дорожка вдоль воды. |
| 2 | Twin Gate | Две ступенчатые башни со стеклянным переходом над двором. В просвете между башнями виден северный хребет. |
| 3 | Pacific Plaza | Красные стальные рамы над крытой пешеходной галереей. Она ведёт от перекрёстка в сторону площади и офисных дворов. |
| 4 | Nopal Corner | К югу от станции начинается торговая улица. На углу — терракотовый фасад, рядом — кафе с террасами. Два существующих переулка оставлены для служебных входов и проезда. |

## Откуда взялся кадр

[Пробная расстановка в Godot](previews/centro-massing.jpg) показывает масштаб моделей и исходный ракурс. На её основе с помощью встроенного `imagegen` создан [визуальный референс](previews/centro-concept.png). Все снимки в [галерее](previews/centro/) сделаны непосредственно в Godot.

<details>
<summary>Промпт для референса</summary>

```text
Use case: sketch-to-render
Asset type: Cinematic environment target image for the original medium-poly open-world game Luma Bay. Create ONE gorgeous widescreen 16:9 in-engine architectural photograph of the completed Centro business district. No posters, no captions or borders.
Image 1 is the actual Godot placement study and the EDIT TARGET. Keep its exact oblique camera, same framing from 61 metres above the southeastern corner, same perspective, horizon, major tower silhouettes, station and road alignment. Dramatically dress the entire place into a convincing, richly lived-in downtown of a contemporary Californian coastal city at beautiful late-afternoon sun. The result should read like an unusually polished, artist-built console game screenshot. Crisp stylized realism, physically convincing materials on clean, slightly simplified medium-poly forms. Preserve the distinctive identity of these Luma Bay assets.
Preserve the paired stepped blue Twin Gate towers with ONE high transparent skybridge, the terraced limestone Suncrest Exchange bank with gold fan crown to their right, the crystal-topped Bellweather tower on the far right, and the red X-braced glass building left of center. Brick, terracotta and emerald retail arches. Give each landmark realistic entrance depth, mullions with variation of blinds behind glass, sun fins, roof equipment set back, elegant podiums and rich sky reflections catching warm highlights. The dark teal windows should not go black. Use the existing heights and positions as anchors, no additional supertall towers.
In the lower middle of the reference keep the Ocean Line station with its white swept wing roof, exposed turquoise ribs, two side platforms and street stairs. Two parallel slim concrete monorail beams directly OVER the sidewalk and near edge of a busy four-lane east-west boulevard, continuing smoothly across intersections. Two small silver three-car trains with dark windows and petrol-teal stripes, running opposite ways on their own tracks, one leaving the platform. Keep the train-to-building scale in the source. Match the avenue's double yellow stripe and white zebra crossings.
Replace every empty tan pad, bare lot and flat green plane with dense connected urban fabric. This is vital. Give the bank a formal pedestrian square directly opposite the station with pale jointed travertine paving, a long low mirror pool, an elegant folded bronze sculpture like a rising sun and staggered rows of tall California fan palms. Keep the street and tracks clear. A lively ribbon of cafés, awnings, kiosks, shops with actual warm interiors, arcades, planted terraces, broad shade trees, benches, street lights, traffic signals and groups of tiny natural people extends from the foreground to the platform stairs. At lower right keep the curved terracotta corner building. The near block should have a handsome varied 2-to-5-storey retail street wall, rooftop patios and pedestrian courtyards, keeping the tracks visible behind. A few tasteful colourful sedans, taxis and a turquoise city bus correctly scaled and following the lanes. Service alleys between blocks. No empty lots. Continue city blocks of mixed midrise offices and apartments into the distance on both sides, tapering to quiet hillside neighborhoods, preserving the rocky northern ridgeline and the small slivers of Pacific on the horizon. No invented water in town except the shallow plaza pool.
Lighting: low warm sunshine from the left grazing façades and palms, long readable directional shadows, fresh cool skylight in shade, blue sky and small wispy clouds, clean clear air, absolutely no fog, no orange filter. Wide coherent composition with a strong focal point at the station and bank. Full frame is a single richly detailed rendering. No HUD, no labels overlaid, no watermark, no billboards with gibberish, no real brands, no giant people or cars, no aerial highway tangle, no extra railway lines, no cyberpunk, no flat illustration, no miniature diorama or tilt-shift, no split panels.
```

</details>
