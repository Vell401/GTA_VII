# Звуки Luma Bay

Звуки движения и интерфейса подготовлены для проекта. Короткие эффекты и звуки транспорта хранятся в WAV, 32 кГц, 16 бит. Шины, впуск, выхлоп, накат, ветер и волна за бортом сведены в стерео. Для фоновых звуков улицы, берега, вечернего двора и аэродрома используется стерео Ogg Vorbis, 44,1 кГц. Концы петель сведены с плавным перекрытием. Режим повтора задают файлы `.import`.

[Профили транспорта](../../scripts/audio/profiles.gd) сопоставляют ID модели с базовым звуком `motor_`. У автомобилей с ДВС `load_` и `pull_` отвечают за средние и высокие обороты. В записях разгона оценена частота вспышек, затем выровнены обороты и совмещены короткие фрагменты с близкой фазой. Семь вариантов `exhaust_` сочетают полевые записи с синтезом импульсов сгорания и коротких отражений. Слой `intake_` подчёркивает открытие дросселя и момент включения следующей передачи. При отпускании газа слышен `coast_`. В таблице `ENGINES` каждому мотору назначены семейства выхлопа и наката, а также частота вспышек при 54% максимальных оборотов. У впуска и наката опорная частота выше в 1,25 и 1,21 раза соответственно. В слоях впуска и разгона основной тон ослаблен, чтобы он не гасил низкие частоты выхлопа. На малой скорости у электромобилей включается тихий сигнал `ev_approach`.

Громкость ходьбы, бега, приземления и шагов прохожих настраивается в [footsteps.gd](../../scripts/game/player/footsteps.gd). Уровни щелчков меню — в [menu_sounds.gd](../../scripts/audio/menu_sounds.gd).

[Звук шин](../../scripts/game/cars/tyre_audio.gd) смешивает качение, шорох бокового скольжения и более высокий тон при потере сцепления. На гравии и траве контакт с мягкой поверхностью заменяет визг. Файл `rubber.wav` содержит две равные стереопетли для левых и правых колёс. Их уровни зависят от нагрузки и скольжения каждой стороны. Начальная точка зависит от модели и пройденного расстояния. Короткий акцент `bite` звучит при резком срыве, его хвост может повториться при восстановлении сцепления на асфальте.

Методический ориентир для транспортного звука — [интервью аудиокоманды Rockstar об устройстве звука GTA V](https://www.audiotechnology.com/features/grand-theft-audio). При сведении использованы видеореференсы [GTA V, вид из салона](https://www.youtube.com/watch?v=7oFmRN0oadI&t=27s) и [GTA VI, уличное движение](https://www.rockstargames.com/VI/media/videos). Звуковые файлы из GTA в проект не входят.

## Записи

Источник — [Freesound](https://freesound.org/). На момент отбора у перечисленных записей была указана [CC0](https://creativecommons.org/publicdomain/zero/1.0/). Использованы фрагменты OGG высокого качества. Монтаж включает фильтрацию, изменение скорости, синтез, сведение слоёв и нормализацию. Названия игровых моделей описывают назначение звука в игре. Один профиль могут использовать разные модели.

| Автор | Запись | Файлы без расширения |
| --- | --- | --- |
| csproductions | [click-seatbelt-3-cs.wav](https://freesound.org/people/csproductions/sounds/36840/) | `doors_close`, `doors_open`, `drawer_slide`, `drawer_stop`, `needle`, `radio_tune`, `stairs`, `tap_close`, `tap_open`, `ui_accept`, `ui_browse`, `ui_close`, `ui_open`, `ui_place`, `ui_save`, `ui_undo` |
| audible-edge | [Chrysler LHS tire squeal 04 (04-25-2009).wav](https://freesound.org/people/audible-edge/sounds/71739/) | `rubber` |
| audible-edge | [AE0090 Volvo 740 GLE handbrake turn 01.flac](https://freesound.org/people/audible-edge/sounds/76804/) | `bite`, `rubber`, `scrub` |
| audible-edge | [AE0091 Volvo 740 GLE handbrake turn 02.flac](https://freesound.org/people/audible-edge/sounds/76805/) | `impact`, `touch` |
| audible-edge | [AE0092 Volvo 740 GLE handbrake turn 03.flac](https://freesound.org/people/audible-edge/sounds/76806/) | `bite`, `rubber`, `scrub` |
| jpnien | [Jet interior ambience JPN.wav](https://freesound.org/people/jpnien/sounds/97395/) | `wind` |
| ftpalad | [Footsteps Sandals on Concrete.aif](https://freesound.org/people/ftpalad/sounds/119912/) | `step_sandal0`, `step_sandal1`, `step_sandal2`, `step_sandal3`, `step_stone0`, `step_stone1`, `step_stone2`, `step_stone3` |
| Flylab | [metro_open_doors.wav](https://freesound.org/people/Flylab/sounds/121878/) | `doors_open` |
| lovretta | [Renault 19 underhood acceleration](https://freesound.org/people/lovretta/sounds/141240/) | `pull_compact` |
| alexftw123 | [Car Acceleration Inside Car.wav](https://freesound.org/people/alexftw123/sounds/152661/) | `exhaust_four`, `exhaust_six`, `load_sedan`, `load_ute`, `load_van`, `pull_sedan`, `pull_van`, `shift` |
| unfa | [Jet Flyby 2](https://freesound.org/people/unfa/sounds/168078/) | `crash`, `motor_aster`, `motor_cinder`, `overhead`, `touch` |
| fredless | [audiwhistle.mp3](https://freesound.org/people/fredless/sounds/181165/) | `coast_sport`, `shift` |
| erik90 | [car rev.wav](https://freesound.org/people/erik90/sounds/181460/) | `coast_light`, `exhaust_boxer`, `exhaust_four`, `intake_four`, `load_compact`, `load_sedan`, `pull_compact`, `pull_sedan` |
| blaukreuz | [130725_YachtIdleStart_F_4824.wav](https://freesound.org/people/blaukreuz/sounds/195743/) | `idle_yacht` |
| NHumphrey | [Car Engine Start, Idle, and Revving.wav](https://freesound.org/people/NHumphrey/sounds/200973/) | `compact_key`, `motor_compact`, `motor_mesa` |
| moto_harmony | [surf waves seagulls australia](https://freesound.org/people/moto_harmony/sounds/201284/) | `surf`, `wake` |
| qubodup | [Jet Turbine Noise.flac](https://freesound.org/people/qubodup/sounds/205581/) | `crash`, `fan_aster`, `fan_cinder`, `motor_aster`, `motor_cinder`, `stairs`, `touch` |
| SpliceSound | [Bike tire on dirt road.wav](https://freesound.org/people/SpliceSound/sounds/218301/) | `loose` |
| eaglechopper | [Train - on-board accelerating, decelerating](https://freesound.org/people/eaglechopper/sounds/237998/) | `motor_rail`, `track` |
| supersnd | [car door opening5](https://freesound.org/people/supersnd/sounds/260078/) | `latch` |
| ulose2piranha | [WRX - Exhaust sounds](https://freesound.org/people/ulose2piranha/sounds/273334/) | `exhaust_boxer`, `intake_boxer`, `load_rally`, `motor_rally`, `pull_rally` |
| Sandermotions | [Car window down.WAV](https://freesound.org/people/Sandermotions/sounds/276293/) | `hydraulic` |
| evsecrets | [Electric car start-up and drive away](https://freesound.org/people/evsecrets/sounds/324119/) | `motor_kelp` |
| golovlev.sound | [accelerating.wav](https://freesound.org/people/golovlev.sound/sounds/331336/) | `coast_heavy`, `intake_freight`, `intake_six`, `intake_work`, `pull_diesel`, `pull_mesa`, `pull_ute` |
| FFKoenigsegg20012017 | [Audi V8 Acceleration Sound](https://freesound.org/people/FFKoenigsegg20012017/sounds/339703/) | `intake_six`, `intake_twelve`, `pull_sport`, `pull_super` |
| GigiPiet | [tree_palm_leaves_rustling_softly.MP3](https://freesound.org/people/GigiPiet/sounds/350699/) | `rigging`, `wheel` |
| AndrewAlexander | [car_idle_ext_loop.wav](https://freesound.org/people/AndrewAlexander/sounds/369054/) | `load_compact`, `motor_compact`, `motor_sedan`, `pull_compact` |
| Alex_hears_things | [4WD Engine & Rev.wav](https://freesound.org/people/Alex_hears_things/sounds/379914/) | `load_mesa`, `motor_mesa`, `motor_van`, `pull_mesa`, `truck_key` |
| idabrandao | [Water from tap](https://freesound.org/people/idabrandao/sounds/383159/) | `kitchen_water`, `tap_close`, `tap_open` |
| RichieMcMullen | [metal_collision.wav](https://freesound.org/people/RichieMcMullen/sounds/386798/) | `crash`, `impact` |
| totalcult | [Train Air Brake 01.wav](https://freesound.org/people/totalcult/sounds/388568/) | `release` |
| GiocoSound | [SFX_Car_Engine_Outside_Idle.wav](https://freesound.org/people/GiocoSound/sounds/401552/) | `motor_sweeper`, `motor_ute`, `motor_van` |
| GiocoSound | [SFX_Car_Engine_Outside_Start.wav](https://freesound.org/people/GiocoSound/sounds/401558/) | `heavy_key` |
| kyles | [dune buggy muscle car approach pass medium speed nearby full engine rev and trail off to right.wav](https://freesound.org/people/kyles/sounds/413906/) | `coast_deep`, `exhaust_eight`, `exhaust_six`, `intake_eight`, `load_heritage`, `load_sport`, `load_ute`, `pull_heritage`, `pull_rally`, `pull_ute` |
| brusy | [VW Old Timer Car Start.wav](https://freesound.org/people/brusy/sounds/431850/) | `old_key` |
| craigsmith | [G36-10-Helicopter Constant Interior..wav](https://freesound.org/people/craigsmith/sounds/438593/) | `rotor_cabin` |
| devy32 | [Car electric window.wav](https://freesound.org/people/devy32/sounds/439247/) | `hydraulic` |
| kyles | [motorboat loud throaty diesel Indian fishing boat idle and accelerate to medium speed with revs India.flac](https://freesound.org/people/kyles/sounds/451456/) | `load_diesel`, `motor_ferry`, `motor_launch`, `motor_sloop` |
| kyles | [bus coach ext diesel truck engine idle throaty.flac](https://freesound.org/people/kyles/sounds/453415/) | `exhaust_freight`, `intake_freight`, `load_bus`, `load_mesa`, `load_sweeper`, `motor_diesel`, `motor_mesa`, `motor_sweeper`, `pull_sweeper` |
| kyles | [auto performance car rumbly engine idle close bassy.flac](https://freesound.org/people/kyles/sounds/453741/) | `load_heritage`, `load_ute`, `motor_heritage`, `motor_sport`, `motor_ute`, `pull_heritage`, `pull_ute` |
| kyles | [ferry ship engine +gear down.flac](https://freesound.org/people/kyles/sounds/454009/) | `motor_cargo`, `motor_ferry`, `motor_yacht` |
| kyles | [speed boat outboard motors low gear bubbling gurgling bassy2.flac](https://freesound.org/people/kyles/sounds/454201/) | `berth`, `idle_outboard`, `motor_brisa`, `motor_launch` |
| florianreichelt | [Acceleration of a Sports Car Engine like Ferrari or Lamborghini or Porsche](https://freesound.org/people/florianreichelt/sounds/457560/) | `exhaust_twelve`, `load_super`, `pull_super` |
| Fabrizio84 | [Acceleration Car](https://freesound.org/people/Fabrizio84/sounds/457958/) | `coast_deep`, `coast_light`, `lift0`, `lift1` |
| 15GPanskaSupsakPatrik | [12_Water_Tap.wav](https://freesound.org/people/15GPanskaSupsakPatrik/sounds/461220/) | `kitchen_water`, `tap_close`, `tap_open` |
| 15HPanska_Ruttner_Jan | [02 Seatbelt.wav](https://freesound.org/people/15HPanska_Ruttner_Jan/sounds/461675/) | `car_in`, `ui_accept`, `ui_place`, `ui_save` |
| drowsyprincess | [snd_footsteps_grass.wav](https://freesound.org/people/drowsyprincess/sounds/463854/) | `step_lawn0`, `step_lawn1`, `step_lawn2`, `step_lawn3` |
| AuDRoger | [metal crash 2.wav](https://freesound.org/people/AuDRoger/sounds/471192/) | `crash`, `impact`, `rotor_down`, `skids` |
| canucklovingbrit | [Truck-Diesel 07Dodge Rev.mp3](https://freesound.org/people/canucklovingbrit/sounds/478125/) | `pull_diesel` |
| papedo | [A319 takeoff airport ambience.wav](https://freesound.org/people/papedo/sounds/478217/) | `crash`, `motor_aster`, `motor_cinder`, `touch` |
| Kinoton | [Car, BMW M6, Start, Idle, Accelerate](https://freesound.org/people/Kinoton/sounds/478597/) | `coast_deep`, `load_sport`, `motor_sport`, `motor_super`, `pull_sport`, `sport_key` |
| craigsmith | [R01-71-Close up Seagull.wav](https://freesound.org/people/craigsmith/sounds/479595/) | `gull` |
| BenDrain | [Ambience_City_Crickets_02.wav](https://freesound.org/people/BenDrain/sounds/488058/) | `evening` |
| BenDrain | [Ambience_City_02.wav](https://freesound.org/people/BenDrain/sounds/488060/) | `car_in`, `car_out`, `district`, `rotor_down`, `skids`, `stairs`, `wheel` |
| editboy23 | [Import car revs on Chassis Dyno with Turbo.wav](https://freesound.org/people/editboy23/sounds/496171/) | `coast_sport`, `intake_boxer`, `intake_six`, `load_rally`, `load_sport`, `pull_sport`, `spill`, `vent` |
| marcelweiss | [S63 AMG V8 Engine Revs](https://freesound.org/people/marcelweiss/sounds/505321/) | `lift0`, `lift1` |
| 4billboards | [Sailboat-wake_hissing-light_breeze.wav](https://freesound.org/people/4billboards/sounds/512126/) | `wake` |
| Fission9 | [Hiking Boot Footsteps on Grass](https://freesound.org/people/Fission9/sounds/521587/) | `step_lawn0`, `step_lawn1`, `step_lawn2`, `step_lawn3`, `step_path0`, `step_path1`, `step_path2`, `step_path3` |
| Fission9 | [Hiking Boot Footsteps on Gravel](https://freesound.org/people/Fission9/sounds/521588/) | `land0`, `land1`, `land2`, `step_gravel0`, `step_gravel1`, `step_gravel2`, `step_gravel3`, `step_path0`, `step_path1`, `step_path2`, `step_path3`, `step_run0`, `step_run1`, `step_run2`, `step_run3` |
| Nox_Sound | [Vehicle_Car_Peugeot_308_Idle_Exterior_Loop_Mono_02.wav](https://freesound.org/people/Nox_Sound/sounds/522225/) | `motor_rally` |
| UnplugTheFridge | [Car Tires Start and Stop on Gravel Shoulder.wav](https://freesound.org/people/UnplugTheFridge/sounds/529225/) | `loose` |
| SiriusParsec | [Lost seagull.wav](https://freesound.org/people/SiriusParsec/sounds/532092/) | `gull2` |
| Nox_Sound | [Footsteps_Wood_Walk_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/543685/) | `berth`, `step_business0`, `step_business1`, `step_business2`, `step_business3`, `step_wood0`, `step_wood1`, `step_wood2`, `step_wood3` |
| JamGrif | [ConcreteFootsteps.wav](https://freesound.org/people/JamGrif/sounds/554380/) | `berth`, `car_out`, `land0`, `land1`, `land2`, `step_brick0`, `step_brick1`, `step_brick2`, `step_brick3`, `step_business0`, `step_business1`, `step_business2`, `step_business3`, `step_concrete0`, `step_concrete1`, `step_concrete2`, `step_concrete3`, `step_run0`, `step_run1`, `step_run2`, `step_run3`, `step_sandal0`, `step_sandal1`, `step_sandal2`, `step_sandal3`, `step_stone0`, `step_stone1`, `step_stone2`, `step_stone3`, `step_wood0`, `step_wood1`, `step_wood2`, `step_wood3` |
| 1888software | [lapping-waves-salish-sea-edited-fadeout.wav](https://freesound.org/people/1888software/sounds/554579/) | `berth`, `waterline` |
| Nox_Sound | [Foley_Cloth_Movement_Jacket_96khz.wav](https://freesound.org/people/Nox_Sound/sounds/555307/) | `berth`, `car_in`, `car_out`, `cloth`, `jump`, `land0`, `land1`, `land2`, `step_brick1`, `step_brick3`, `step_business1`, `step_business3`, `step_concrete1`, `step_concrete3`, `step_gravel1`, `step_gravel3`, `step_lawn1`, `step_lawn3`, `step_path1`, `step_path3`, `step_run0`, `step_run1`, `step_run2`, `step_run3`, `step_sandal1`, `step_sandal3`, `step_stone1`, `step_stone3`, `step_wood1`, `step_wood3`, `ui_close`, `ui_open` |
| ladako | [VEHCar_Hyundai IX53 Start Stop Engine Run_ladako_MONO.wav](https://freesound.org/people/ladako/sounds/555319/) | `intake_freight`, `rally_key` |
| NachtmahrTV | [Car Door open and close 3.wav](https://freesound.org/people/NachtmahrTV/sounds/556690/) | `car_in`, `car_out`, `rotor_down`, `shut`, `skids` |
| leonelmail | [Hyundai Kona electric car - interior - car turning off - silence](https://freesound.org/people/leonelmail/sounds/579562/) | `air_car`, `motor_arc`, `motor_kelp`, `reverse`, `wind` |
| myeclecticself | [Car Engine: Maserati GranTurismo Drive By 2](https://freesound.org/people/myeclecticself/sounds/585214/) | `exhaust_twelve`, `pull_heritage` |
| myeclecticself | [Car Engine: Maserati GranTurismo Switch to Sport Mode and Launch](https://freesound.org/people/myeclecticself/sounds/585215/) | `exhaust_eight`, `intake_twelve`, `load_heritage`, `load_super`, `motor_super`, `pull_super` |
| SamsterBirdies | [Scrap metal dropping / crashing](https://freesound.org/people/SamsterBirdies/sounds/587443/) | `crash`, `impact`, `shock` |
| orlandorizo | [Car rolling on asphalt .wav](https://freesound.org/people/orlandorizo/sounds/591079/) | `bite`, `impact`, `road`, `scrub`, `shock`, `touch`, `track` |
| mrrap4food | [high performance car start and idle.mp3](https://freesound.org/people/mrrap4food/sounds/619046/) | `motor_heritage`, `super_key` |
| monosfera | [palenie_opon.wav](https://freesound.org/people/monosfera/sounds/628044/) | `rubber` |
| Kimskell | [Sparrows01.wav](https://freesound.org/people/Kimskell/sounds/628949/) | `bird` |
| kyles | [auto truck pull up and stop gravel road nice tire detail.flac](https://freesound.org/people/kyles/sounds/637198/) | `loose` |
| kyles | [outboard motor boat idle or slow rattly3 quieter.flac](https://freesound.org/people/kyles/sounds/637742/) | `idle_outboard`, `motor_rib` |
| kyles | [outboard motor boat onboard high speed.flac](https://freesound.org/people/kyles/sounds/637744/) | `motor_brisa`, `motor_rib`, `motor_yacht` |
| kyles | [truck big diesel engine work up a hill sustained rev and pass by2.flac](https://freesound.org/people/kyles/sounds/637914/) | `exhaust_freight`, `load_diesel`, `pull_bus`, `pull_mesa`, `pull_sweeper` |
| kyles | [truck engine semi trailer idle deep close.flac](https://freesound.org/people/kyles/sounds/637916/) | `motor_bus`, `motor_diesel` |
| vestibule-door | [helicopter interior.wav](https://freesound.org/people/vestibule-door/sounds/669011/) | `rotor_down`, `skids` |
| TheLittleCrow | [Car Engine Contact Recording-Mini Cooper S 2019_Gear Shift.wav](https://freesound.org/people/TheLittleCrow/sounds/669623/) | `coast_light`, `load_compact`, `pull_rally` |
| craigsmith | [S39-02 Helicopter in; hover; land; take off.wav](https://freesound.org/people/craigsmith/sounds/675743/) | `motor_marisma` |
| zoombackcamera | [Car door closing from inside 2.wav](https://freesound.org/people/zoombackcamera/sounds/689226/) | `car_in`, `stairs` |
| JotrainG | [Electric Train Motor Idle - Loop (Queensland Rail InterCity Express).wav](https://freesound.org/people/JotrainG/sounds/700034/) | `inverter` |
| Sanderboah | [Helicopter interior recording](https://freesound.org/people/Sanderboah/sounds/702748/) | `rotor_cabin` |
| itinerantmonk108 | [Subway door closing](https://freesound.org/people/itinerantmonk108/sounds/705146/) | `doors_close` |
| Suhuy | [Large Ship Engine Idle](https://freesound.org/people/Suhuy/sounds/715171/) | `idle_ship`, `motor_cargo`, `motor_sloop`, `wheel` |
| Suhuy | [Large Ship Harbour Engine Idling Waves Splashes](https://freesound.org/people/Suhuy/sounds/715173/) | `idle_ship`, `idle_yacht` |
| MylieJoeMoss1996 | [Myles Moss' Car Door Closes SFX](https://freesound.org/people/MylieJoeMoss1996/sounds/737736/) | `gear_lock` |
| AndreiaSSilva35 | [Water dropping on a fountain](https://freesound.org/people/AndreiaSSilva35/sounds/743918/) | `fountain` |
| justVova | [Acceleration of an electric car](https://freesound.org/people/justVova/sounds/761685/) | `motor_arc` |
| BlondPanda | [Car_Door_Closing_Dull_04](https://freesound.org/people/BlondPanda/sounds/778421/) | `gear_lock` |
| YannSauvin | [Ford Ranger (2000) RPM variations outside 4 mics](https://freesound.org/people/YannSauvin/sounds/779214/) | `coast_heavy`, `exhaust_work`, `intake_work`, `load_bus`, `load_mesa`, `load_sedan`, `load_van`, `pull_mesa`, `pull_sedan`, `pull_sweeper`, `pull_ute` |
| joni_ompong | [truck driving sound](https://freesound.org/people/joni_ompong/sounds/785698/) | `load_sweeper`, `pull_bus` |
| Sam-Mortley | [electric car](https://freesound.org/people/Sam-Mortley/sounds/807728/) | `ev_approach` |
| SecureSubset | [Footsteps - Stone, Rock, Concrete, Cement](https://freesound.org/people/SecureSubset/sounds/813622/) | `car_out`, `land0`, `land1`, `land2`, `shock`, `step_brick0`, `step_brick1`, `step_brick2`, `step_brick3`, `step_concrete0`, `step_concrete1`, `step_concrete2`, `step_concrete3`, `step_gravel0`, `step_gravel1`, `step_gravel2`, `step_gravel3`, `step_lawn0`, `step_lawn1`, `step_lawn2`, `step_lawn3`, `step_path0`, `step_path1`, `step_path2`, `step_path3`, `step_run0`, `step_run1`, `step_run2`, `step_run3`, `step_stone0`, `step_stone1`, `step_stone2`, `step_stone3` |
| ViveleVent | [Tire noise on the highway / Bruit des pneus sur l'autoroute](https://freesound.org/people/ViveleVent/sounds/817389/) | `impact`, `passby`, `road`, `scrub`, `shock`, `touch` |
| SoundsLikeYukon | [Loud truck muffler](https://freesound.org/people/SoundsLikeYukon/sounds/820323/) | `coast_sport`, `intake_eight`, `pull_heritage`, `pull_sport` |
| SoundsLikeYukon | [Helicopter hovering over Yukon River](https://freesound.org/people/SoundsLikeYukon/sounds/824994/) | `motor_oriole`, `rotor_down`, `skids` |
| DangerLaef | [Car Volvo XC40 Int Start Run Stop](https://freesound.org/people/DangerLaef/sounds/827297/) | `car_in`, `car_out`, `impact`, `key`, `motor_sedan` |
| Walking.With.Microphones | [The Ivolga train and its unusual sound](https://freesound.org/people/Walking.With.Microphones/sounds/832095/) | `inverter`, `motor_rail` |
| Mihacappy | [3008gtrevving.wav](https://freesound.org/people/Mihacappy/sounds/865222/) | `coast_heavy`, `exhaust_work`, `intake_work`, `load_bus`, `load_diesel`, `load_van`, `pull_bus`, `pull_diesel`, `pull_sweeper`, `pull_van` |
| Mihacappy | [412_high2.wav](https://freesound.org/people/Mihacappy/sounds/874247/) | `intake_four`, `intake_twelve`, `pull_compact`, `pull_sedan`, `pull_super`, `pull_van` |
| Mihacappy | [bus_idle_pullaway.wav](https://freesound.org/people/Mihacappy/sounds/875299/) | `motor_bus` |

## Собственные слои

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
