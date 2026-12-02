#!/usr/bin/env python3
"""Генератор воспроизводимого seed.sql для EmptyShellMusic StockControl.

Запуск:  python tools/generate_seed.py  →  supabase/seed/02_seed.sql

Данные строятся моделированием 60 дней работы склада в хронологическом порядке,
поэтому «начальные остатки + движения = текущие остатки» выполняется по построению,
а отрицательных остатков не бывает. Дата отсчёта — момент выполнения seed в БД
(функция _seed_ts), поэтому история всегда «свежая».
"""
from __future__ import annotations

import heapq
import math
import random
import uuid
from collections import defaultdict
from pathlib import Path

from seed_catalog import CATEGORIES, PRODUCTS, SUPPLIERS, UNITS, USERS, WAREHOUSES, WH, user_id

RNG = random.Random(20261202)
NS = uuid.UUID("7c3aed00-6366-4f10-9e00-000000000000")
DAYS = 60
OUT = Path(__file__).resolve().parent.parent / "supabase" / "seed" / "02_seed.sql"


def uid(*parts) -> str:
    return str(uuid.uuid5(NS, ":".join(map(str, parts))))


def q(v) -> str:
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return fmt(v)
    return "'" + str(v).replace("'", "''") + "'"


def fmt(x) -> str:
    if isinstance(x, int):
        return str(x)
    s = f"{x:.3f}".rstrip("0").rstrip(".")
    return s if s not in ("", "-0") else "0"


def ts(day_ago: int, minute: int) -> str:
    return f"public._seed_ts({day_ago},{minute})"


def ean13(body12: str) -> str:
    s = sum(int(d) * (3 if i % 2 else 1) for i, d in enumerate(body12))
    return body12 + str((10 - s % 10) % 10)


# --------------------------------------------------------------------- каталог
cat_ids = {c[0]: uid("cat", c[0]) for c in CATEGORIES}
discrete = {u[0]: u[2] for u in UNITS}
products = []
counters = defaultdict(int)
for i, (cat, name, brand, unit, cost, cons, img) in enumerate(PRODUCTS):
    counters[cat] += 1
    sku = f"ESM-{cat}-{counters[cat]:03d}"
    is_digital = cat == "PLG"
    if cons == "high":
        mn, safety = RNG.choice([15, 20, 25, 30]), RNG.choice([10, 12, 15, 20])
    elif cons == "medium":
        mn, safety = RNG.choice([3, 4, 5, 6]), RNG.choice([2, 3, 4])
    else:
        mn, safety = RNG.choice([1, 2]), 1
    if unit == "m":
        mn, safety = mn * 10, safety * 10
    markup = 1.45 if cost < 20000 else 1.3
    sale = int(math.ceil(cost * markup / 100.0) * 100) if unit != "m" else round(cost * 1.6)
    products.append(dict(
        id=uid("product", sku), sku=sku, barcode=ean13(f"20{i + 1:04d}{(i * 7919) % 1000000:06d}"),
        name=name, brand=brand, cat=cat, unit=unit, cost=cost, sale=sale, cons=cons, min=mn,
        safety=safety, digital=is_digital, img=img, image_path=f"products/{sku}.png" if img else None,
    ))
P = {p["id"]: p for p in products}

# --------------------------------------------------------------------- остатки
balances = {}  # (pid, wh) -> dict
non_digital = [p for p in products if not p["digital"]]
digital = [p for p in products if p["digital"]]
shop_pick = sorted(non_digital, key=lambda p: ({"high": 0, "medium": 1, "low": 2}[p["cons"]], RNG.random()))
shop_set = {p["id"] for p in shop_pick[:50]}
online_set = {p["id"] for p in RNG.sample([p for p in non_digital if p["cat"] in ("ACC", "HPH", "PRO", "KEY", "DJ", "GTR")], 23)}


def initial_qty(p, wh):
    c, u = p["cons"], p["unit"]
    if p["digital"]:
        return RNG.randint(12, 40) if c == "medium" else RNG.randint(4, 12)
    rng = {"high": {"MAIN": (35, 90), "SHOP": (12, 30), "ONLINE": (8, 20)},
           "medium": {"MAIN": (10, 25), "SHOP": (4, 10), "ONLINE": (3, 8)},
           "low": {"MAIN": (3, 8), "SHOP": (1, 3), "ONLINE": (1, 3)}}[c][wh]
    v = RNG.randint(*rng)
    return v * 5 if u == "m" else v


def location(p, wh):
    if p["digital"]:
        return "Цифровые ключи"
    if wh == "MAIN":
        return f"{p['cat'][0]}-{RNG.randint(1, 6):02d}-{RNG.randint(1, 5):02d}"
    if wh == "SHOP":
        return RNG.choice(["Зал, витрина", "Зал, стена", "Касса", "Подсобка"]) + f" {RNG.randint(1, 9)}"
    return f"O-{RNG.randint(1, 4):02d}-{RNG.randint(1, 9):02d}"


for p in products:
    whs = (["ONLINE"] if p["digital"] else ["MAIN"]) + (["SHOP"] if p["id"] in shop_set else []) + \
          (["ONLINE"] if p["id"] in online_set else [])
    for wh in whs:
        k = 1.0 if wh in ("MAIN",) or p["digital"] else (0.5 if wh == "SHOP" else 0.3)
        mq = max(1, math.ceil(p["min"] * k)) if p["unit"] != "m" else round(p["min"] * k, 1)
        balances[(p["id"], wh)] = dict(qty=0, min=mq, loc=location(p, wh), ver=0, init=initial_qty(p, wh))
assert len(balances) >= 180, len(balances)

# --------------------------------------------------------------------- пользователи
U = {u[0]: dict(id=user_id(u[0]), email=u[1], name=u[2], role=u[3], pos=u[4], whs=u[5]) for u in USERS}
storekeepers = {wh: [u for u in U.values() if u["role"] == "storekeeper" and wh in u["whs"]] for wh in WH}
employees = [u for u in U.values() if u["role"] == "employee"]
manager = U[1]
buyer = U[5]


def sk(wh):
    return RNG.choice(storekeepers[wh])["id"]


# --------------------------------------------------------------------- события
events = []  # heap of (t, seq, kind, data)
seq = 0


def push(day_ago, minute, kind, data):
    global seq
    seq += 1
    t = (DAYS - day_ago) * 1440 + minute
    heapq.heappush(events, (t, seq, kind, dict(data, day=day_ago, minute=minute)))


def work_minute():
    return RNG.randint(9 * 60, 19 * 60)


# 1) начальные остатки
for (pid, wh), b in balances.items():
    push(DAYS, 8 * 60 + RNG.randint(0, 120), "receipt_init", dict(pid=pid, wh=wh, qty=b["init"]))

# 2) закупки
suppliers = [dict(id=uid("supplier", s[0]), name=s[0], lead=s[6], cats=s[8]) for s in SUPPLIERS]
orders, order_items = [], []
po_plan = ["received"] * 11 + ["partial"] * 4 + ["ordered"] * 5 + ["draft"] * 3 + ["cancelled"] * 2
RNG.shuffle(po_plan)
po_no = 1000
for status in po_plan:
    po_no += 1
    sup = RNG.choice(suppliers)
    wh = "SHOP" if RNG.random() < 0.2 and status != "ordered" else ("ONLINE" if "PLG" in sup["cats"] else "MAIN")
    cands = [p for p in products if p["cat"] in sup["cats"] and (p["id"], wh) in balances]
    if len(cands) < 3:
        wh = "ONLINE" if "PLG" in sup["cats"] else "MAIN"
        cands = [p for p in products if p["cat"] in sup["cats"] and (p["id"], wh) in balances]
    weights = [{"high": 6, "medium": 3, "low": 1}[p["cons"]] for p in cands]
    picked = []
    while len(picked) < min(len(cands), RNG.choice([3, 3, 4, 4])):
        p = RNG.choices(cands, weights)[0]
        if p not in picked:
            picked.append(p)
    lead = max(1, sup["lead"] + RNG.randint(-1, 2))
    created = {"received": RNG.randint(lead + 1, 55), "partial": RNG.randint(lead + 1, 22),
               "ordered": RNG.randint(1, 7), "draft": RNG.randint(0, 3), "cancelled": RNG.randint(20, 45)}[status]
    oid = uid("po", po_no)
    o = dict(id=oid, number=f"PO-{po_no}", sup=sup["id"], wh=wh, status=status, created=created,
             expected=(created - lead), lead=lead, cmin=work_minute())
    orders.append(o)
    for p in picked:
        c = p["cons"]
        qty = {"high": RNG.randint(30, 80), "medium": RNG.randint(5, 15), "low": RNG.randint(2, 4)}[c]
        if p["unit"] == "m":
            qty *= 5
        price = round(p["cost"] * RNG.uniform(0.95, 1.05), -1 if p["cost"] < 10000 else -2) if p["unit"] != "m" else p["cost"]
        it = dict(id=uid("pi", oid, p["id"]), order=oid, pid=p["id"], qty=qty, price=price, received=0)
        order_items.append(it)
    if status in ("received", "partial"):
        push(created - lead, work_minute(), "po_receipt", dict(order=o))

# 3) заявки сотрудников
req_plan = ["issued"] * 12 + ["approved"] * 6 + ["rejected"] * 5 + ["new"] * 7
RNG.shuffle(req_plan)
requests, request_items = [], []
rq_no = 1000
REQ_COMMENTS = ["Для демо-стенда в зале", "Замена на стенде после покупателей", "Для записи в студии",
                "На концерт в субботу", "Для урока в музыкальной школе", "Ремонт гитары клиента",
                "Для фотосъёмки каталога", "Расходники для мастерской", None, None]
REJECT_REASONS = ["Нет бюджета в этом месяце", "Используйте позиции с демо-стенда", "Дублирует заявку коллеги",
                  "Товар зарезервирован под заказ клиента", "Недостаточно обоснования"]
for status in req_plan:
    rq_no += 1
    emp = RNG.choice(employees)
    wh = RNG.choice(emp["whs"])
    cands = [p for p in products if (p["id"], wh) in balances and (p["cons"] != "low") and
             (p["cat"] in ("ACC", "DRM", "HPH", "PLG", "WND", "PRO"))]
    k = RNG.choice([2, 2, 2, 3])
    picked = RNG.sample(cands, k)
    created = {"issued": RNG.randint(4, 55), "approved": RNG.randint(1, 6),
               "rejected": RNG.randint(3, 40), "new": RNG.randint(0, 3)}[status]
    rid = uid("rq", rq_no)
    r = dict(id=rid, number=f"RQ-{rq_no}", emp=emp, wh=wh, status=status, created=created, cmin=work_minute(),
             comment=RNG.choice(REQ_COMMENTS), reason=RNG.choice(REJECT_REASONS) if status == "rejected" else None)
    requests.append(r)
    for p in picked:
        qty = RNG.randint(1, 3) if p["unit"] != "m" else RNG.choice([5, 10, 15])
        request_items.append(dict(id=uid("ri", rid, p["id"]), req=rid, pid=p["id"], qty=qty))
    if status == "issued":
        di = created - RNG.randint(0, 2)
        mi = work_minute() if di < created else min(r["cmin"] + RNG.randint(30, 120), 20 * 60)
        push(di, mi, "request_issue", dict(req=r))

# 4) случайные выдачи / списания / перемещения
WEIGHT = {"high": 12, "medium": 3, "low": 1}
bkeys = list(balances.keys())
bweights = [WEIGHT[P[k[0]]["cons"]] * (1.3 if k[1] == "MAIN" else 1.0) for k in bkeys]
RETAIL = ["Розничная продажа, чек №{}", "Розничная продажа, чек №{}", "Интернет-заказ №{}", "Прокат: школа «Ритм», дог. {}"]
for _ in range(215):
    pid, wh = RNG.choices(bkeys, bweights)[0]
    push(RNG.randint(0, DAYS - 1), work_minute(), "issue", dict(pid=pid, wh=wh))
WRITEOFF_REASONS = ["Брак при приёмке", "Повреждение при транспортировке", "Использовано на демо-стенде",
                    "Износ демонстрационного образца", "Заводской брак, возврат невозможен", "Повреждена упаковка, не подлежит продаже"]
for _ in range(26):
    pid, wh = RNG.choices(bkeys, bweights)[0]
    push(RNG.randint(0, DAYS - 1), work_minute(), "writeoff", dict(pid=pid, wh=wh))
pairs = [(pid, a, b) for (pid, a) in balances for b in WH if b != a and (pid, b) in balances]
for _ in range(32):
    pid, a, b = RNG.choice(pairs)
    if RNG.random() < 0.7 and (pid, "MAIN") in balances and (pid, "SHOP") in balances:
        a, b = "MAIN", "SHOP"
    push(RNG.randint(0, DAYS - 2), work_minute(), "transfer", dict(pid=pid, wh=a, to=b))

# 5) инвентаризации (подтверждённые — в истории)
inventories, inventory_items = [], []
inv_no = 100
for day, wh in [(46, "MAIN"), (31, "SHOP"), (17, "MAIN"), (6, "ONLINE")]:
    inv_no += 1
    push(day, 18 * 60 + 30, "inventory_confirm", dict(number=f"INV-{inv_no}", wh=wh))

# --------------------------------------------------------------------- моделирование
movements = []
mv_no = 0
issues_log = []  # для возвратов
retail_no = 4500


def apply(pid, wh, delta):
    b = balances[(pid, wh)]
    nq = round(b["qty"] + delta, 3)
    assert nq >= -1e-9, (P[pid]["name"], wh, b["qty"], delta)
    b["qty"] = nq
    b["ver"] += 1
    return nq


def add_mv(ev, typ, pid, wh, qty, by, **kw):
    global mv_no
    mv_no += 1
    m = dict(id=mv_no, op=uid("op", mv_no), type=typ, pid=pid, wh=wh, qty=qty, by=by,
             day=ev["day"], minute=ev["minute"], direction=kw.pop("direction", 1), **kw)
    movements.append(m)
    return m


def clamp_qty(p, want, avail):
    q_ = min(want, avail)
    if discrete[p["unit"]]:
        q_ = math.floor(q_)
    else:
        q_ = math.floor(q_ * 2) / 2
    return q_


while events:
    t, _, kind, ev = heapq.heappop(events)
    if kind == "receipt_init":
        nq = apply(ev["pid"], ev["wh"], ev["qty"])
        add_mv(ev, "receipt", ev["pid"], ev["wh"], ev["qty"], sk(ev["wh"]), after=nq,
               reason="Ввод начальных остатков", comment="Начальные остатки при запуске системы")

    elif kind == "po_receipt":
        o = ev["order"]
        items = [i for i in order_items if i["order"] == o["id"]]
        for n, it in enumerate(items):
            if o["status"] == "partial":
                if n == 0:
                    rq = it["qty"]
                elif n == 1:
                    rq = math.floor(it["qty"] * RNG.uniform(0.3, 0.7))
                else:
                    rq = 0
            else:
                rq = it["qty"]
            if rq <= 0:
                continue
            it["received"] = rq
            nq = apply(it["pid"], o["wh"], rq)
            add_mv(ev, "receipt", it["pid"], o["wh"], rq, sk(o["wh"]), after=nq, pi=it["id"],
                   reason=o["number"], comment=f"Приёмка по заказу {o['number']}",
                   attachment=f"invoices/{o['number']}.pdf" if n == 0 else None)
        o["received_day"] = ev["day"]
        o["received_minute"] = ev["minute"]

    elif kind == "request_issue":
        r = ev["req"]
        items = [i for i in request_items if i["req"] == r["id"]]
        if any(balances[(i["pid"], r["wh"])]["qty"] < i["qty"] for i in items):
            r["status"] = "approved"  # не хватило — остаётся одобренной
            r["created"] = max(r["created"], 0)
            continue
        r["issued_day"], r["issued_minute"] = ev["day"], ev["minute"]
        r["issued_by"] = sk(r["wh"])
        for i in items:
            nq = apply(i["pid"], r["wh"], -i["qty"])
            m = add_mv(ev, "issue", i["pid"], r["wh"], i["qty"], r["issued_by"], after=nq,
                       rid=r["emp"]["id"], rname=r["emp"]["name"], req=r["id"],
                       comment=f"Выдача по заявке {r['number']}")
            issues_log.append(m)

    elif kind == "issue":
        p = P[ev["pid"]]
        b = balances[(ev["pid"], ev["wh"])]
        want = {"high": RNG.randint(4, 14), "medium": RNG.randint(1, 3), "low": 1}[p["cons"]]
        if p["unit"] == "m":
            want = RNG.choice([10, 15, 20, 25, 30, 50])
        qty = clamp_qty(p, want, b["qty"])
        if qty <= 0:
            continue
        nq = apply(ev["pid"], ev["wh"], -qty)
        if RNG.random() < 0.45 and any(ev["wh"] in e["whs"] for e in employees):
            emp = RNG.choice([e for e in employees if ev["wh"] in e["whs"]])
            rid, rname, comment = emp["id"], emp["name"], RNG.choice(
                ["Для демо-стенда", "Для студии", "На мероприятие", "Для мастерской", None])
        else:
            retail_no += RNG.randint(1, 7)
            tpl = "Интернет-заказ №{}" if ev["wh"] == "ONLINE" else RNG.choice(RETAIL)
            rid, rname, comment = None, tpl.format(retail_no), None
        m = add_mv(ev, "issue", ev["pid"], ev["wh"], qty, sk(ev["wh"]), after=nq, rid=rid, rname=rname, comment=comment)
        issues_log.append(m)
        if RNG.random() < 0.09 and ev["day"] >= 2:
            push(ev["day"] - RNG.randint(1, min(5, ev["day"])), work_minute(), "return", dict(issue=m))

    elif kind == "return":
        m = ev["issue"]
        p = P[m["pid"]]
        qty = m["qty"] if RNG.random() < 0.5 or m["qty"] <= 1 else clamp_qty(p, m["qty"] / 2, m["qty"])
        if qty <= 0:
            continue
        nq = apply(m["pid"], m["wh"], qty)
        add_mv(ev, "return", m["pid"], m["wh"], qty, sk(m["wh"]), after=nq, ret=m["id"], rid=m.get("rid"),
               rname=m.get("rname"), comment=RNG.choice(["Возврат неиспользованного", "Покупатель вернул товар (14 дней)",
                                                         "Не подошёл по параметрам", "Возврат после мероприятия"]))

    elif kind == "writeoff":
        p = P[ev["pid"]]
        b = balances[(ev["pid"], ev["wh"])]
        want = RNG.randint(1, 2) if p["unit"] != "m" else RNG.choice([1.5, 3, 4.5])
        qty = clamp_qty(p, want, b["qty"])
        if qty <= 0 or p["digital"]:
            continue
        nq = apply(ev["pid"], ev["wh"], -qty)
        add_mv(ev, "writeoff", ev["pid"], ev["wh"], qty, sk(ev["wh"]), after=nq, reason=RNG.choice(WRITEOFF_REASONS))

    elif kind == "transfer":
        p = P[ev["pid"]]
        b = balances[(ev["pid"], ev["wh"])]
        want = {"high": RNG.randint(5, 15), "medium": RNG.randint(1, 4), "low": 1}[p["cons"]]
        if p["unit"] == "m":
            want = RNG.choice([20, 30, 50])
        qty = clamp_qty(p, want, b["qty"] - (b["min"] if ev["wh"] == "MAIN" else 0))
        if qty <= 0:
            continue
        nq = apply(ev["pid"], ev["wh"], -qty)
        apply(ev["pid"], ev["to"], qty)
        by = next((s["id"] for s in storekeepers[ev["wh"]] if ev["to"] in s["whs"]), sk(ev["wh"]))
        add_mv(ev, "transfer", ev["pid"], ev["wh"], qty, by, after=nq, to=ev["to"],
               comment=RNG.choice(["Пополнение витрины", "Пополнение интернет-склада", "Перераспределение остатков", None]))

    elif kind == "inventory_confirm":
        wh = ev["wh"]
        keys = [k for k in balances if k[1] == wh]
        chosen = RNG.sample(keys, 12)
        sid = uid("inv", ev["number"])
        inv = dict(id=sid, number=ev["number"], wh=wh, status="confirmed", created=ev["day"] + 1,
                   by=sk(wh), day=ev["day"], minute=ev["minute"])
        inventories.append(inv)
        for (pid, _) in sorted(chosen):
            b = balances[(pid, wh)]
            p = P[pid]
            delta = RNG.choice([0, 0, 0, 0, -1, -1, -2, 1, 2]) if not p["digital"] else 0
            if p["unit"] == "m":
                delta *= 1.5
            actual = max(0, b["qty"] + delta)
            item = dict(id=uid("ii", sid, pid), sid=sid, pid=pid, expected=b["qty"], actual=actual, ver=b["ver"])
            inventory_items.append(item)
            d = round(actual - b["qty"], 3)
            if d != 0:
                nq = apply(pid, wh, d)
                add_mv(ev, "adjustment", pid, wh, abs(d), manager["id"], after=nq, direction=1 if d > 0 else -1,
                       inv=sid, op_override=str(uuid.UUID(hex=__import__("hashlib").md5(f"{sid}:{item['id']}".encode()).hexdigest())),
                       reason=f"Инвентаризация {ev['number']}: {'излишек' if d > 0 else 'недостача'}")

# --------------------------------------------------------------------- финальная «форма» данных
# Нулевые остатки (≥5) и дефицит (≥10): последние продажи за 1–3 дня до сегодня
zero_target = [k for k in balances if P[k[0]]["cons"] in ("medium", "low") and not P[k[0]]["digital"]
               and balances[k]["qty"] > 0]
RNG.shuffle(zero_target)
for k in zero_target[:7]:
    b = balances[k]
    ev = dict(day=RNG.randint(1, 3), minute=work_minute())
    qty = b["qty"]
    nq = apply(k[0], k[1], -qty)
    retail_no += 3
    add_mv(ev, "issue", k[0], k[1], qty, sk(k[1]), after=nq, rid=None, rname=f"Розничная продажа, чек №{retail_no}")

deficit_now = [k for k, b in balances.items() if 0 < b["qty"] < b["min"]]
cands = [k for k, b in balances.items() if b["qty"] >= b["min"] and b["min"] >= 2 and k not in zero_target[:7]]
RNG.shuffle(cands)
need = max(0, 14 - len(deficit_now))
for k in cands[:need]:
    b = balances[k]
    p = P[k[0]]
    target = max(1, math.floor(b["min"] * 0.5)) if p["unit"] != "m" else round(b["min"] * 0.4, 1)
    qty = round(b["qty"] - target, 3)
    if qty <= 0:
        continue
    ev = dict(day=RNG.randint(0, 2), minute=work_minute())
    nq = apply(k[0], k[1], -qty)
    retail_no += 2
    add_mv(ev, "issue", k[0], k[1], qty, sk(k[1]), after=nq, rid=None,
           rname=(f"Интернет-заказ №{retail_no}" if k[1] == "ONLINE" else f"Оптовая продажа, счёт №{retail_no}"))

# Сегодняшние операции для дашборда (не позже текущего времени — см. _seed_ts)
for _ in range(6):
    k = RNG.choices(bkeys, bweights)[0]
    p, b = P[k[0]], balances[k]
    qty = clamp_qty(p, 1 if p["unit"] != "m" else 2.5, b["qty"])
    if qty <= 0 or b["qty"] - qty < b["min"] * 0.3:
        continue
    ev = dict(day=0, minute=RNG.randint(1, 9 * 60))
    nq = apply(k[0], k[1], -qty)
    retail_no += 1
    add_mv(ev, "issue", k[0], k[1], qty, sk(k[1]), after=nq, rid=None, rname=f"Розничная продажа, чек №{retail_no}")

# Незавершённые инвентаризации (после всех движений → версии совпадают)
for status, wh in [("submitted", "SHOP"), ("draft", "MAIN")]:
    inv_no += 1
    sid = uid("inv", inv_no)
    inv = dict(id=sid, number=f"INV-{inv_no}", wh=wh, status=status, created=0, by=sk(wh), day=0, minute=None)
    inventories.append(inv)
    keys = sorted(RNG.sample([k for k in balances if k[1] == wh], 12))
    for n, (pid, _) in enumerate(keys):
        b = balances[(pid, wh)]
        delta = RNG.choice([0, 0, 0, -1, 1, -2]) if P[pid]["unit"] != "m" else RNG.choice([0, -1.5])
        actual = max(0, b["qty"] + delta) if (status == "submitted" or n < 7) else None
        inventory_items.append(dict(id=uid("ii", sid, pid), sid=sid, pid=pid, expected=b["qty"], actual=actual, ver=b["ver"]))

# --------------------------------------------------------------------- проверки генератора
zeros = sum(1 for b in balances.values() if b["qty"] == 0)
deficit = sum(1 for b in balances.values() if 0 < b["qty"] < b["min"])
types = defaultdict(int)
for m in movements:
    types[m["type"]] += 1
stats = dict(products=len(products), balances=len(balances), movements=len(movements), zeros=zeros,
             deficit=deficit, orders=len(orders), order_items=len(order_items), requests=len(requests),
             request_items=len(request_items), inventories=len(inventories), inventory_items=len(inventory_items),
             images=sum(1 for p in products if p["img"]), types=dict(types),
             req_status={s: sum(1 for r in requests if r["status"] == s) for s in ("new", "approved", "rejected", "issued")},
             po_status={s: sum(1 for o in orders if o["status"] == s) for s in ("draft", "ordered", "partial", "received", "cancelled")})
assert len(products) >= 100 and len(balances) >= 180 and len(movements) >= 500, stats
assert zeros >= 5 and deficit >= 10, stats
assert len(order_items) >= 75 and len(request_items) >= 60 and len(inventory_items) >= 60, stats
assert all(t in types for t in ("receipt", "issue", "writeoff", "return", "transfer", "adjustment")), stats
assert stats["images"] >= 30
last_cost = {p["id"]: p["cost"] for p in products}
for it in order_items:
    if it["received"] > 0:
        last_cost[it["pid"]] = it["price"]

# --------------------------------------------------------------------- SQL
L = []
w = L.append
w("-- =====================================================================")
w("-- EmptyShellMusic — seed-данные (сгенерировано tools/generate_seed.py, не редактировать вручную)")
w(f"-- Товаров: {stats['products']}, остатков: {stats['balances']}, движений: {stats['movements']},")
w(f"-- заказов: {stats['orders']} ({stats['order_items']} поз.), заявок: {stats['requests']} ({stats['request_items']} поз.),")
w(f"-- инвентаризаций: {stats['inventories']} ({stats['inventory_items']} поз.), нулевых: {zeros}, дефицитных: {deficit}")
w("-- Требует: миграции 0001–0004 и тестовые аккаунты (01_auth_users.sql).")
w("-- =====================================================================")
w("begin;")
w("""do $$ begin
  if (select count(*) from auth.users where id in (%s)) < 12 then
    raise exception 'Сначала выполните supabase/seed/01_auth_users.sql (нужны 12 тестовых аккаунтов)';
  end if;
end $$;""" % ", ".join(q(u["id"]) for u in U.values()))
w("""create or replace function public._seed_ts(p_day_ago int, p_minute int) returns timestamptz
language sql stable as $$
  select least(((date_trunc('day', now() at time zone 'Asia/Almaty') - make_interval(days => p_day_ago)
                 + make_interval(mins => p_minute)) at time zone 'Asia/Almaty'),
               now() - make_interval(mins => 1))
$$;""")
w("truncate public.stock_movements, public.inventory_items, public.inventory_sessions, public.request_items,"
  " public.requests, public.purchase_items, public.purchase_orders, public.stock_balances, public.product_costs,"
  " public.products, public.suppliers, public.categories, public.warehouse_access, public.warehouses, public.units,"
  " public.audit_log restart identity cascade;")

w("\n-- Единицы измерения")
w("insert into public.units(code, name, is_discrete) values " +
  ", ".join(f"({q(c)}, {q(n)}, {q(d)})" for c, n, d in UNITS) + ";")

w("\n-- Склады")
w("insert into public.warehouses(id, code, name, address, description) values\n" + ",\n".join(
    f"  ({q(i)}, {q(c)}, {q(n)}, {q(a)}, {q(d)})" for i, c, n, a, d in WAREHOUSES) + ";")

w("\n-- Профили тестовых пользователей (роли назначает seed, а не регистрация)")
for u in U.values():
    w(f"update public.profiles set full_name = {q(u['name'])}, role = {q(u['role'])}, position = {q(u['pos'])},"
      f" phone = {q('+7 700 000 20 %02d' % int(u['id'][-2:]))}, is_active = true where id = {q(u['id'])};")
w("insert into public.warehouse_access(user_id, warehouse_id) values\n" + ",\n".join(
    f"  ({q(u['id'])}, {q(WH[wh])})" for u in U.values() if u["role"] in ("storekeeper", "employee") for wh in u["whs"]) + ";")

w("\n-- Категории")
w("insert into public.categories(id, name, icon, color, sort_order) values\n" + ",\n".join(
    f"  ({q(cat_ids[c])}, {q(n)}, {q(ic)}, {q(col)}, {i})" for i, (c, n, ic, col) in enumerate(CATEGORIES)) + ";")

w("\n-- Товары")
DESCR = {"GTR": "Гитара для обучения, сцены и студии.", "KEY": "Клавишный инструмент с полноразмерными клавишами.",
         "DRM": "Ударные и перкуссия для репетиций и концертов.", "PRO": "Профессиональное звуковое оборудование.",
         "HPH": "Для студийной записи, сведения и мониторинга.", "ACC": "Расходные материалы и аксессуары.",
         "DJ": "Оборудование для диджеинга.", "WND": "Духовые и смычковые инструменты и аксессуары.",
         "PLG": "Электронная лицензия (виртуальная покупка): ключ активации отправляется покупателю по e-mail."}
w("insert into public.products(id, sku, barcode, name, brand, description, category_id, unit, sale_price, min_stock,"
  " safety_stock, consumption, is_digital, image_path) values\n" + ",\n".join(
    f"  ({q(p['id'])}, {q(p['sku'])}, {q(p['barcode'])}, {q(p['name'])}, {q(p['brand'])}, {q(DESCR[p['cat']])},"
    f" {q(cat_ids[p['cat']])}, {q(p['unit'])}, {fmt(p['sale'])}, {fmt(p['min'])}, {fmt(p['safety'])}, {q(p['cons'])},"
    f" {q(p['digital'])}, {q(p['image_path'])})" for p in products) + ";")
w("insert into public.product_costs(product_id, purchase_price, updated_by) values\n" + ",\n".join(
    f"  ({q(p['id'])}, {fmt(last_cost[p['id']])}, {q(buyer['id'])})" for p in products) + ";")

w("\n-- Поставщики")
w("insert into public.suppliers(id, name, contact_person, phone, email, address, bin, lead_time_days, rating, notes) values\n" + ",\n".join(
    f"  ({q(uid('supplier', s[0]))}, {q(s[0])}, {q(s[1])}, {q(s[2])}, {q(s[3])}, {q(s[4])}, {q(s[5])}, {s[6]}, {s[7]},"
    f" {q('Категории: ' + ', '.join(next(c[1] for c in CATEGORIES if c[0] == x) for x in s[8]))})" for s in SUPPLIERS) + ";")

w("\n-- Заказы поставщикам")
rows = []
for o in orders:
    ordered = None if o["status"] == "draft" else ts(o["created"], o["cmin"] + 30)
    if o["status"] == "received":
        closed = ts(o["received_day"], o["received_minute"])
    elif o["status"] == "cancelled":
        closed = ts(o["created"] - 3, 11 * 60)
    else:
        closed = "null"
    exp = o["expected"] if o["status"] != "ordered" else -RNG.randint(2, 10)
    exp_sql = f"(public._seed_ts({exp},0))::date" if exp >= 0 else f"(public._seed_ts(0,0) + interval '{-exp} days')::date"
    comment = {"cancelled": "Поставщик не подтвердил наличие", "draft": "Черновик: согласовать цены"}.get(o["status"])
    rows.append(f"  ({q(o['id'])}, {q(o['number'])}, {q(o['sup'])}, {q(WH[o['wh']])}, {q(o['status'])}, {exp_sql},"
                f" {q(comment)}, {q(buyer['id'])}, {ts(o['created'], o['cmin'])}, {ordered or 'null'}, {closed})")
w("insert into public.purchase_orders(id, number, supplier_id, warehouse_id, status, expected_date, comment, created_by,"
  " created_at, ordered_at, closed_at) values\n" + ",\n".join(rows) + ";")
w("insert into public.purchase_items(id, order_id, product_id, quantity, price, received_quantity) values\n" + ",\n".join(
    f"  ({q(i['id'])}, {q(i['order'])}, {q(i['pid'])}, {fmt(i['qty'])}, {fmt(i['price'])}, {fmt(i['received'])})"
    for i in order_items) + ";")

w("\n-- Заявки сотрудников")
rows = []
for r in requests:
    st = r["status"]
    decided = st in ("approved", "rejected", "issued")
    dec_by = q(RNG.choice([manager["id"], sk(r["wh"])])) if decided else "null"
    dec_at = ts(r.get("issued_day", r["created"]), (r.get("issued_minute") or r["cmin"]) - 20) if decided else "null"
    if decided and st != "issued":
        dec_at = ts(max(r["created"] - (1 if r["created"] > 0 else 0), 0), min(r["cmin"] + 90, 20 * 60))
    rows.append(f"  ({q(r['id'])}, {q(r['number'])}, {q(r['emp']['id'])}, {q(WH[r['wh']])}, {q(st)}, {q(r['comment'])},"
                f" {q(r['reason'])}, {dec_by}, {dec_at}, {q(r.get('issued_by'))},"
                f" {ts(r['issued_day'], r['issued_minute']) if st == 'issued' else 'null'}, {ts(r['created'], r['cmin'] - 60)})")
w("insert into public.requests(id, number, employee_id, warehouse_id, status, comment, reject_reason, decided_by, decided_at,"
  " issued_by, issued_at, created_at) values\n" + ",\n".join(rows) + ";")
w("insert into public.request_items(id, request_id, product_id, quantity) values\n" + ",\n".join(
    f"  ({q(i['id'])}, {q(i['req'])}, {q(i['pid'])}, {fmt(i['qty'])})" for i in request_items) + ";")

w("\n-- Инвентаризации")
rows = []
for s in inventories:
    if s["status"] == "confirmed":
        created, sub, conf, cby = ts(s["day"] + 1, 10 * 60), ts(s["day"], 17 * 60), ts(s["day"], s["minute"]), q(manager["id"])
    elif s["status"] == "submitted":
        created, sub, conf, cby = "now() - interval '5 hours'", "now() - interval '2 hours'", "null", "null"
    else:
        created, sub, conf, cby = "now() - interval '90 minutes'", "null", "null", "null"
    rows.append(f"  ({q(s['id'])}, {q(s['number'])}, {q(WH[s['wh']])}, {q(s['status'])}, {q('Плановая инвентаризация')},"
                f" {q(s['by'])}, {created}, {sub}, {cby}, {conf})")
w("insert into public.inventory_sessions(id, number, warehouse_id, status, comment, created_by, created_at, submitted_at,"
  " confirmed_by, confirmed_at) values\n" + ",\n".join(rows) + ";")
inv_by = {s["id"]: s for s in inventories}
w("insert into public.inventory_items(id, session_id, product_id, expected_qty, actual_qty, balance_version, counted_by, counted_at) values\n" + ",\n".join(
    f"  ({q(i['id'])}, {q(i['sid'])}, {q(i['pid'])}, {fmt(i['expected'])}, {q(i['actual'])}, {i['ver']},"
    f" {q(inv_by[i['sid']]['by']) if i['actual'] is not None else 'null'},"
    f" {('now() - interval ' + q('3 hours')) if i['actual'] is not None else 'null'})" for i in inventory_items) + ";")

w("\n-- Движения товаров (хронологически)")
movements.sort(key=lambda m: ((DAYS - m["day"]) * 1440 + m["minute"], m["id"]))
for chunk in range(0, len(movements), 100):
    part = movements[chunk:chunk + 100]
    w("insert into public.stock_movements(id, operation_id, type, product_id, warehouse_id, to_warehouse_id, quantity, direction,"
      " balance_after, recipient_id, recipient_name, reason, return_of, request_id, purchase_item_id, inventory_session_id,"
      " attachment_path, comment, created_by, created_at) overriding system value values\n" + ",\n".join(
        f"  ({m['id']}, {q(m.get('op_override') or m['op'])}, {q(m['type'])}, {q(m['pid'])}, {q(WH[m['wh']])},"
        f" {q(WH[m['to']]) if m.get('to') else 'null'}, {fmt(m['qty'])}, {m['direction']}, {fmt(m['after'])},"
        f" {q(m.get('rid'))}, {q(m.get('rname'))}, {q(m.get('reason'))}, {q(m.get('ret'))}, {q(m.get('req'))},"
        f" {q(m.get('pi'))}, {q(m.get('inv'))}, {q(m.get('attachment'))}, {q(m.get('comment'))}, {q(m['by'])},"
        f" {ts(m['day'], m['minute'])})" for m in part) + ";")
w("select setval(pg_get_serial_sequence('public.stock_movements', 'id'), (select max(id) from public.stock_movements));")

w("\n-- Текущие остатки (= начальные остатки + все движения)")
w("insert into public.stock_balances(id, product_id, warehouse_id, quantity, min_quantity, location, version) values\n" + ",\n".join(
    f"  ({q(uid('bal', pid, wh))}, {q(pid)}, {q(WH[wh])}, {fmt(b['qty'])}, {fmt(b['min'])}, {q(b['loc'])}, {b['ver']})"
    for (pid, wh), b in sorted(balances.items())) + ";")

w(f"\nselect setval('public.po_number_seq', {po_no + 1}, false);")
w(f"select setval('public.request_number_seq', {rq_no + 1}, false);")
w(f"select setval('public.inventory_number_seq', {inv_no + 1}, false);")
w("drop function public._seed_ts(int, int);")
w("truncate public.audit_log restart identity;")
w("""
-- Проверка согласованности: начальные остатки + движения = текущие остатки
do $$
declare v_bad int;
begin
  select count(*) into v_bad from public.check_stock_consistency();
  if v_bad > 0 then raise exception 'Seed несогласован: % расхождений', v_bad; end if;
end $$;
commit;""")
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(L) + "\n", encoding="utf-8")
print(stats)
print(f"→ {OUT} ({OUT.stat().st_size // 1024} КБ)")
