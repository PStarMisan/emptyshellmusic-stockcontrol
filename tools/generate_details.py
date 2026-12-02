#!/usr/bin/env python3
"""Seed 03: галерея (3 фото на товар), характеристики, описания, координаты складов
и поставщиков, трекинг поставок, стаж сотрудников.

Запуск: python tools/generate_details.py  →  supabase/seed/03_gallery_specs.sql
Выполнять ПОСЛЕ 02_seed.sql. Скрипт идемпотентный (можно запускать повторно).
"""
import json
import random
import sys
import uuid
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from seed_catalog import CATEGORIES, PRODUCTS, SUPPLIERS, USERS, WAREHOUSES  # noqa: E402
from generate_gallery import SPEC  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "supabase" / "seed" / "03_gallery_specs.sql"
NS = uuid.UUID("6f1c3c1e-9d1a-4b7e-9a51-3e5d0e0c1a77")


def uid(kind, key):
    return str(uuid.uuid5(NS, f"{kind}:{key}"))


def q(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(v)
    return "'" + str(v).replace("'", "''") + "'"


COUNTRY = {
    "Yamaha": ["Индонезия", "Китай", "Япония"], "Fender": ["Мексика", "Индонезия", "Китай"], "Squier": ["Индонезия", "Китай"],
    "Cort": ["Индонезия"], "Epiphone": ["Китай"], "Ibanez": ["Индонезия", "Китай"], "Casio": ["Китай"], "Roland": ["Малайзия", "Япония"],
    "Korg": ["Китай"], "Arturia": ["Франция (сборка в Китае)"], "Novation": ["Великобритания (сборка в Китае)"], "Akai": ["Китай"],
    "Nord": ["Швеция"], "Tama": ["Тайвань", "Китай"], "Zildjian": ["США"], "Sabian": ["Канада"], "Vic Firth": ["США"], "Remo": ["США"],
    "Meinl": ["Германия", "Таиланд"], "Behringer": ["Китай"], "Allen & Heath": ["Великобритания"], "Shure": ["Мексика"],
    "Audio-Technica": ["Япония", "Тайвань"], "Rode": ["Австралия"], "Focusrite": ["Великобритания (сборка в Китае)"], "JBL": ["Китай"],
    "Boss": ["Малайзия", "Тайвань"], "Ampeg": ["Китай"], "Sony": ["Таиланд"], "Beyerdynamic": ["Германия"], "AKG": ["Китай"],
    "Superlux": ["Тайвань"], "KRK": ["Китай"], "Adam Audio": ["Германия"], "D'Addario": ["США"], "Ernie Ball": ["США"],
    "Elixir": ["США"], "Savarez": ["Франция"], "Dunlop": ["США"], "Proel": ["Италия"], "Klotz": ["Германия"], "Gewa": ["Германия"],
    "Gator": ["США"], "Hercules": ["Тайвань"], "K&M": ["Германия"], "Stagg": ["Китай"], "Electro-Harmonix": ["США"], "Snark": ["Китай"],
    "Kyser": ["США"], "Duracell": ["Бельгия"], "Pioneer DJ": ["Малайзия"], "Numark": ["Китай"], "Denon DJ": ["Тайвань"],
    "Technics": ["Малайзия"], "Ortofon": ["Дания"], "Serato": ["Новая Зеландия"], "Hora": ["Румыния"], "Pirastro": ["Германия"],
    "Vandoren": ["Франция"],
}

COLORS = {
    "natural": "Натуральный", "burst": "Санбёрст", "cherryburst": "Вишнёвый санбёрст", "openpore": "Натуральный, открытые поры",
    "black": "Чёрный", "red": "Красный", "white": "Белый", "blue": "Синий металлик", "quilt": "Синий, стёганый клён",
    "butterscotch": "Butterscotch Blonde", "silver": "Серебристый", "navy": "Тёмно-синий", "gray": "Серый", "orange": "Оранжевый",
    "brown": "Коричневый", "darkred": "Тёмно-красный", "mahogany": "Махагони", "graphite": "Графитовый",
}


def specs_for(i, prod, rnd):
    cat, name, brand, unit, cost, cons, _ = prod
    kind, body, hw, label, extra = SPEC[i]
    color = COLORS.get(body, "Чёрный")
    r = rnd
    S = []  # (ключ, значение)
    weight = None
    dims = None
    warranty = 12
    if kind in ("acoustic", "classical"):
        top = r.choice(["массив ели", "ламинированная ель", "массив кедра"]) if kind == "acoustic" else r.choice(["массив кедра", "ламинированная ель"])
        S += [("Форма корпуса", "Классическая" if kind == "classical" else r.choice(["Дредноут", "Гранд-аудиториум", "Концертная"])),
              ("Верхняя дека", top), ("Обечайки и нижняя дека", r.choice(["меранти", "махагони", "сапеле", "палисандр (ламинат)"])),
              ("Гриф", r.choice(["нато", "махагони", "окуме"])), ("Накладка грифа", r.choice(["палисандр", "орех", "ятоба"])),
              ("Мензура", "650 мм"), ("Количество ладов", "19" if kind == "classical" else "20"),
              ("Ширина грифа у порожка", "52 мм" if kind == "classical" else "43 мм"),
              ("Струны", "нейлон" if kind == "classical" else "металл, 012–053"), ("Колки", "открытые, золото" if hw == "gold" else "закрытые, хром"),
              ("Покрытие", r.choice(["глянец", "матовый лак", "сатин"]))]
        weight, dims, warranty = round(r.uniform(1.8, 2.4), 1), "104 × 40 × 12", 24
    elif kind in ("strat", "lespaul", "tele", "super"):
        pk = {"strat": "SSS" if label == "Strat" else "HH", "lespaul": "HH (хамбакеры)", "tele": "SS", "super": "HH (хамбакеры)"}[kind]
        S += [("Корпус", {"lespaul": "махагони с кленовым топом", "super": "тополь / ятоба", "tele": "ольха"}.get(kind, r.choice(["ольха", "тополь"]))),
              ("Гриф", "махагони" if kind == "lespaul" else "клён, профиль «C»"),
              ("Накладка грифа", "клён" if kind in ("strat", "tele") and label != "Mustang" else "палисандр (лаурел)"),
              ("Мензура", "628 мм" if kind == "lespaul" else ("610 мм" if label == "Mustang" else "648 мм")),
              ("Количество ладов", "22" if kind in ("lespaul", "super") else "21"), ("Звукосниматели", pk),
              ("Бридж", {"strat": "тремоло винтажного типа", "lespaul": "Tune-o-matic + стоп-бар", "tele": "фиксированный, 6 сёдел", "super": "тремоло / фикс."}[kind]),
              ("Переключатель", "5-позиционный" if kind == "strat" else "3-позиционный"),
              ("Фурнитура", {"gold": "золото", "chrome": "хром", "black": "чёрный никель"}[hw])]
        weight, dims, warranty = round(r.uniform(3.2, 4.3), 1), "100 × 33 × 6", 24
    elif kind.startswith("bass"):
        S += [("Корпус", r.choice(["тополь", "агатис", "ольха"])), ("Гриф", "клён"), ("Мензура", "864 мм (34\")"),
              ("Количество струн", "4"), ("Количество ладов", r.choice(["20", "22", "24"])),
              ("Звукосниматели", "PJ" if kind == "bass_p" else r.choice(["PJ активные", "HH"])),
              ("Электроника", "пассивная" if kind == "bass_p" else r.choice(["активная, EQ 2 полосы", "пассивная"]))]
        weight, dims, warranty = round(r.uniform(3.6, 4.4), 1), "116 × 34 × 6", 24
    elif kind in ("arranger", "dpiano", "stage", "minisynth", "midikb"):
        nk = {"arranger": 61, "dpiano": 88, "stage": 73, "minisynth": 37, "midikb": {"MiniLab": 25, "Launchkey": 49, "MPK Mini": 25}.get(label, 49)}[kind]
        S += [("Количество клавиш", str(nk)),
              ("Механика", {"dpiano": "молоточковая, взвешенная", "stage": "полувзвешенная Waterfall"}.get(kind, "динамическая, синтезаторного типа")),
              ("Чувствительность к нажатию", "есть, 3 уровня" if kind != "midikb" else "есть")]
        if kind != "midikb":
            S += [("Полифония", r.choice(["48 голосов", "64 голоса", "128 голосов", "256 голосов"])),
                  ("Тембров", r.choice(["400", "622", "800", "1 200"]) if kind != "minisynth" else "256 пресетов"),
                  ("Встроенные динамики", "нет" if kind in ("stage", "minisynth") else r.choice(["2 × 6 Вт", "2 × 11 Вт", "2 × 2.5 Вт"]))]
        else:
            S += [("Пэды", "8, с подсветкой RGB"), ("Энкодеры", "8"), ("Подключение", "USB-C, MIDI out")]
        S += [("Питание", "USB / адаптер 12 В" if kind != "midikb" else "от USB"), ("Выходы", "наушники, линейный L/R" if kind != "midikb" else "USB-MIDI")]
        weight = {"arranger": 4.6, "dpiano": 14.5, "stage": 9.9, "minisynth": 2.0, "midikb": 1.8 if nk < 49 else 3.9}[kind]
        dims = {"arranger": "95 × 32 × 11", "dpiano": "131 × 26 × 15", "stage": "110 × 30 × 11", "minisynth": "52 × 23 × 7", "midikb": "35 × 18 × 5" if nk < 49 else "76 × 25 × 8"}[kind]
        warranty = 24 if kind != "midikb" else 12
    elif kind in ("drumkit", "edrum"):
        if kind == "edrum":
            S += [("Состав", "малый, 3 тома, бочка, хай-хэт, крэш, райд"), ("Пэды", "сетчатые (mesh)"), ("Звуковой модуль", "143 инструмента, 25 китов"),
                  ("Подключение", "USB-MIDI, Bluetooth-аудио"), ("Стойка", "алюминиевая рама")]
            weight, dims = 22.0, "125 × 90 × 120 (в сборе)"
        else:
            S += [("Состав", "бас-барабан 22\", томы 10\" и 12\", напольный том 16\", малый 14\""), ("Материал корпусов", "берёза" if label == "Birch" else "тополь / красное дерево"),
                  ("Стойки", "двойные ножки, хром"), ("Тарелки", "в комплект не входят"), ("Покрытие", color)]
            weight, dims = 32.0, "коробки: 2 места, 60 × 60 × 60"
        warranty = 24
    elif kind in ("cymbal", "hihat"):
        S += [("Диаметр", "16\"" if kind == "cymbal" else "14\" (пара)"), ("Сплав", "B20" if brand == "Zildjian" else "B8"),
              ("Отделка", "блестящая (brilliant)" if kind == "cymbal" else "традиционная"), ("Звучание", "яркое, быстрая атака" if kind == "cymbal" else "чёткий «чик»")]
        weight, dims, warranty = (1.1 if kind == "cymbal" else 2.2), "41 × 41 × 4", 12
    elif kind == "sticks":
        S += [("Модель", label), ("Материал", "гикори (американский орех)"), ("Наконечник", "деревянный, овальный"),
              ("Длина", "406 мм"), ("Диаметр", "14.4 мм" if label == "5A" else "13.7 мм"), ("В упаковке", "1 пара")]
        weight, dims, warranty = 0.1, "41 × 3 × 2", 0
    elif kind == "drumhead":
        S += [("Диаметр", "14\""), ("Тип", "однослойный, напыление (coated)"), ("Толщина плёнки", "10 mil"), ("Применение", "малый барабан, верхний пластик")]
        weight, dims, warranty = 0.3, "38 × 38 × 4", 0
    elif kind == "cajon":
        S += [("Корпус", "берёзовая фанера"), ("Фронтальная пластина", "сапеле"), ("Подструнник", "регулируемые струны"), ("Высота", "47 см")]
        weight, dims, warranty = 4.3, "30 × 30 × 47", 12
    elif kind == "shaker":
        S += [("Материал", "пластик ABS"), ("Наполнитель", "стальная дробь"), ("Звук", "средний, яркий")]
        weight, dims, warranty = 0.09, "15 × 5 × 5", 0
    elif kind == "bdpedal":
        S += [("Привод", "цепной, двойная цепь"), ("Колотушка", "двусторонняя (войлок/пластик)"), ("Регулировки", "пружина, угол, высота площадки")]
        weight, dims, warranty = 3.1, "35 × 22 × 18", 24
    elif kind in ("mixer", "mixer2"):
        ch = {"Q802USB": 8, "MG10XU": 10, "ZEDi-10FX": 10}[label]
        S += [("Каналов", str(ch)), ("Микрофонных входов (XLR)", "2" if ch == 8 else "4"), ("Фантомное питание", "+48 В"),
              ("Эквалайзер", "3-полосный на канал"), ("Эффекты", "нет" if label == "Q802USB" else r.choice(["24 пресета", "16 пресетов"])),
              ("USB-аудиоинтерфейс", "2 × 2, 24 бит / 192 кГц" if ch == 10 else "2 × 2, 16 бит / 48 кГц"), ("Питание", "сетевой адаптер")]
        weight, dims, warranty = round(r.uniform(1.6, 2.8), 1), "29 × 24 × 7", 24
    elif kind in ("mic", "condenser"):
        S += [("Тип", "динамический" if kind == "mic" else "конденсаторный, большая диафрагма"), ("Диаграмма направленности", "кардиоида" if kind == "condenser" else "суперкардиоида" if label == "SM58" else "кардиоида"),
              ("Частотный диапазон", "50 Гц – 15 кГц" if kind == "mic" else "20 Гц – 20 кГц"), ("Чувствительность", "−54.5 дБВ/Па" if kind == "mic" else "−37 дБВ/Па"),
              ("Сопротивление", "150 Ом" if kind == "mic" else "100 Ом"), ("Разъём", "XLR-3"), ("Питание", "не требуется" if kind == "mic" else "фантомное +48 В")]
        weight, dims, warranty = (0.3 if kind == "mic" else 0.45), "16 × 5 × 5" if kind == "mic" else "19 × 6 × 6", 24
    elif kind == "interface":
        S += [("Входы", "2 комбо XLR/Jack" if label == "2i2" else "1 комбо XLR/Jack"), ("Выходы", "2 × TRS, наушники"),
              ("Разрядность / частота", "24 бит / 192 кГц" if label == "2i2" else "24 бит / 48 кГц"), ("Фантомное питание", "+48 В"),
              ("Подключение", "USB-C" if label == "2i2" else "USB-B"), ("Совместимость", "Windows, macOS, iOS")]
        weight, dims, warranty = (0.5 if label == "2i2" else 0.3), "18 × 11 × 4", 36 if label == "2i2" else 12
    elif kind == "pa":
        S += [("Мощность", "1300 Вт (пик)" if label == "EON712" else "700 Вт (пик)"), ("НЧ-динамик", "12\"" if label == "EON712" else "10\""),
              ("ВЧ-драйвер", "1\" компрессионный"), ("Частотный диапазон", "50 Гц – 20 кГц"), ("Макс. SPL", "127 дБ" if label == "EON712" else "128 дБ"),
              ("Bluetooth", "да" if label == "EON712" else "нет"), ("Корпус", "полипропилен, крепление на стойку 35 мм")]
        weight, dims, warranty = (17.2 if label == "EON712" else 10.5), "62 × 37 × 35" if label == "EON712" else "49 × 30 × 28", 24
    elif kind in ("amp", "bassamp"):
        S += [("Мощность", {"10G": "10 Вт", "Katana": "50 Вт", "BA-108": "20 Вт"}[label]), ("Динамик", {"10G": "6\"", "Katana": "12\"", "BA-108": "8\""}[label]),
              ("Каналы", "2 (чистый / перегруз)" if label != "BA-108" else "1"), ("Эффекты", "60 эффектов Boss" if label == "Katana" else "нет"),
              ("Выход на наушники", "да"), ("AUX-вход", "да")]
        weight, dims, warranty = {"10G": 4.4, "Katana": 15.0, "BA-108": 9.1}[label], "47 × 42 × 24", 24
    elif kind in ("headphones", "djheadphones"):
        S += [("Тип", "закрытые, полноразмерные" if label != "HD681" else "полуоткрытые"), ("Драйвер", r.choice(["40 мм", "45 мм", "50 мм"])),
              ("Сопротивление", {"DT 770": "80 Ом", "K240": "55 Ом", "7506": "63 Ом", "HD681": "32 Ом"}.get(label, "38 Ом")),
              ("Частотный диапазон", "5 Гц – 35 кГц" if label == "DT 770" else "15 Гц – 28 кГц"), ("Чувствительность", r.choice(["96 дБ", "98 дБ", "106 дБ"])),
              ("Кабель", r.choice(["съёмный, 3 м прямой", "витой 3 м", "несъёмный, 3 м"])), ("Разъём", "3.5 мм + адаптер 6.3 мм")]
        weight, dims, warranty = round(r.uniform(0.22, 0.32), 2), "22 × 20 × 10", 24
    elif kind == "earpads":
        S += [("Совместимость", "ATH-M50x / M40x"), ("Материал", "протеиновая кожа, пена с памятью"), ("В упаковке", "2 шт.")]
        weight, dims, warranty = 0.08, "12 × 10 × 4", 0
    elif kind == "monitor":
        S += [("Тип", "активный, двухполосный"), ("НЧ-динамик", "5\""), ("ВЧ-динамик", "1\"" if label != "T5V" else "ленточный U-ART"),
              ("Мощность", "70 Вт" if label == "HS5" else "55 Вт"), ("Частотный диапазон", "54 Гц – 30 кГц" if label == "HS5" else "45 Гц – 35 кГц"),
              ("Входы", "XLR, TRS"), ("Продаётся", "поштучно")]
        weight, dims, warranty = round(r.uniform(5.0, 6.0), 1), "29 × 17 × 22", 24
    elif kind == "rackbox":
        S += [("Каналов", "4 стерео"), ("Регулировки", "громкость на канал"), ("Выходы", "4 × Jack 6.3 мм"), ("Питание", "адаптер в комплекте")]
        weight, dims, warranty = 0.5, "13 × 10 × 5", 12
    elif kind == "strings":
        S += [("Калибр", label), ("Материал", {"Elixir": "фосфорная бронза, покрытие Nanoweb", "Savarez": "нейлон, посеребрённая медь"}.get(brand, "никелированная сталь")),
              ("Обмотка", "круглая"), ("Количество струн", "4" if label == "45-100" else "6"), ("Натяжение", "нормальное")]
        weight, dims, warranty = 0.05, "12 × 12 × 1", 0
    elif kind == "picks":
        S += [("Толщина", "0.73 мм" if label == ".73" else "0.71 мм (medium)"), ("Материал", "Tortex (дельрин)" if label == ".73" else "целлулоид"), ("В упаковке", "12 шт."), ("Форма", "стандарт 351")]
        weight, dims, warranty = 0.02, "8 × 6 × 1", 0
    elif kind in ("cable", "xlr", "coil", "patch"):
        if kind == "coil":
            S += [("Тип", "микрофонный, 2 × 0.22 мм²" if label == "MY206" else "акустический, 2 × 2.5 мм²"), ("Оболочка", "ПВХ, гибкая"),
                  ("Экран", "спиральный, медь" if label == "MY206" else "нет"), ("Продажа", "на отрез, кратно 1 м"), ("Бухта", "100 м")]
            weight, dims = (0.05, "—") if label == "MY206" else (0.09, "—")
        elif kind == "patch":
            S += [("Количество", "6 шт."), ("Длина", "15 см"), ("Разъёмы", "угловые Jack 6.3 мм"), ("Цвета", "разноцветные")]
            weight, dims = 0.2, "18 × 12 × 3"
        else:
            S += [("Длина", label), ("Разъёмы", "Jack 6.3 — Jack 6.3" if kind == "cable" else "XLR(f) — XLR(m)"), ("Сечение жил", "0.22 мм²"),
                  ("Экран", "плетёный, медь"), ("Оболочка", "ПВХ, Ø 6 мм")]
            weight, dims = (0.25 if kind == "cable" else 0.45), "20 × 20 × 4"
        warranty = 12
    elif kind in ("gigbag", "hardcase"):
        S += [("Для", "акустической гитары" if kind == "gigbag" else "электрогитары Strat/Tele"), ("Материал", "нейлон 600D, утеплитель 20 мм" if kind == "gigbag" else "ABS-пластик, плюшевая отделка"),
              ("Карманы", "2 наружных" if kind == "gigbag" else "отсек для аксессуаров"), ("Ремни", "рюкзачные" if kind == "gigbag" else "нет, ручка"), ("Замки", "молния" if kind == "gigbag" else "3 защёлки, ключ")]
        weight, dims, warranty = (1.4 if kind == "gigbag" else 5.2), "110 × 45 × 15", 12
    elif kind in ("gstand", "micstand", "kbstand"):
        S += [("Материал", "сталь, порошковая окраска"), ("Высота", {"gstand": "регулируемая 56–70 см", "micstand": "90–160 см, журавль 75 см", "kbstand": "63–98 см, 5 положений"}[kind]),
              ("Нагрузка", {"gstand": "до 5 кг", "micstand": "до 1.5 кг", "kbstand": "до 40 кг"}[kind]), ("Складная", "да")]
        weight, dims, warranty = {"gstand": 2.0, "micstand": 3.2, "kbstand": 3.9}[kind], "90 × 12 × 12", 12
    elif kind == "pedal":
        S += [("Тип эффекта", "дисторшн" if label == "DS-1" else "фузз"), ("Регуляторы", "Level, Tone, Dist" if label == "DS-1" else "Volume, Tone, Sustain"),
              ("Байпас", "буферный" if label == "DS-1" else "истинный (true bypass)"), ("Питание", "9 В (батарея или адаптер)"), ("Потребление", "10 мА")]
        weight, dims, warranty = (0.4 if label == "DS-1" else 0.5), "13 × 7 × 6", 24
    elif kind == "tuner":
        S += [("Тип", "прищепка, вибродатчик"), ("Режимы", "гитара, бас, скрипка, хроматика"), ("Дисплей", "цветной, поворотный 360°"), ("Питание", "CR2032")]
        weight, dims, warranty = 0.03, "6 × 4 × 4", 6
    elif kind == "capo":
        S += [("Для", "6-струнной гитары"), ("Материал", "алюминий"), ("Механизм", "пружинный, быстрая установка")]
        weight, dims, warranty = 0.04, "8 × 6 × 2", 0
    elif kind == "battery":
        S += [("Типоразмер", "6LR61 (крона), 9 В"), ("Химия", "щелочная"), ("В упаковке", "2 шт."), ("Срок хранения", "5 лет")]
        weight, dims, warranty = 0.09, "10 × 7 × 2", 0
    elif kind == "strap":
        S += [("Материал", "натуральная кожа"), ("Ширина", "6 см"), ("Длина", "регулируемая 100–140 см")]
        weight, dims, warranty = 0.25, "40 × 8 × 3", 0
    elif kind in ("dj", "djall"):
        S += [("Каналов", "2" if kind == "dj" else "2 + встроенный экран 7\""), ("Джог-колёса", "есть"), ("Пэды", "16 (по 8 на деку)"),
              ("ПО", "rekordbox / Serato DJ Lite" if brand == "Pioneer DJ" else ("Serato DJ Lite" if brand == "Numark" else "Engine DJ, автономная работа")),
              ("Выходы", "Master RCA, наушники"), ("Питание", "от USB" if kind == "dj" else "аккумулятор, до 4 ч")]
        weight, dims, warranty = (2.1 if kind == "dj" else 4.8), "48 × 27 × 6", 12
    elif kind == "turntable":
        S += [("Привод", "прямой (direct drive)"), ("Скорости", "33⅓, 45, 78 об/мин"), ("Питч", "±8 / ±16 %"), ("Тонарм", "S-образный, статически сбалансирован")]
        weight, dims, warranty = 9.6, "45 × 35 × 17", 24
    elif kind == "cartridge":
        S += [("Тип", "MM, для DJ"), ("Игла", "сферическая"), ("Прижим", "3–5 г"), ("Крепление", "Concorde, без шелла")]
        weight, dims, warranty = 0.02, "6 × 3 × 2", 12
    elif kind == "slipmats":
        S += [("Материал", "войлок"), ("Диаметр", "12\""), ("В упаковке", "пара")]
        weight, dims, warranty = 0.15, "31 × 31 × 1", 0
    elif kind == "sax":
        S += [("Строй", "Es (ми-бемоль)"), ("Корпус", "латунь, лак золотистый"), ("Клапаны", "до фа-диез, с высоким фа-диез"), ("Комплект", "кейс, мундштук, лигатура")]
        weight, dims, warranty = 2.4, "70 × 30 × 18 (кейс)", 24
    elif kind == "recorder":
        S += [("Строй", "до (сопрано)"), ("Система", "немецкая"), ("Материал", "ABS-пластик")]
        weight, dims, warranty = 0.1, "32 × 4 × 4", 0
    elif kind == "violin":
        S += [("Размер", "4/4"), ("Верхняя дека", "ель"), ("Обечайки и задняя дека", "клён"), ("Комплект", "смычок, кейс, канифоль"), ("Подставка", "клён, настроена")]
        weight, dims, warranty = 1.6, "80 × 26 × 12 (кейс)", 12
    elif kind == "bow":
        S += [("Размер", "4/4"), ("Трость", "фибергласс"), ("Волос", "натуральный")]
        weight, dims, warranty = 0.07, "75 × 3 × 3", 0
    elif kind == "rosin":
        S += [("Для", "скрипка, альт"), ("Сорт", "светлая"), ("Упаковка", "футляр")]
        weight, dims, warranty = 0.03, "6 × 6 × 2", 0
    elif kind == "reeds":
        S += [("Для", "альт-саксофона"), ("Жёсткость", "2.5"), ("В упаковке", "10 шт.")]
        weight, dims, warranty = 0.04, "8 × 4 × 2", 0
    elif kind == "software":
        S += [("Тип", "электронная лицензия"), ("Форматы", "VST3, AU, AAX" if "FL Studio" not in label else "автономная DAW + VST3"),
              ("ОС", "Windows 10/11, macOS 12+"), ("Активация", "онлайн, по серийному номеру"), ("Доставка", "ключ на e-mail за 5 минут"),
              ("Обновления", "пожизненные бесплатные" if brand == "Image-Line" else "в пределах версии")]
        weight, dims, warranty = None, None, 0
    S.append(("Цвет", color if cat != "PLG" else "—"))
    country = r.choice(COUNTRY.get(brand, ["Китай"])) if cat != "PLG" else "—"
    return S, weight, dims, country, warranty


def description(prod, kind, specs):
    cat, name, brand = prod[0], prod[1], prod[2]
    sp = dict(specs)
    base = {
        "acoustic": "Звонкая акустическая гитара для дома, репетиций и квартирников. Удобный гриф и стабильный строй — хороший выбор для начинающих и продолжающих.",
        "classical": "Классическая гитара с нейлоновыми струнами: мягкий звук и широкий гриф — стандарт для музыкальных школ.",
        "strat": "Универсальная электрогитара: от чистого фанка до перегруженного рока. Удобный корпус с вырезами для игры на верхних ладах.",
        "lespaul": "Электрогитара с плотным, певучим звуком хамбакеров и долгим сустейном. Классика рока и блюза.",
        "tele": "Электрогитара с ярким «звенящим» звуком и простой надёжной конструкцией.",
        "super": "Быстрый тонкий гриф и мощные хамбакеры — для рока, метала и виртуозной игры.",
        "bass_p": "Бас-гитара с плотным, «упругим» звуком для любого стиля.", "bass_h": "Лёгкая бас-гитара с удобным грифом и гибкой электроникой.",
        "arranger": "Синтезатор с автоаккомпанементом, обучающими функциями и встроенными динамиками.",
        "dpiano": "Цифровое пианино со взвешенной молоточковой механикой — ощущение настоящего инструмента дома.",
        "stage": "Сценический инструмент для концертов: культовые тембры электропиано и органов.",
        "minisynth": "Компактный аналогово-моделирующий синтезатор с вокодером.", "midikb": "MIDI-клавиатура для домашней студии и работы в DAW.",
        "drumkit": "Акустическая ударная установка для репетиционной базы и сцены.", "edrum": "Электронная установка: тихие занятия дома в наушниках, сотни звуков.",
        "software": "Электронная лицензия. После оплаты ключ активации отправляется на e-mail, а позиция списывается с интернет-склада.",
    }.get(kind, f"{name} от {brand}. Проверенная модель из ассортимента EmptyShellMusic.")
    extra = []
    if "Мензура" in sp:
        extra.append(f"Мензура {sp['Мензура']}")
    if "Количество клавиш" in sp:
        extra.append(f"{sp['Количество клавиш']} клавиш")
    if "Мощность" in sp:
        extra.append(f"мощность {sp['Мощность']}")
    if "Тип" in sp and cat in ("PRO", "HPH"):
        extra.append(sp["Тип"])
    tail = (" " + ", ".join(extra).capitalize() + ".") if extra else ""
    return base + tail


# Координаты (Алматы и города поставщиков)
WH_GEO = {"MAIN": (43.3052, 76.9105), "SHOP": (43.2389, 76.8897), "ONLINE": (43.3369, 76.9998)}
CITY = {"Алматы": (43.2380, 76.9450), "Астана": (51.1282, 71.4304), "Шымкент": (42.3417, 69.5901), "Караганда": (49.8047, 73.1094)}
CARRIERS = ["СДЭК", "Kazpost EMS", "DPD Казахстан", "Собственная доставка поставщика", "Деловые Линии"]


def main():
    rnd = random.Random(2026)
    counters = defaultdict(int)
    L = ["-- =====================================================================",
         "-- Seed 03: галерея (3 фото на товар), характеристики, описания,",
         "-- координаты складов/поставщиков, трекинг поставок, стаж сотрудников.",
         "-- Сгенерировано tools/generate_details.py. Выполнять ПОСЛЕ 02_seed.sql.",
         "-- =====================================================================",
         "begin;", "delete from public.product_images;"]
    img_rows, upd = [], []
    for i, prod in enumerate(PRODUCTS):
        counters[prod[0]] += 1
        sku = f"ESM-{prod[0]}-{counters[prod[0]]:03d}"
        r = random.Random(sku)
        specs, weight, dims, country, warranty = specs_for(i, prod, r)
        kind = SPEC[i][0]
        desc = description(prod, kind, specs)
        spec_json = json.dumps([{"k": k, "v": v} for k, v in specs], ensure_ascii=False)
        upd.append(f"update public.products set image_path = {q(f'gallery/{sku}-1.jpg')}, description = {q(desc)}, "
                   f"specs = {q(spec_json)}::jsonb, weight_kg = {q(weight)}, dimensions_cm = {q(dims)}, "
                   f"country = {q(country)}, warranty_months = {q(warranty)} where sku = {q(sku)};")
        for n, cap in ((1, "Общий вид"), (2, "Крупный план"), (3, "На складе EmptyShellMusic" if prod[0] != "PLG" else "В работе")):
            img_rows.append(f"  ((select id from public.products where sku = {q(sku)}), {q(f'gallery/{sku}-{n}.jpg')}, {q(cap)}, {n})")
    L += upd
    L.append("insert into public.product_images(product_id, path, caption, sort_order) values\n" + ",\n".join(img_rows) + ";")
    L.append("\n-- Новая палитра категорий (Sanzo Wada, colors.elwyn.co)")
    for c in CATEGORIES:
        L.append(f"update public.categories set color = {q(c[3])} where name = {q(c[1])};")
    L.append("\n-- Координаты складов")
    for w in WAREHOUSES:
        la, lo = WH_GEO[w[1]]
        L.append(f"update public.warehouses set lat = {la}, lng = {lo} where code = {q(w[1])};")
    L.append("\n-- Координаты поставщиков")
    for s in SUPPLIERS:
        city = s[4].split(",")[0].replace("г. ", "").strip()
        la, lo = CITY.get(city, CITY["Алматы"])
        la += rnd.uniform(-0.03, 0.03)
        lo += rnd.uniform(-0.04, 0.04)
        L.append(f"update public.suppliers set city = {q(city)}, lat = {la:.4f}, lng = {lo:.4f} where name = {q(s[0])};")
    L.append("\n-- Трекинг поставок: перевозчик и номер отслеживания для отправленных заказов")
    L.append("update public.purchase_orders o set carrier = (array[" + ", ".join(q(c) for c in CARRIERS) + "])[1 + (abs(hashtext(o.number)) % "
             + str(len(CARRIERS)) + ")], tracking_no = 'ESM' || upper(substr(md5(o.number), 1, 10)) where o.status in ('ordered', 'partial', 'received');")
    L.append("\n-- Стаж сотрудников")
    for u in USERS:
        days = rnd.randint(90, 1600) if u[3] != "manager" else 2100
        L.append(f"update public.profiles set hired_at = current_date - {days} where id = '00000000-0000-4000-8000-{u[0]:012d}';")
    L.append("commit;")
    OUT.write_text("\n".join(L) + "\n", encoding="utf-8")
    print("written", OUT, len(img_rows), "images")


if __name__ == "__main__":
    main()
