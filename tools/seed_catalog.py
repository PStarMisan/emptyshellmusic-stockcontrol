"""Справочные данные EmptyShellMusic: склады, категории, товары, поставщики, пользователи.

Все данные вымышленные (названия моделей инструментов — реальные бренды каталога,
персональные данные сотрудников и контакты поставщиков — выдуманные).
"""

WAREHOUSES = [
    # id, code, name, address, description
    ("10000000-0000-4000-8000-000000000001", "MAIN", "Центральный склад",
     "г. Алматы, ул. Складская, 12", "Основной склад: приёмка от поставщиков и хранение"),
    ("10000000-0000-4000-8000-000000000002", "SHOP", "Магазин на Абая",
     "г. Алматы, пр. Абая, 150, ТЦ «Октава»", "Торговый зал, витрина и демо-стенды"),
    ("10000000-0000-4000-8000-000000000003", "ONLINE", "Интернет-склад",
     "г. Алматы, ул. Логистическая, 7", "Склад интернет-магазина и цифровые лицензии"),
]
WH = {w[1]: w[0] for w in WAREHOUSES}

# code, name, icon, color
CATEGORIES = [
    ("GTR", "Гитары", "guitar", "#7C3AED"),
    ("KEY", "Клавишные и синтезаторы", "piano", "#6366F1"),
    ("DRM", "Ударные и перкуссия", "drum", "#EC4899"),
    ("PRO", "Звуковое оборудование", "speaker", "#F59E0B"),
    ("HPH", "Наушники и студийный мониторинг", "headphones", "#10B981"),
    ("ACC", "Аксессуары", "cable", "#06B6D4"),
    ("DJ", "DJ-оборудование", "album", "#EF4444"),
    ("WND", "Духовые и смычковые", "violin", "#84CC16"),
    ("PLG", "Плагины для FL Studio", "plugin", "#A855F7"),
]

UNITS = [
    ("pcs", "шт", True), ("set", "компл", True), ("pair", "пара", True),
    ("pack", "уп", True), ("m", "м", False), ("lic", "лиц", True),
]

# cat, name, brand, unit, cost (закупка, ₸), consumption, image-kind or None
PRODUCTS = [
    # --- Гитары (14)
    ("GTR", "Акустическая гитара F310", "Yamaha", "pcs", 52000, "medium", "acoustic"),
    ("GTR", "Классическая гитара C40", "Yamaha", "pcs", 45000, "medium", "classical"),
    ("GTR", "Акустическая гитара CD-60S", "Fender", "pcs", 98000, "low", "acoustic2"),
    ("GTR", "Акустическая гитара AD810 OP", "Cort", "pcs", 60000, "medium", None),
    ("GTR", "Электрогитара Classic Vibe '60s Stratocaster", "Squier", "pcs", 210000, "low", "electric"),
    ("GTR", "Электрогитара Les Paul Standard '60s", "Epiphone", "pcs", 320000, "low", "lespaul"),
    ("GTR", "Электрогитара GRX70QA", "Ibanez", "pcs", 115000, "medium", None),
    ("GTR", "Электрогитара Player Telecaster", "Fender", "pcs", 420000, "low", None),
    ("GTR", "Бас-гитара Affinity Precision Bass PJ", "Squier", "pcs", 150000, "low", "bass"),
    ("GTR", "Бас-гитара GSR200", "Ibanez", "pcs", 125000, "low", None),
    ("GTR", "Бас-гитара TRBX174", "Yamaha", "pcs", 120000, "low", None),
    ("GTR", "Акустическая гитара Earth 70", "Cort", "pcs", 68000, "medium", None),
    ("GTR", "Электрогитара RG421", "Ibanez", "pcs", 180000, "low", None),
    ("GTR", "Электрогитара Sonic Mustang HH", "Squier", "pcs", 105000, "medium", None),
    # --- Клавишные (10)
    ("KEY", "Синтезатор PSR-E383", "Yamaha", "pcs", 95000, "medium", "synth"),
    ("KEY", "Синтезатор CT-S300", "Casio", "pcs", 70000, "medium", "synth2"),
    ("KEY", "Цифровое пианино FP-30X", "Roland", "pcs", 380000, "low", "piano"),
    ("KEY", "Цифровое пианино P-145", "Yamaha", "pcs", 290000, "low", None),
    ("KEY", "Синтезатор microKORG S", "Korg", "pcs", 260000, "low", "synth3"),
    ("KEY", "MIDI-клавиатура MiniLab 3", "Arturia", "pcs", 55000, "medium", "midi"),
    ("KEY", "MIDI-клавиатура Launchkey 49 MK4", "Novation", "pcs", 110000, "low", None),
    ("KEY", "MIDI-клавиатура MPK Mini MK3", "Akai", "pcs", 50000, "medium", None),
    ("KEY", "Сценическое пианино Electro 6D 73", "Nord", "pcs", 1350000, "low", None),
    ("KEY", "Цифровое пианино CDP-S110", "Casio", "pcs", 190000, "low", None),
    # --- Ударные (11)
    ("DRM", "Электронная ударная установка TD-07KV", "Roland", "set", 520000, "low", "edrum"),
    ("DRM", "Ударная установка Stage Custom Birch", "Yamaha", "set", 480000, "low", None),
    ("DRM", "Ударная установка Imperialstar 5 барабанов", "Tama", "set", 390000, "low", None),
    ("DRM", "Тарелка A Custom Crash 16\"", "Zildjian", "pcs", 98000, "low", "cymbal"),
    ("DRM", "Тарелки B8X Hi-Hat 14\"", "Sabian", "pair", 62000, "low", None),
    ("DRM", "Барабанные палочки 5A", "Vic Firth", "pair", 4200, "high", "sticks"),
    ("DRM", "Барабанные палочки 7A", "Vic Firth", "pair", 4200, "high", None),
    ("DRM", "Пластик Ambassador Coated 14\"", "Remo", "pcs", 9800, "medium", None),
    ("DRM", "Кахон Headliner HCAJ1", "Meinl", "pcs", 52000, "low", "cajon"),
    ("DRM", "Шейкер SH12", "Meinl", "pcs", 3500, "medium", None),
    ("DRM", "Педаль бас-барабана Iron Cobra 200", "Tama", "pcs", 52000, "low", None),
    # --- Звуковое оборудование (14)
    ("PRO", "Микшерный пульт Xenyx Q802USB", "Behringer", "pcs", 42000, "medium", "mixer"),
    ("PRO", "Микшерный пульт MG10XU", "Yamaha", "pcs", 95000, "low", "mixer2"),
    ("PRO", "Микшерный пульт ZEDi-10FX", "Allen & Heath", "pcs", 140000, "low", None),
    ("PRO", "Микрофон динамический SM58", "Shure", "pcs", 52000, "medium", "mic"),
    ("PRO", "Микрофон инструментальный SM57", "Shure", "pcs", 50000, "medium", None),
    ("PRO", "Микрофон конденсаторный AT2020", "Audio-Technica", "pcs", 58000, "medium", "condenser"),
    ("PRO", "Микрофон конденсаторный NT1 5th Gen", "Rode", "pcs", 120000, "low", None),
    ("PRO", "Аудиоинтерфейс Scarlett 2i2 4th Gen", "Focusrite", "pcs", 98000, "medium", "interface"),
    ("PRO", "Аудиоинтерфейс UMC22", "Behringer", "pcs", 22000, "medium", None),
    ("PRO", "Активная акустическая система EON712", "JBL", "pcs", 360000, "low", "pa"),
    ("PRO", "Активная акустическая система DBR10", "Yamaha", "pcs", 270000, "low", None),
    ("PRO", "Гитарный комбоусилитель Frontman 10G", "Fender", "pcs", 42000, "medium", "amp"),
    ("PRO", "Гитарный комбоусилитель Katana-50 MkII", "Boss", "pcs", 140000, "low", None),
    ("PRO", "Басовый комбоусилитель BA-108 V2", "Ampeg", "pcs", 85000, "low", None),
    # --- Наушники и мониторинг (10)
    ("HPH", "Студийные наушники ATH-M50x", "Audio-Technica", "pcs", 75000, "medium", "headphones"),
    ("HPH", "Студийные наушники MDR-7506", "Sony", "pcs", 52000, "medium", "headphones2"),
    ("HPH", "Студийные наушники DT 770 Pro 80 Ом", "Beyerdynamic", "pcs", 78000, "medium", None),
    ("HPH", "Студийные наушники K240 Studio", "AKG", "pcs", 30000, "medium", None),
    ("HPH", "Наушники HD681", "Superlux", "pcs", 9000, "high", None),
    ("HPH", "Студийный монитор HS5", "Yamaha", "pcs", 95000, "low", "monitor"),
    ("HPH", "Студийный монитор Rokit 5 G4", "KRK", "pcs", 110000, "low", None),
    ("HPH", "Студийный монитор T5V", "Adam Audio", "pcs", 105000, "low", None),
    ("HPH", "Усилитель для наушников HA400", "Behringer", "pcs", 15000, "low", None),
    ("HPH", "Амбушюры для ATH-M50x", "Audio-Technica", "pair", 9000, "medium", None),
    # --- Аксессуары (24)
    ("ACC", "Струны для электрогитары EXL110 10-46", "D'Addario", "set", 4200, "high", "strings"),
    ("ACC", "Струны для электрогитары Regular Slinky 10-46", "Ernie Ball", "set", 3900, "high", None),
    ("ACC", "Струны для акустики Nanoweb 11-52", "Elixir", "set", 9800, "high", "strings2"),
    ("ACC", "Струны для акустики EJ16 фосфорная бронза", "D'Addario", "set", 4500, "high", None),
    ("ACC", "Струны для бас-гитары EXL170 45-100", "D'Addario", "set", 13000, "medium", None),
    ("ACC", "Струны для классики 500AR", "Savarez", "set", 7000, "medium", None),
    ("ACC", "Медиаторы Tortex 0.73 мм (12 шт)", "Dunlop", "pack", 3600, "high", "picks"),
    ("ACC", "Медиаторы 351 Medium (12 шт)", "Fender", "pack", 2800, "high", None),
    ("ACC", "Кабель инструментальный Jack-Jack 3 м", "Proel", "pcs", 4500, "high", "cable"),
    ("ACC", "Кабель микрофонный XLR-XLR 6 м", "Proel", "pcs", 6500, "high", None),
    ("ACC", "Кабель микрофонный MY206 в бухте", "Klotz", "m", 650, "high", "coil"),
    ("ACC", "Кабель акустический 2×2.5 мм² в бухте", "Klotz", "m", 900, "medium", None),
    ("ACC", "Чехол для акустической гитары утеплённый", "Gewa", "pcs", 12000, "medium", "gigbag"),
    ("ACC", "Кейс для электрогитары жёсткий", "Gator", "pcs", 38000, "low", None),
    ("ACC", "Стойка гитарная GS414B", "Hercules", "pcs", 14000, "medium", None),
    ("ACC", "Стойка микрофонная «журавль» 210/9", "K&M", "pcs", 22000, "medium", "micstand"),
    ("ACC", "Стойка для клавишных X-образная", "Stagg", "pcs", 11000, "medium", None),
    ("ACC", "Педаль эффектов DS-1 Distortion", "Boss", "pcs", 42000, "medium", "pedal"),
    ("ACC", "Педаль эффектов Big Muff Pi", "Electro-Harmonix", "pcs", 52000, "low", None),
    ("ACC", "Тюнер-прищепка ST-2", "Snark", "pcs", 6000, "high", "tuner"),
    ("ACC", "Каподастр KG6", "Kyser", "pcs", 9000, "medium", None),
    ("ACC", "Батарейка 9V (2 шт)", "Duracell", "pack", 2400, "high", None),
    ("ACC", "Ремень гитарный кожаный", "Fender", "pcs", 8000, "medium", None),
    ("ACC", "Патч-кабели для педалборда (6 шт)", "Ernie Ball", "set", 7500, "medium", None),
    # --- DJ (8)
    ("DJ", "DJ-контроллер DDJ-FLX4", "Pioneer DJ", "pcs", 160000, "low", "djcontroller"),
    ("DJ", "DJ-контроллер DDJ-REV1", "Pioneer DJ", "pcs", 150000, "low", None),
    ("DJ", "DJ-контроллер Mixtrack Pro FX", "Numark", "pcs", 95000, "medium", "djcontroller2"),
    ("DJ", "DJ-система Prime Go", "Denon DJ", "pcs", 520000, "low", None),
    ("DJ", "Проигрыватель винила SL-1200MK7", "Technics", "pcs", 520000, "low", "turntable"),
    ("DJ", "Картридж Concorde Mix", "Ortofon", "pcs", 52000, "low", None),
    ("DJ", "Слипматы Serato", "Serato", "pair", 9000, "medium", None),
    ("DJ", "DJ-наушники HDJ-X5", "Pioneer DJ", "pcs", 62000, "medium", None),
    # --- Духовые и смычковые (6)
    ("WND", "Альт-саксофон YAS-280", "Yamaha", "pcs", 520000, "low", "sax"),
    ("WND", "Блок-флейта YRS-24B", "Yamaha", "pcs", 6500, "medium", None),
    ("WND", "Скрипка Student 4/4 (комплект)", "Hora", "set", 85000, "low", "violin"),
    ("WND", "Смычок для скрипки фибергласс 4/4", "Hora", "pcs", 14000, "low", None),
    ("WND", "Канифоль Goldflex", "Pirastro", "pcs", 4500, "medium", None),
    ("WND", "Трости для саксофона №2.5 (10 шт)", "Vandoren", "pack", 22000, "medium", None),
    # --- Плагины FL Studio (10), виртуальная покупка
    ("PLG", "FL Studio 2025 Producer Edition", "Image-Line", "lic", 75000, "medium", "flstudio"),
    ("PLG", "FL Studio 2025 Signature Bundle", "Image-Line", "lic", 120000, "low", None),
    ("PLG", "FL Studio 2025 All Plugins Edition", "Image-Line", "lic", 230000, "low", None),
    ("PLG", "Плагин Sytrus", "Image-Line", "lic", 38000, "medium", None),
    ("PLG", "Плагин Harmor", "Image-Line", "lic", 50000, "low", None),
    ("PLG", "Плагин Gross Beat", "Image-Line", "lic", 30000, "medium", "plugin"),
    ("PLG", "Синтезатор Serum 2", "Xfer Records", "lic", 95000, "medium", None),
    ("PLG", "Kontakt 8", "Native Instruments", "lic", 190000, "low", None),
    ("PLG", "Ozone 11 Standard", "iZotope", "lic", 110000, "low", None),
    ("PLG", "Эквалайзер Pro-Q 4", "FabFilter", "lic", 85000, "medium", None),
]

SUPPLIERS = [
    # name, contact, phone, email, address, bin, lead_days, rating, categories
    ("ТОО «Октава Дистрибьюшн»", "Сергей Белов", "+7 700 000 10 01", "sales@octava-dist.example", "г. Алматы, ул. Тимирязева, 42", "180140000001", 5, 4.8, ["GTR", "ACC"]),
    ("ТОО «Ямаха Мьюзик Центр»", "Айгерим Касенова", "+7 700 000 10 02", "b2b@ymc.example", "г. Алматы, пр. Достык, 210", "180140000002", 10, 4.6, ["KEY", "GTR", "WND", "HPH"]),
    ("ТОО «Струна-Импорт»", "Павел Орлов", "+7 700 000 10 03", "order@struna.example", "г. Астана, ул. Кенесары, 8", "180140000003", 4, 4.9, ["ACC"]),
    ("ТОО «ДрамЛайн»", "Нурлан Абенов", "+7 700 000 10 04", "info@drumline.example", "г. Алматы, ул. Жандосова, 58", "180140000004", 7, 4.3, ["DRM"]),
    ("ТОО «ПроЗвук Казахстан»", "Виктор Ким", "+7 700 000 10 05", "pro@prozvuk.example", "г. Алматы, ул. Розыбакиева, 247", "180140000005", 8, 4.5, ["PRO", "HPH"]),
    ("ТОО «Студия Саунд Трейд»", "Динара Утеулина", "+7 700 000 10 06", "trade@studiosound.example", "г. Шымкент, пр. Тауке хана, 31", "180140000006", 12, 4.1, ["HPH", "PRO"]),
    ("ТОО «DJ Гир Азия»", "Максат Ермеков", "+7 700 000 10 07", "dj@djgear.example", "г. Алматы, ул. Байзакова, 280", "180140000007", 14, 4.4, ["DJ"]),
    ("ТОО «Кабель Профи»", "Андрей Голубев", "+7 700 000 10 08", "sales@cablepro.example", "г. Караганда, ул. Ерубаева, 15", "180140000008", 3, 4.7, ["ACC", "PRO"]),
    ("ТОО «Цифровые лицензии»", "Жанна Омарова", "+7 700 000 10 09", "keys@digilic.example", "г. Алматы, ул. Сатпаева, 90", "180140000009", 1, 5.0, ["PLG"]),
    ("ТОО «Классика Инструментс»", "Галина Шевченко", "+7 700 000 10 10", "classic@instruments.example", "г. Алматы, ул. Пушкина, 3", "180140000010", 15, 4.2, ["WND", "KEY"]),
    ("ТОО «Гитар Хаус Опт»", "Ерлан Сапаров", "+7 700 000 10 11", "opt@guitarhouse.example", "г. Астана, пр. Мангилик Ел, 55", "180140000011", 9, 4.0, ["GTR", "ACC"]),
    ("ТОО «Сцена Сервис»", "Ринат Хасанов", "+7 700 000 10 12", "scene@sceneservice.example", "г. Алматы, ул. Райымбека, 160", "180140000012", 6, 3.9, ["PRO", "DRM", "DJ"]),
]

# id-суффикс, email, имя, роль, должность, склады
USERS = [
    (1, "manager@emptyshell.test", "Арман Сеитов", "manager", "Директор магазина", ["MAIN", "SHOP", "ONLINE"]),
    (2, "storekeeper1@emptyshell.test", "Данияр Касымов", "storekeeper", "Кладовщик центрального склада", ["MAIN"]),
    (3, "storekeeper2@emptyshell.test", "Мария Ковалёва", "storekeeper", "Кладовщик магазина", ["SHOP"]),
    (4, "storekeeper3@emptyshell.test", "Тимур Ахметов", "storekeeper", "Кладовщик интернет-склада", ["ONLINE", "MAIN"]),
    (5, "buyer@emptyshell.test", "Елена Смирнова", "buyer", "Менеджер по закупкам", ["MAIN", "SHOP", "ONLINE"]),
    (6, "employee1@emptyshell.test", "Алия Жумабекова", "employee", "Продавец-консультант", ["SHOP"]),
    (7, "employee2@emptyshell.test", "Руслан Ибраев", "employee", "Звукорежиссёр студии", ["MAIN"]),
    (8, "employee3@emptyshell.test", "Ольга Ли", "employee", "Гитарный мастер", ["MAIN", "SHOP"]),
    (9, "employee4@emptyshell.test", "Санжар Тулегенов", "employee", "Продавец-консультант", ["SHOP"]),
    (10, "employee5@emptyshell.test", "Карина Абдрахманова", "employee", "Преподаватель музыкальной школы", ["SHOP"]),
    (11, "employee6@emptyshell.test", "Ильяс Мамиров", "employee", "Техник сцены", ["MAIN"]),
    (12, "employee7@emptyshell.test", "Дарья Петренко", "employee", "Контент-менеджер интернет-магазина", ["ONLINE"]),
]


def user_id(n: int) -> str:
    return f"00000000-0000-4000-8000-{n:012d}"
