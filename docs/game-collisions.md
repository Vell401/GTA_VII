# Столкновения в Game

При касании стены под углом машина и пешеход продолжают двигаться вдоль неё. Лобовое препятствие перекрывает путь. От стены можно отъехать задним ходом, из угла можно выйти обратно. Удар в край бампера поворачивает кузов. Разрушений нет.

Машины обмениваются импульсом с учётом массы. Сильный удар сдвигает припаркованный автомобиль. Когда колёса его затормозят и он успокоится, активный расчёт прекращается. Припаркованный Mesa Suntrail остаётся на месте, чтобы по ступенькам и салону можно было ходить. [Управление и вход в автодом](game.md)

Слабый толчок заставляет прохожего качнуться или сделать шаг. При изменении горизонтальной скорости на 4 м/с и больше персонаж падает и затем встаёт. Стена ограничивает размах падения. Маршрутный транспорт после удара возвращается на маршрут.

## Руль и занос

Короткое нажатие **A** или **D** слегка меняет курс. Удержание клавиши доводит колёса до предельного для текущей скорости угла. Для перестроения отпустите руль между двумя короткими поворотами в разные стороны.

На свободной широкой дуге попробуйте **Tamarack**, **Redtail** или **Corona**. Разгонитесь до 50–60 км/ч и примерно секунду удерживайте **W** и **D**. Заднюю ось начнёт сносить влево. Чтобы продолжить дугу с меньшим скольжением, отпустите **W**. Чтобы выровнять машину под газом, смените **D** на **A** примерно на 0,15–0,2 секунды и отпустите руль. Для левого поворота поменяйте **A** и **D** местами. У переднеприводного **Mistral** снос под газом заметно меньше.

Для более резкого разворота в начале поворота ненадолго зажмите **Пробел**. Ручник блокирует задние колёса. Отпустите его перед обратным движением руля. После удара приоритет у бокового сцепления шин. Помощь при выравнивании зависит от нагрузки на колёса и пропадает в воздухе.

## Дополнительный расчёт позы

Все столкновения работают без установки SDK. При наличии [Open Delirium++ 0.9.3](https://github.com/lucsss86/Open-Delirium-PlusPlus/tree/2ff3653bf97b6edf44e1572fbdea45a8fd4b871c) первые 0,72 секунды падения вблизи камеры используют физическую модель из 21 части. [Обработчик позы](../scripts/life/native_fall.gd) выделяет до двух мест в радиусе 18 м. Если оба заняты, используется обычная реакция. Перемещение по улице и упор в стены по-прежнему рассчитывает игра.

Для сравнения без модуля запустите `godot --path . -- --no-delirium` и откройте **Game → Играть**.

## Локальная сборка для Windows x64

Нужны Git, Rust с Cargo для `x86_64-pc-windows-msvc`, Visual Studio Build Tools с C++ x64, Windows SDK и Zig. Скрипт на время сборки выбирает базовый x86-64 без обязательных AVX2 и FMA. Сборка проверена с Rust 1.96, MSVC 14.44, Windows SDK 10.0.26100 и Zig 0.14.1.

Закройте игру перед заменой DLL. Из корня проекта запустите [сборку](../tools/physics/build_delirium.ps1). Если Zig уже есть в PATH, пропустите первую команду. Она устанавливает компилятор только в папку проекта.

```powershell
python -m pip install --no-deps --only-binary=:all: --target .godot/luma_delirium/compiler ziglang==0.14.1
powershell -ExecutionPolicy Bypass -File tools/physics/build_delirium.ps1
```

Для своей копии исходников добавьте `-SourcePath C:\src\Open-Delirium-PlusPlus`. Нужна чистая ревизия `2ff3653bf97b6edf44e1572fbdea45a8fd4b871c`. Путь к другому экземпляру компилятора можно указать через `-ZigPath C:\tools\zig\zig.exe`.

Скрипт загружает исходники и собирает SDK с профилем `hybrid` и мост Godot. При следующем запуске игра найдёт `delirium_physics.dll`, `delirium_studio.dll` и `delirium_studio.gdextension` в `.godot/luma_delirium/`. Библиотеки Skate и файлы других игр не нужны. После очистки `.godot` для возврата модуля повторите сборку.

Авторы указывают [GPL-3.0-only](https://github.com/lucsss86/Open-Delirium-PlusPlus/blob/2ff3653bf97b6edf44e1572fbdea45a8fd4b871c/LICENSE) для кода SDK. Числовой профиль помечен как предварительный. Перед распространением сборки отдельно проверьте [происхождение данных Arena](https://github.com/lucsss86/Open-Delirium-PlusPlus/blob/2ff3653bf97b6edf44e1572fbdea45a8fd4b871c/SDK/arena-data/provenance.json) и [сведения об источниках](https://github.com/lucsss86/Open-Delirium-PlusPlus/blob/2ff3653bf97b6edf44e1572fbdea45a8fd4b871c/CREDITS.md). В Git Luma Bay не включены DLL, профиль и исходники SDK.

## Проверки

Полный набор запускается командой `powershell -ExecutionPolicy Bypass -File tools/run_city.ps1 -Check`. Для отдельных проверок используйте Godot 4.7 из корня проекта.

```powershell
godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_contacts.gd
godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_impact_recovery.gd
godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_tyre_grip.gd
godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_sport_steering.gd
godot --headless --path . --fixed-fps 60 --script res://tools/game/player/check_pedestrian_contacts.gd
godot --headless --path . --fixed-fps 60 --script res://tools/game/check_traffic_contacts.gd
godot --headless --path . --fixed-fps 60 --script res://tools/game/player/check_native_contacts.gd -- --require-delirium
godot --headless --path . --fixed-fps 60 --script res://tools/game/player/check_native_contacts.gd -- --no-delirium
```

В обычном запуске `NATIVE_CONTACT_CHECK` допускает отсутствие SDK. С флагом `--require-delirium` проверка завершится ошибкой, если модуль не загрузился.
