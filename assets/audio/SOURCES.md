# Звуки Luma Bay

Звуки движения и интерфейса подготовлены для проекта. Короткие эффекты и звуки транспорта хранятся в WAV, 32 кГц, 16 бит. Шум шин, разгон с места, выхлоп, ветер и волна за бортом сведены в стерео. Впуск, запуск и накат сосредоточены в центре. Для фоновых звуков улицы, берега, вечернего двора и аэродрома используется стерео Ogg Vorbis, 44,1 кГц. Концы петель сведены с плавным перекрытием. Режим повтора задают файлы `.import`.

[Профили транспорта](../../scripts/audio/profiles.gd) сопоставляют модель с её двигателем. У каждой из 41 машины с ДВС свой файл запуска и свой файл плавного трогания. Функция `startup(model_id)` выбирает их по таблицам `STARTERS`, `STARTER_OVERRIDES` и `DEPART_ONLY`. Время `catch` в секундах отмечает момент, когда двигатель схватывает. В `.wav.import` точка `edit/loop_begin` в отсчётах стоит после стартера. При остановке машины двигатель возвращается к этой точке. Для уличного движения служат отдельные короткие записи `motor_` без стартера.

Для плавного трогания с места игра выбирает `depart_`, для резкого старта — `launch_`. При разгоне, сбросе газа или смене передачи этот фрагмент плавно уступает место звуку двигателя на текущих оборотах. Обороты, передача и нагрузка управляют соотношением `load_`, `pull_`, `intake_` и `exhaust_`. Таблица `ENGINES` задаёт опорные частоты воспроизведения и семейства выхлопа и наката. После отпускания педали слышен `coast_`.

У электромобилей при посадке звучит короткое реле `contactor`. На малой скорости к звуку привода добавляется `ev_approach`. При движении назад слышен `reverse`.

Громкость ходьбы, бега, приземления и шагов прохожих настраивается в [footsteps.gd](../../scripts/game/player/footsteps.gd). Уровни щелчков меню — в [menu_sounds.gd](../../scripts/audio/menu_sounds.gd).

[Звук шин](../../scripts/game/cars/tyre_audio.gd) смешивает качение, шорох бокового скольжения и более высокий тон при потере сцепления. На гравии и траве контакт с мягкой поверхностью заменяет визг. Файл `rubber.wav` содержит две равные стереопетли для левых и правых колёс. Их уровни зависят от нагрузки и скольжения каждой стороны. Начальная точка зависит от модели и пройденного расстояния. Короткий акцент `bite` звучит при резком срыве, его хвост может повториться при восстановлении сцепления на асфальте.

Методический ориентир для транспортного звука — [интервью аудиокоманды Rockstar об устройстве звука GTA V](https://www.audiotechnology.com/features/grand-theft-audio). Видеоматериалы для сравнения [GTA V, вид из салона](https://www.youtube.com/watch?v=7oFmRN0oadI&t=27s) и [GTA VI, уличное движение](https://www.rockstargames.com/VI/media/videos). Звуковые файлы из GTA в проект не входят.

## Дорожные двигатели

Звуки двигателей дорожного транспорта смонтированы из эффектов, созданных для проекта в OpenAI Sound. Для Kestrel RS использованы в том числе дубли из его одиночного демо. Запуск и холостой ход записаны в одном ресурсе. При остановке машины Godot возвращается к началу петли, минуя стартер. Звук проезжающих машин использует собственную петлю холостого хода и общий с игроком слой под нагрузкой.

| Характер мотора | Запуск и холостой ход | Трафик | Под нагрузкой | Высокие обороты |
| --- | --- | --- | --- | --- |
| Малолитражки | `compact_key` | `motor_compact` | `load_compact` | `pull_compact` |
| Городские седаны и кроссоверы | `key` | `motor_sedan` | `load_sedan` | `pull_sedan` |
| Alta R4, оппозитный мотор | `rally_key` | `motor_rally` | `load_rally` | `pull_rally` |
| Спортивная шестёрка | `sport_key` | `motor_sport` | `load_sport` | `pull_sport` |
| Спорткары V10 и V12 | `super_key` | `motor_super` | `load_super` | `pull_super` |
| Классический V8 | `old_key` | `motor_heritage` | `load_heritage` | `pull_heritage` |
| Пикапы и внедорожники | `ute_key` | `motor_ute` | `load_ute` | `pull_ute` |
| Фургоны | `van_key` | `motor_van` | `load_van` | `pull_van` |
| Mesa Suntrail | `truck_key` | `motor_mesa` | `load_mesa` | `pull_mesa` |
| Baylink Shuttle | `bus_key` | `motor_bus` | `load_bus` | `pull_bus` |
| Тягачи и грузовики | `heavy_key` | `motor_diesel` | `load_diesel` | `pull_diesel` |
| Уборочная машина | `service_key` | `motor_sweeper` | `load_sweeper` | `pull_sweeper` |
| Kestrel RS, турбочетвёрка | `hot_key` | `motor_hot` | `load_hot` | `pull_hot` |

Для ровных оборотов из дублей выбраны устойчивые участки, согласованы скорость воспроизведения и громкость, сглажены стыки. При старте слышна запись трогания, затем рабочий диапазон двигателя и впуск зависят от газа и передачи. Модели одной группы различаются настройками в [профилях транспорта](../../scripts/audio/profiles.gd).

| Группа | Плавное трогание | Полный газ | Выхлоп | Впуск |
| --- | --- | --- | --- | --- |
| Четыре цилиндра | `depart_four` | `launch_four` | `exhaust_four` | `intake_four` |
| Рядная шестёрка | `depart_six` | `launch_six` | `exhaust_six` | `intake_six` |
| Оппозитный | `depart_boxer` | `launch_boxer` | `exhaust_boxer` | `intake_boxer` |
| Высокооборотный | `depart_twelve` | `launch_twelve` | `exhaust_twelve` | `intake_twelve` |
| V8 | `depart_eight` | `launch_eight` | `exhaust_eight` | `intake_eight` |
| Рабочий транспорт | `depart_work` | `launch_work` | `exhaust_work` | `intake_work` |
| Тяжёлый дизель | `depart_freight` | `launch_freight` | `exhaust_freight` | `intake_freight` |
| Турбо Kestrel | `depart_turbo` | `launch_turbo` | `exhaust_turbo` | `intake_turbo` |

| Действие | Звуки Sound |
| --- | --- |
| Накат и торможение двигателем | `coast_light`, `coast_deep`, `coast_sport`, `coast_heavy` |
| Сброс давления и короткие хлопки выхлопа | `spill`, `vent`, `lift0`, `lift1` |
| Движение электромобилей, предупреждение на малой скорости | `motor_arc`, `motor_kelp`, `ev_approach` |
| Шум качения проезжающих машин | `passby` |

### Индивидуальные пуски и трогание

В дополнение к основным наборам у 28 автомобилей есть свои записи запуска и плавного выезда. Материал создан в OpenAI Sound. В некоторых записях холостой ход и набор оборотов дополнены дорожками двигателя из той же библиотеки Sound. Вариант выбирается по ID машины. Список ниже имеет приоритет над таблицей групп.

| Модель | Стартер и холостой ход | Плавное трогание |
| --- | --- | --- |
| Arroyo Executive | `key_arroyo` | `depart_arroyo` |
| Belltower Landau | `key_belltower` | `depart_belltower` |
| Breakwater Pickup | `key_breakwater_pickup` | `depart_breakwater_pickup` |
| Clifftop 4×4 | `key_clifftop_4x4` | `depart_clifftop_4x4` |
| Dunlin Shooting Brake | `key_dunlin` | `depart_dunlin` |
| Fulmar LM | `key_fulmar` | `depart_fulmar` |
| Glider Streamline | `key_glider` | `depart_glider` |
| Headland Crossover | `key_headland_crossover` | `depart_headland_crossover` |
| Linara Liftback | `key_linara` | `depart_linara` |
| Lowtide Mini | `key_lowtide` | `depart_lowtide` |
| Meridian GT | `key_meridian_gt` | `depart_meridian_gt` |
| Mesa Cabover | `key_mesa_camper` | `depart_mesa_camper` |
| Mistral | `key_mistral` | `depart_mistral` |
| Nacre Barchetta | `key_nacre_barchetta` | `depart_nacre_barchetta` |
| Nerezza R | `key_nerezza` | `depart_nerezza` |
| Oriole Seven | `key_oriole` | `depart_oriole` |
| Pacifica Estate | `key_pacifica_wagon` | `depart_pacifica_wagon` |
| Salt Flat 84 | `key_salt_flat` | `depart_salt_flat` |
| Saltmarsh Trail | `key_saltmarsh` | `depart_saltmarsh` |
| Solena De Luxe | `key_solena` | `depart_solena` |
| Sundial | `key_sundial` | `depart_sundial` |
| Sunline Taxi | `key_sunline_taxi` | `depart_sunline_taxi` |
| Surfside Microbus | `key_surfside` | `depart_surfside` |
| Tideline Dropside | `key_tideline` | `depart_tideline` |
| Tidepool Patrol | `key_tidepool` | `depart_tidepool` |
| Upland Rollback | `key_upland_recovery` | `depart_upland_recovery` |
| Vela Spider | `key_vela_spider` | `depart_vela_spider` |
| Wickline Step Van | `key_wickline` | `depart_wickline` |

Для Seawall, Caprietta, Cannery, Redtail и Mesa Suntrail запуск взят из их основной группы. При плавном трогании они используют отдельные дубли `depart_seawall`, `depart_caprietta`, `depart_cannery`, `depart_redtail`, `depart_mesa_suntrail`.

## Звуки шин и механики

Исходный материал для этих эффектов создан в OpenAI Sound. В игре используется PCM 16 бит, 32 кГц. Материал обрезан, выровнен по уровню и обработан эквалайзером. Для петель подобраны стыки, для разовых действий сохранены начало и затухание. Механика и задняя передача звучат в моно, дорожные слои в стерео.

| Действие | Файлы | Что вошло в монтаж |
| --- | --- | --- |
| Прямое движение | `road_car`, `air_car` | Звук катящихся шин и более низкий гул после поворота. Воздух у бокового стекла выделен из стереосигнала движения. |
| Гравий и грунт | `loose` | Шорох резины по щебню, песок и отдельные удары мелких камней. |
| Поворот и снос | `scrub`, `rubber`, `bite` | Трение протектора и скольжение резины по асфальту. В `rubber` две петли по 7,73 с для левых и правых колёс. Если колёса восстанавливают сцепление, `bite` звучит с отметки 113 мс. |
| Задний ход | `reverse` | Вращение шестерён и тихий низкий гул качения. |
| Посадка и выход | `car_in`, `car_out`, `shut` | Наружный и внутренний замки, шорох сиденья, движение двери и удар об уплотнитель. |
| Управление | `shift`, `contactor` | Два щелчка рычага коробки и механическое срабатывание реле. |
| Подвеска и кузов | `shock`, `impact` | Глухой толчок и отбой, сминание панели и затухающая россыпь осколков. |
| Тормоза | `release` | Короткий и длинный выпуск воздуха из пневматической системы и щелчок клапана. |

Слой `road_car` используется в автомобилях. При движении самолёта по земле остаётся `road`. Общий щелчок закрытия двери `shut` также звучит на воздушном транспорте, а пневматику `release` использует и поезд.

## Записи Freesound

Источник — [Freesound](https://freesound.org/). На момент отбора у перечисленных записей была указана [CC0](https://creativecommons.org/publicdomain/zero/1.0/). Использованы фрагменты OGG высокого качества. Монтаж включает фильтрацию, изменение скорости, синтез, сведение слоёв и нормализацию. Названия игровых моделей описывают назначение звука в игре. Один профиль могут использовать разные модели.

| Автор | Запись | Файлы без расширения |
| --- | --- | --- |
| csproductions | [click-seatbelt-3-cs.wav](https://freesound.org/people/csproductions/sounds/36840/) | `doors_close`, `doors_open`, `drawer_slide`, `drawer_stop`, `needle`, `radio_tune`, `stairs`, `tap_close`, `tap_open`, `ui_accept`, `ui_browse`, `ui_close`, `ui_open`, `ui_place`, `ui_save`, `ui_undo` |
| audible-edge | [AE0091 Volvo 740 GLE handbrake turn 02.flac](https://freesound.org/people/audible-edge/sounds/76805/) | `touch` |
| jpnien | [Jet interior ambience JPN.wav](https://freesound.org/people/jpnien/sounds/97395/) | `wind` |
| ftpalad | [Footsteps Sandals on Concrete.aif](https://freesound.org/people/ftpalad/sounds/119912/) | `step_sandal0`, `step_sandal1`, `step_sandal2`, `step_sandal3`, `step_stone0`, `step_stone1`, `step_stone2`, `step_stone3` |
| Flylab | [metro_open_doors.wav](https://freesound.org/people/Flylab/sounds/121878/) | `doors_open` |
| unfa | [Jet Flyby 2](https://freesound.org/people/unfa/sounds/168078/) | `crash`, `motor_aster`, `motor_cinder`, `overhead`, `touch` |
| blaukreuz | [130725_YachtIdleStart_F_4824.wav](https://freesound.org/people/blaukreuz/sounds/195743/) | `idle_yacht` |
| moto_harmony | [surf waves seagulls australia](https://freesound.org/people/moto_harmony/sounds/201284/) | `surf`, `wake` |
| qubodup | [Jet Turbine Noise.flac](https://freesound.org/people/qubodup/sounds/205581/) | `crash`, `fan_aster`, `fan_cinder`, `motor_aster`, `motor_cinder`, `stairs`, `touch` |
| eaglechopper | [Train - on-board accelerating, decelerating](https://freesound.org/people/eaglechopper/sounds/237998/) | `motor_rail`, `track` |
| supersnd | [car door opening5](https://freesound.org/people/supersnd/sounds/260078/) | `latch` |
| Sandermotions | [Car window down.WAV](https://freesound.org/people/Sandermotions/sounds/276293/) | `hydraulic` |
| GigiPiet | [tree_palm_leaves_rustling_softly.MP3](https://freesound.org/people/GigiPiet/sounds/350699/) | `rigging`, `wheel` |
| idabrandao | [Water from tap](https://freesound.org/people/idabrandao/sounds/383159/) | `kitchen_water`, `tap_close`, `tap_open` |
| RichieMcMullen | [metal_collision.wav](https://freesound.org/people/RichieMcMullen/sounds/386798/) | `crash` |
| craigsmith | [G36-10-Helicopter Constant Interior..wav](https://freesound.org/people/craigsmith/sounds/438593/) | `rotor_cabin` |
| devy32 | [Car electric window.wav](https://freesound.org/people/devy32/sounds/439247/) | `hydraulic` |
| kyles | [motorboat loud throaty diesel Indian fishing boat idle and accelerate to medium speed with revs India.flac](https://freesound.org/people/kyles/sounds/451456/) | `motor_ferry`, `motor_launch`, `motor_sloop` |
| kyles | [ferry ship engine +gear down.flac](https://freesound.org/people/kyles/sounds/454009/) | `motor_cargo`, `motor_ferry`, `motor_yacht` |
| kyles | [speed boat outboard motors low gear bubbling gurgling bassy2.flac](https://freesound.org/people/kyles/sounds/454201/) | `berth`, `idle_outboard`, `motor_brisa`, `motor_launch` |
| 15GPanskaSupsakPatrik | [12_Water_Tap.wav](https://freesound.org/people/15GPanskaSupsakPatrik/sounds/461220/) | `kitchen_water`, `tap_close`, `tap_open` |
| 15HPanska_Ruttner_Jan | [02 Seatbelt.wav](https://freesound.org/people/15HPanska_Ruttner_Jan/sounds/461675/) | `ui_accept`, `ui_place`, `ui_save` |
| drowsyprincess | [snd_footsteps_grass.wav](https://freesound.org/people/drowsyprincess/sounds/463854/) | `step_lawn0`, `step_lawn1`, `step_lawn2`, `step_lawn3` |
| AuDRoger | [metal crash 2.wav](https://freesound.org/people/AuDRoger/sounds/471192/) | `crash`, `rotor_down`, `skids` |
| papedo | [A319 takeoff airport ambience.wav](https://freesound.org/people/papedo/sounds/478217/) | `crash`, `motor_aster`, `motor_cinder`, `touch` |
| craigsmith | [R01-71-Close up Seagull.wav](https://freesound.org/people/craigsmith/sounds/479595/) | `gull` |
| BenDrain | [Ambience_City_Crickets_02.wav](https://freesound.org/people/BenDrain/sounds/488058/) | `evening` |
| BenDrain | [Ambience_City_02.wav](https://freesound.org/people/BenDrain/sounds/488060/) | `district`, `rotor_down`, `skids`, `stairs`, `wheel` |
| 4billboards | [Sailboat-wake_hissing-light_breeze.wav](https://freesound.org/people/4billboards/sounds/512126/) | `wake` |
| Fission9 | [Hiking Boot Footsteps on Grass](https://freesound.org/people/Fission9/sounds/521587/) | `step_lawn0`, `step_lawn1`, `step_lawn2`, `step_lawn3`, `step_path0`, `step_path1`, `step_path2`, `step_path3` |
| Fission9 | [Hiking Boot Footsteps on Gravel](https://freesound.org/people/Fission9/sounds/521588/) | `land0`, `land1`, `land2`, `step_gravel0`, `step_gravel1`, `step_gravel2`, `step_gravel3`, `step_path0`, `step_path1`, `step_path2`, `step_path3`, `step_run0`, `step_run1`, `step_run2`, `step_run3` |
| SiriusParsec | [Lost seagull.wav](https://freesound.org/people/SiriusParsec/sounds/532092/) | `gull2` |
| Nox_Sound | [Footsteps_Wood_Walk_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/543685/) | `berth`, `step_business0`, `step_business1`, `step_business2`, `step_business3`, `step_wood0`, `step_wood1`, `step_wood2`, `step_wood3` |
| JamGrif | [ConcreteFootsteps.wav](https://freesound.org/people/JamGrif/sounds/554380/) | `berth`, `land0`, `land1`, `land2`, `step_brick0`, `step_brick1`, `step_brick2`, `step_brick3`, `step_business0`, `step_business1`, `step_business2`, `step_business3`, `step_concrete0`, `step_concrete1`, `step_concrete2`, `step_concrete3`, `step_run0`, `step_run1`, `step_run2`, `step_run3`, `step_sandal0`, `step_sandal1`, `step_sandal2`, `step_sandal3`, `step_stone0`, `step_stone1`, `step_stone2`, `step_stone3`, `step_wood0`, `step_wood1`, `step_wood2`, `step_wood3` |
| 1888software | [lapping-waves-salish-sea-edited-fadeout.wav](https://freesound.org/people/1888software/sounds/554579/) | `berth`, `waterline` |
| Nox_Sound | [Foley_Cloth_Movement_Jacket_96khz.wav](https://freesound.org/people/Nox_Sound/sounds/555307/) | `berth`, `cloth`, `jump`, `land0`, `land1`, `land2`, `step_brick1`, `step_brick3`, `step_business1`, `step_business3`, `step_concrete1`, `step_concrete3`, `step_gravel1`, `step_gravel3`, `step_lawn1`, `step_lawn3`, `step_path1`, `step_path3`, `step_run0`, `step_run1`, `step_run2`, `step_run3`, `step_sandal1`, `step_sandal3`, `step_stone1`, `step_stone3`, `step_wood1`, `step_wood3`, `ui_close`, `ui_open` |
| NachtmahrTV | [Car Door open and close 3.wav](https://freesound.org/people/NachtmahrTV/sounds/556690/) | `rotor_down`, `skids` |
| leonelmail | [Hyundai Kona electric car - interior - car turning off - silence](https://freesound.org/people/leonelmail/sounds/579562/) | `wind` |
| SamsterBirdies | [Scrap metal dropping / crashing](https://freesound.org/people/SamsterBirdies/sounds/587443/) | `crash` |
| orlandorizo | [Car rolling on asphalt .wav](https://freesound.org/people/orlandorizo/sounds/591079/) | `road`, `touch`, `track` |
| Kimskell | [Sparrows01.wav](https://freesound.org/people/Kimskell/sounds/628949/) | `bird` |
| kyles | [outboard motor boat idle or slow rattly3 quieter.flac](https://freesound.org/people/kyles/sounds/637742/) | `idle_outboard`, `motor_rib` |
| kyles | [outboard motor boat onboard high speed.flac](https://freesound.org/people/kyles/sounds/637744/) | `motor_brisa`, `motor_rib`, `motor_yacht` |
| vestibule-door | [helicopter interior.wav](https://freesound.org/people/vestibule-door/sounds/669011/) | `rotor_down`, `skids` |
| craigsmith | [S39-02 Helicopter in; hover; land; take off.wav](https://freesound.org/people/craigsmith/sounds/675743/) | `motor_marisma` |
| zoombackcamera | [Car door closing from inside 2.wav](https://freesound.org/people/zoombackcamera/sounds/689226/) | `stairs` |
| JotrainG | [Electric Train Motor Idle - Loop (Queensland Rail InterCity Express).wav](https://freesound.org/people/JotrainG/sounds/700034/) | `inverter` |
| Sanderboah | [Helicopter interior recording](https://freesound.org/people/Sanderboah/sounds/702748/) | `rotor_cabin` |
| itinerantmonk108 | [Subway door closing](https://freesound.org/people/itinerantmonk108/sounds/705146/) | `doors_close` |
| Suhuy | [Large Ship Engine Idle](https://freesound.org/people/Suhuy/sounds/715171/) | `idle_ship`, `motor_cargo`, `motor_sloop`, `wheel` |
| Suhuy | [Large Ship Harbour Engine Idling Waves Splashes](https://freesound.org/people/Suhuy/sounds/715173/) | `idle_ship`, `idle_yacht` |
| MylieJoeMoss1996 | [Myles Moss' Car Door Closes SFX](https://freesound.org/people/MylieJoeMoss1996/sounds/737736/) | `gear_lock` |
| AndreiaSSilva35 | [Water dropping on a fountain](https://freesound.org/people/AndreiaSSilva35/sounds/743918/) | `fountain` |
| BlondPanda | [Car_Door_Closing_Dull_04](https://freesound.org/people/BlondPanda/sounds/778421/) | `gear_lock` |
| SecureSubset | [Footsteps - Stone, Rock, Concrete, Cement](https://freesound.org/people/SecureSubset/sounds/813622/) | `land0`, `land1`, `land2`, `step_brick0`, `step_brick1`, `step_brick2`, `step_brick3`, `step_concrete0`, `step_concrete1`, `step_concrete2`, `step_concrete3`, `step_gravel0`, `step_gravel1`, `step_gravel2`, `step_gravel3`, `step_lawn0`, `step_lawn1`, `step_lawn2`, `step_lawn3`, `step_path0`, `step_path1`, `step_path2`, `step_path3`, `step_run0`, `step_run1`, `step_run2`, `step_run3`, `step_stone0`, `step_stone1`, `step_stone2`, `step_stone3` |
| ViveleVent | [Tire noise on the highway / Bruit des pneus sur l'autoroute](https://freesound.org/people/ViveleVent/sounds/817389/) | `road`, `touch` |
| SoundsLikeYukon | [Helicopter hovering over Yukon River](https://freesound.org/people/SoundsLikeYukon/sounds/824994/) | `motor_oriole`, `rotor_down`, `skids` |
| Walking.With.Microphones | [The Ivolga train and its unusual sound](https://freesound.org/people/Walking.With.Microphones/sounds/832095/) | `inverter`, `motor_rail` |

## Собственные слои

`limiter_kestrel.wav` — отсечка Kestrel RS. Исходные звуки разгона, работы ограничителя и сброса газа созданы в OpenAI Sound. Из них собрана петля длиной 3,137 с, моно, 32 кГц, PCM 16 бит. При полном газе её слышно перед переключением, на предельных оборотах и при удержании ручника на месте.

Синтез без внешней записи — `airfield`, `high`, `joint`, `limit`, `stall`.

Эффекты дома находятся в [папке виллы](../../locations/casa_de_la_garza/art/audio). Ниже перечислены сцены, при монтаже которых использованы [оригинальные материалы дома](../../locations/casa_de_la_garza/SOURCES.md).

* glasshouse_travel → `stairs`
* archive_travel → `wheel`
* ventilation → `wheel`
* wardrobe_seat → `drawer_slide`, `drawer_stop`
* wardrobe_travel → `drawer_slide`, `drawer_stop`
* water → `kitchen_water`, `tap_close`, `tap_open`
* orilla → `needle`
* bunker_release → `radio_tune`
* bunker_seat → `radio_tune`
* bunker_travel → `radio_tune`
* marea_call → `radio_tune`
