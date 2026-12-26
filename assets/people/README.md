# Boardwalk

[Игровые кадры и бюджеты](../../previews/game/people/README.md) · [Использование](../../tools/people/README.md) · [Сборка](../../tools/people/BUILD.md)

[Библиотека Boardwalk](boardwalk.glb) создана для Luma Bay. Единица длины равна метру, Y направлена вверх. Игровая модель смотрит вдоль −Z. В ближнем плане тело и причёска собираются отдельно. В UV хранятся индексы палитры и затенение, в UV2 закодированы веса, индексы костей и локальные координаты для шейдеров. При импорте сохраняйте приложенный `.import`. Для переноса в другой редактор используйте отдельные GLB из готового пака.

[Генератор](../../scripts/life/make_walker_models.py) создаёт меши, карту принтов и ткани, портретный атлас и текстуру волос. В исходниках выделены [головы и причёски](../../scripts/life/marea_portraits.py), [основные комплекты](../../scripts/life/marea_leads.py), [горожане](../../scripts/life/marea_street.py), [бариста](../../scripts/life/marea_barista.py), [скейтер](../../scripts/life/marea_skater.py), [рыбак](../../scripts/life/marea_mariner.py), [бегунья](../../scripts/life/marea_runner.py), [фотограф](../../scripts/life/marea_photographer.py) и [турист](../../scripts/life/marea_visitor.py).

Сцену, одежду и персонажей гардероба отрисовывает Godot. [Базовые комплекты](lineup.jpg) и [варианты жителей](residents.jpg) сняты [сценарием студии](../../tools/game/player/capture_wardrobe.gd) с параметром `--lineup`. Фон [террасы](terrace.jpg) подготовлен из локальной иллюстрации Pacific `overlook.png`, созданной генератором изображений OpenAI по макету Pacific 2.0 для Luma Bay. [Концепты](../../previews/luma-people-concepts/README.md) служат ориентирами для моделирования.
