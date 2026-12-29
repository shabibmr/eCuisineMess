"""Seed and reset the demo data.

Sample records have fixed ids (the same ones database/schema.sql inserts), so reset
also cleans a database that the installer seeded. Reset removes a record only while
it still looks like the sample and nothing of the user's own depends on it.
Organization, users and units are never deleted.
"""

from typing import Any, Dict

from core.database import transaction
from core.security import new_id


def _id(group: int, n: int) -> str:
    return f"a{group}000001-0000-4000-8000-{n:012d}"


def _meal_time_id(cuisine: int, meal: int) -> str:
    return f"a0000001-0000-4000-8000-0000000000{cuisine}{meal}"


CATEGORIES = {n: name for n, name in enumerate(["Main", "Side", "Bread", "Beverage", "Dessert"], 1)}

# Items link to units by name; only the units the sample items need are created.
UOMS = {"Nos": 2, "Plate": 6, "Bowl": 7, "Cup": 8}

ITEMS = {
    1: ("Steamed Idli (3 pcs)", 1, "Plate"),
    2: ("Medu Vada (1 pc)", 2, "Nos"),
    3: ("Coconut Chutney & Sambar", 2, "Bowl"),
    4: ("Filter Coffee / Tea", 4, "Cup"),
    5: ("Hyderabadi Chicken Biryani", 1, "Plate"),
    6: ("Mirchi Ka Salan & Raita", 2, "Bowl"),
    7: ("Gulab Jamun (2 pcs)", 5, "Bowl"),
    8: ("Paneer Butter Masala", 1, "Bowl"),
    9: ("Tandoori Roti (2 pcs)", 3, "Plate"),
    10: ("Jeera Rice & Dal Tadka", 1, "Plate"),
    11: ("Arabic Chicken Mandi Rice", 1, "Plate"),
    12: ("Arabic Garlic Paste (Toum) & Dakkous", 2, "Bowl"),
    13: ("Fattoush Salad", 2, "Bowl"),
    14: ("Grilled Chicken Breast & Herb Veggies", 1, "Plate"),
    15: ("Cream of Mushroom Soup", 2, "Bowl"),
    16: ("Garlic Bread (2 pcs)", 3, "Plate"),
    17: ("Kerala Parotta (2 pcs)", 3, "Plate"),
    18: ("Chicken Pepper Roast", 1, "Plate"),
}

CUISINES = {
    1: ("South Indian", "Traditional South Indian meals, idlis, dosas & rice", [1, 2, 3, 4]),
    2: ("North Indian", "Curries, tandoor breads, dal and aromatic basmati rice", [8, 9, 10]),
    3: ("Arabic", "Authentic Arabic Mandi, grilled meats, toum & fresh salads", [11, 12, 13]),
    4: ("Continental", "Steaks, soups, pasta and grilled vegetable platters", [14, 15, 16]),
    5: ("Kerala Special", "Malabar parottas, coconut curries and seafood dishes", [17, 18]),
}

MEALS = {
    1: ("BREAKFAST", "Breakfast", "07:00:00", "10:00:00"),
    2: ("LUNCH", "Lunch", "12:00:00", "15:00:00"),
    3: ("DINNER", "Dinner", "19:00:00", "22:00:00"),
}

# n: (name, rfid_tag, phone, email, cuisine, status, lapsed)
MEMBERS = {
    1: ("Ravi Kumar", "E280116060000204", "+971-50-1234567", "ravi.k@example.com", 1, "ACTIVE", False),
    2: ("Fatima Al Zarooni", "E280116060000205", "+971-50-2345678", "fatima.z@example.com", 3, "ACTIVE", False),
    3: ("Priya Sharma", "E280116060000206", "+971-50-3456789", "priya.s@example.com", 2, "ACTIVE", False),
    4: ("John Mitchell", "E280116060000207", "+971-50-4567890", "john.m@example.com", 4, "ACTIVE", False),
    5: ("Ananya Nair", "E280116060000208", "+971-50-5678901", "ananya.n@example.com", 5, "ACTIVE", False),
    6: ("Ahmed Hassan (Expired)", "E280116060000209", "+971-50-6789012", "ahmed.h@example.com", 3, "ACTIVE", True),
    7: ("Suresh Menon", "E280116060000210", "+971-50-7890123", "suresh.m@example.com", 1, "ACTIVE", False),
    8: ("Tariq Mansoor (Suspended)", "E280116060000211", "+971-50-8901234", "tariq.m@example.com", 3, "SUSPENDED", False),
    9: ("Pooja Verma", "E280116060000212", "+971-50-9012345", "pooja.v@example.com", 2, "ACTIVE", False),
    10: ("Alexandre Dubois", "E280116060000213", "+971-50-0123456", "alex.d@example.com", 4, "ACTIVE", False),
}

# n: (cuisine, meal_type, notes, items)
MENUS = {
    1: (1, "BREAKFAST", "Morning South Indian breakfast setup", [1, 2, 3, 4]),
    2: (1, "LUNCH", "South Indian Meals with Biryani option", [5, 6, 7]),
    3: (1, "DINNER", "Light dinner", [1, 3, 4]),
    4: (2, "LUNCH", "North Indian combo with Paneer Butter Masala", [8, 9, 10, 7]),
    5: (3, "LUNCH", "Chicken Mandi Platter", [11, 12, 13]),
    6: (4, "LUNCH", "Continental Herb Roast", [14, 15, 16]),
}

# n: (member, cuisine, time, items)
BILLS = {
    1: (1, 1, "08:15:00", [1, 2, 3, 4]),
    2: (3, 2, "08:22:00", [1, 4]),
}


def _insert(cur, sql: str, params: tuple) -> bool:
    """INSERT IGNORE: a record that clashes with an existing one is left alone."""
    return cur.execute(sql, params) == 1


def _one(cur, sql: str, params: tuple) -> Any:
    cur.execute(sql, params)
    row = cur.fetchone()
    return next(iter(row.values())) if row else None


def seed() -> Dict[str, int]:
    added = {k: 0 for k in ("categories", "items", "cuisines", "members", "menus", "bills")}
    with transaction() as cur:
        for n, name in CATEGORIES.items():
            added["categories"] += _insert(
                cur,
                "INSERT IGNORE INTO mess_item_categories (id, category_name, sort_order) VALUES (%s,%s,%s)",
                (_id(1, n), name, n),
            )

        uom_ids = {}
        for name, n in UOMS.items():
            _insert(cur, "INSERT IGNORE INTO mess_uoms (id, uom_name, sort_order) VALUES (%s,%s,%s)", (_id(8, n), name, n))
            uom_ids[name] = _one(
                cur, "SELECT id FROM mess_uoms WHERE uom_name=%s OR id=%s ORDER BY uom_name<>%s LIMIT 1", (name, _id(8, n), name)
            )

        for n, (name, category, uom) in ITEMS.items():
            category_id = _one(cur, "SELECT id FROM mess_item_categories WHERE category_name=%s", (CATEGORIES[category],))
            added["items"] += _insert(
                cur,
                "INSERT IGNORE INTO mess_items (id, item_name, category_id, uom_id) VALUES (%s,%s,%s,%s)",
                (_id(2, n), name, category_id, uom_ids[uom]),
            )

        # Child rows are written only with a newly inserted parent, so a second
        # seed never duplicates them or changes a record the user has edited.
        for n, (name, description, items) in CUISINES.items():
            if not _insert(
                cur,
                "INSERT IGNORE INTO mess_cuisines (id, cuisine_name, description) VALUES (%s,%s,%s)",
                (_id(3, n), name, description),
            ):
                continue
            added["cuisines"] += 1
            for m, (meal_type, label, start, end) in MEALS.items():
                _insert(
                    cur,
                    "INSERT IGNORE INTO mess_meal_times (id, cuisine_id, meal_type, name, start_time, end_time) "
                    "VALUES (%s,%s,%s,%s,%s,%s)",
                    (_meal_time_id(n, m), _id(3, n), meal_type, label, start, end),
                )
            for order, item in enumerate(items, 1):
                _insert(
                    cur,
                    "INSERT IGNORE INTO mess_cuisine_items (id, cuisine_id, item_id, default_qty, sort_order) "
                    "VALUES (%s,%s,%s,1,%s)",
                    (new_id(), _id(3, n), _id(2, item), order),
                )

        # Only the sample cuisines receive sample members, menus and bills.
        own_cuisines = {
            n for n, (name, _, _) in CUISINES.items()
            if _one(cur, "SELECT id FROM mess_cuisines WHERE id=%s AND cuisine_name=%s", (_id(3, n), name))
        }

        for n, (name, rfid, phone, email, cuisine, status, lapsed) in MEMBERS.items():
            if cuisine not in own_cuisines:
                continue
            back = 1 if lapsed else 0
            added["members"] += _insert(
                cur,
                "INSERT IGNORE INTO mess_members (id, name, rfid_tag, phone, email, cuisine_id, validity_start, "
                "validity_end, status) VALUES (%s,%s,%s,%s,%s,%s, "
                "MAKEDATE(YEAR(CURDATE())-%s, 1), MAKEDATE(YEAR(CURDATE())-%s+1, 1) - INTERVAL 1 DAY, %s)",
                (_id(4, n), name, rfid, phone, email, _id(3, cuisine), back, back, status),
            )

        for n, (cuisine, meal_type, notes, items) in MENUS.items():
            if cuisine not in own_cuisines or not _insert(
                cur,
                "INSERT IGNORE INTO mess_daily_menus (id, menu_date, cuisine_id, meal_type, notes) "
                "VALUES (%s,CURDATE(),%s,%s,%s)",
                (_id(5, n), _id(3, cuisine), meal_type, notes),
            ):
                continue
            added["menus"] += 1
            for item in items:
                _insert(
                    cur,
                    "INSERT IGNORE INTO mess_daily_menu_items (id, menu_id, item_id, quantity) VALUES (%s,%s,%s,1)",
                    (new_id(), _id(5, n), _id(2, item)),
                )

        for n, (member, cuisine, time, items) in BILLS.items():
            if not _one(cur, "SELECT id FROM mess_members WHERE id=%s AND name=%s", (_id(4, member), MEMBERS[member][0])):
                continue
            if not _insert(
                cur,
                "INSERT IGNORE INTO mess_bills (id, bill_number, token_number, bill_date, bill_time, member_id, "
                "cuisine_id, meal_type) VALUES (%s, CONCAT('B-', DATE_FORMAT(CURDATE(), '%%Y%%m%%d'), %s), %s, "
                "CURDATE(), %s, %s, %s, 'BREAKFAST')",
                (_id(6, n), f"-{n:04d}", f"B-{n:04d}", time, _id(4, member), _id(3, cuisine)),
            ):
                continue
            added["bills"] += 1
            for item in items:
                _insert(
                    cur,
                    "INSERT IGNORE INTO mess_bill_items (id, bill_id, item_id, item_name) VALUES (%s,%s,%s,%s)",
                    (new_id(), _id(6, n), _id(2, item), ITEMS[item][0]),
                )
    return added


def reset() -> Dict[str, Dict[str, int]]:
    """Delete sample records, children first. Returns removed and kept counts."""
    removed = {k: 0 for k in ("bills", "members", "menus", "cuisines", "items", "categories")}
    kept = dict(removed)

    def drop(cur, label: str, table: str, row_id: str, sql: str, params: tuple) -> None:
        if cur.execute(sql, params):
            removed[label] += 1
        elif _one(cur, f"SELECT id FROM {table} WHERE id=%s", (row_id,)):
            kept[label] += 1

    with transaction() as cur:
        for n, (member, _, _, _) in BILLS.items():
            drop(cur, "bills", "mess_bills", _id(6, n),
                 "DELETE FROM mess_bills WHERE id=%s AND member_id=%s", (_id(6, n), _id(4, member)))

        for n, (name, rfid, *_) in MEMBERS.items():
            drop(cur, "members", "mess_members", _id(4, n),
                 "DELETE FROM mess_members WHERE id=%s AND name=%s AND rfid_tag=%s "
                 "AND NOT EXISTS (SELECT 1 FROM mess_bills b WHERE b.member_id=mess_members.id)",
                 (_id(4, n), name, rfid))

        for n, (_, _, notes, items) in MENUS.items():
            menu_id = _id(5, n)
            # A menu whose notes or lock the user changed is theirs now; leave it whole.
            if _one(cur, "SELECT id FROM mess_daily_menus WHERE id=%s AND notes=%s AND is_locked=0", (menu_id, notes)):
                for item in items:
                    cur.execute(
                        "DELETE FROM mess_daily_menu_items WHERE menu_id=%s AND item_id=%s AND quantity=1",
                        (menu_id, _id(2, item)),
                    )
            drop(cur, "menus", "mess_daily_menus", menu_id,
                 "DELETE FROM mess_daily_menus WHERE id=%s AND notes=%s AND is_locked=0 "
                 "AND NOT EXISTS (SELECT 1 FROM mess_daily_menu_items i WHERE i.menu_id=mess_daily_menus.id)",
                 (menu_id, notes))

        for n, (name, description, items) in CUISINES.items():
            cuisine_id = _id(3, n)
            own_items = [_id(2, item) for item in items]
            own_times = " OR ".join(["(t.meal_type=%s AND t.name=%s AND t.start_time=%s AND t.end_time=%s)"] * len(MEALS))
            # Deleting a cuisine cascades, so anything added to it keeps it.
            drop(cur, "cuisines", "mess_cuisines", cuisine_id,
                 "DELETE FROM mess_cuisines WHERE id=%s AND cuisine_name=%s AND description=%s "
                 "AND NOT EXISTS (SELECT 1 FROM mess_members m WHERE m.cuisine_id=mess_cuisines.id) "
                 "AND NOT EXISTS (SELECT 1 FROM mess_bills b WHERE b.cuisine_id=mess_cuisines.id) "
                 "AND NOT EXISTS (SELECT 1 FROM mess_daily_menus d WHERE d.cuisine_id=mess_cuisines.id) "
                 "AND NOT EXISTS (SELECT 1 FROM mess_cuisine_items ci WHERE ci.cuisine_id=mess_cuisines.id "
                 f"AND (ci.item_id NOT IN ({','.join(['%s'] * len(own_items))}) OR ci.default_qty<>1)) "
                 "AND NOT EXISTS (SELECT 1 FROM mess_meal_times t WHERE t.cuisine_id=mess_cuisines.id "
                 f"AND NOT ({own_times}))",
                 (cuisine_id, name, description, *own_items, *[v for meal in MEALS.values() for v in meal]))

        for n, (name, _, _) in ITEMS.items():
            drop(cur, "items", "mess_items", _id(2, n),
                 "DELETE FROM mess_items WHERE id=%s AND item_name=%s "
                 "AND NOT EXISTS (SELECT 1 FROM mess_cuisine_items c WHERE c.item_id=mess_items.id) "
                 "AND NOT EXISTS (SELECT 1 FROM mess_daily_menu_items d WHERE d.item_id=mess_items.id) "
                 "AND NOT EXISTS (SELECT 1 FROM mess_bill_items b WHERE b.item_id=mess_items.id)",
                 (_id(2, n), name))

        for n, name in CATEGORIES.items():
            drop(cur, "categories", "mess_item_categories", _id(1, n),
                 "DELETE FROM mess_item_categories WHERE id=%s AND category_name=%s "
                 "AND NOT EXISTS (SELECT 1 FROM mess_items i WHERE i.category_id=mess_item_categories.id)",
                 (_id(1, n), name))
    return {"removed": removed, "kept": kept}
