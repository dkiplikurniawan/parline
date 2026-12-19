"""Static reference data for the fictional chain: branches, SKUs and the business calendar.

Everything here is invented for a simulated demo. Branch names, products and prices do not
describe any real business. Holiday dates follow an approximate Indonesian-style public
calendar. Dates that depend on lunar observation are labelled "(approx.)".

Fields marked *simulator-only* drive the demand simulation and are never written to the
database, so the forecasting code cannot read them.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, timedelta

CURRENCY = "IDR"
TIMEZONE = "Asia/Jakarta"
AREA_CODE = "AREA-1"

CATEGORIES = (
    "bakery",
    "ready_meals",
    "chilled_dairy",
    "beverages",
    "snacks",
    "pantry",
    "household",
)


@dataclass(frozen=True)
class Branch:
    branch_id: str
    name: str
    store_format: str
    city_label: str
    opened_on: date
    demo_username: str
    traffic_scale: float  # simulator-only
    annual_growth: float  # simulator-only
    review_weekday: int  # simulator-only: ISO weekday of the weekly non-perishable order


BRANCHES: tuple[Branch, ...] = (
    Branch(
        "BR01",
        "Central Plaza",
        "office",
        "Fictional City · Central District",
        date(2021, 3, 15),
        "staff.central",
        1.25,
        0.03,
        1,
    ),
    Branch(
        "BR02",
        "Campus Corner",
        "campus",
        "Fictional City · University Quarter",
        date(2022, 1, 10),
        "staff.campus",
        1.00,
        0.00,
        2,
    ),
    Branch(
        "BR03",
        "Station Hub",
        "transit",
        "Fictional City · North Station",
        date(2020, 9, 1),
        "staff.station",
        1.35,
        0.03,
        3,
    ),
    Branch(
        "BR04",
        "Riverside Mall",
        "mall",
        "Fictional City · Riverside",
        date(2022, 6, 20),
        "staff.riverside",
        1.15,
        0.04,
        4,
    ),
    Branch(
        "BR05",
        "Hillside Residence",
        "residential",
        "Fictional City · Hillside",
        date(2024, 5, 2),
        "staff.hillside",
        0.80,
        0.12,
        5,
    ),
)

MANAGER_USERNAME = "manager.area1"


@dataclass(frozen=True)
class Sku:
    sku_id: str
    name: str
    category: str
    is_perishable: bool
    shelf_life_days: int
    unit: str
    unit_cost: int  # IDR
    selling_price: int  # IDR
    min_order_qty: int
    lead_time_days: int
    base_daily_demand: float  # simulator-only: units per branch-day before multipliers
    dispersion: float  # simulator-only: negative-binomial size parameter (lower = noisier)

    @property
    def barcode(self) -> str:
        """EAN-13 in the GS1 restricted-circulation range (prefix 20), so it is never real."""
        body = f"200000{int(self.sku_id[3:]):06d}"
        return body + ean13_check_digit(body)


def ean13_check_digit(body12: str) -> str:
    """Return the EAN-13 check digit for a 12-digit body."""
    if len(body12) != 12 or not body12.isdigit():
        raise ValueError(f"EAN-13 body must be 12 digits, got {body12!r}")
    total = sum(int(digit) * (3 if index % 2 else 1) for index, digit in enumerate(body12))
    return str((10 - total % 10) % 10)


# (name, category, perishable, shelf_life_days, unit, unit_cost, selling_price,
#  min_order_qty, lead_time_days, base_daily_demand, dispersion)
_SKU_ROWS: tuple[tuple, ...] = (
    # Perishables: delivered daily from a central kitchen or dairy, 2-5 day shelf life.
    ("Butter Croissant", "bakery", True, 2, "pcs", 9000, 18000, 6, 1, 18.0, 8.0),
    ("Chocolate Croissant", "bakery", True, 2, "pcs", 10000, 20000, 6, 1, 12.0, 8.0),
    ("Banana Bread Slice", "bakery", True, 4, "pcs", 7000, 15000, 5, 1, 9.0, 7.0),
    ("Cheese Danish", "bakery", True, 2, "pcs", 9500, 19000, 6, 1, 8.0, 7.0),
    ("Cinnamon Roll", "bakery", True, 2, "pcs", 8500, 17000, 6, 1, 10.0, 7.0),
    ("Garlic Cheese Bread", "bakery", True, 2, "pcs", 7500, 15000, 6, 1, 7.0, 6.0),
    ("Pandan Chiffon Slice", "bakery", True, 3, "pcs", 6500, 14000, 5, 1, 8.0, 7.0),
    ("Sourdough Loaf", "bakery", True, 4, "loaf", 22000, 45000, 2, 1, 3.0, 6.0),
    ("Kaya Butter Bun", "bakery", True, 2, "pcs", 5500, 12000, 6, 1, 11.0, 8.0),
    ("Beef Floss Bun", "bakery", True, 2, "pcs", 6000, 13000, 6, 1, 10.0, 8.0),
    ("Chicken Katsu Sandwich", "ready_meals", True, 2, "pcs", 14000, 32000, 4, 1, 9.0, 6.0),
    ("Tuna Mayo Sandwich", "ready_meals", True, 2, "pcs", 13000, 30000, 4, 1, 7.0, 6.0),
    ("Egg Salad Sandwich", "ready_meals", True, 2, "pcs", 11000, 26000, 4, 1, 6.0, 6.0),
    ("Chicken Rice Bowl", "ready_meals", True, 2, "box", 18000, 38000, 4, 1, 8.0, 6.0),
    ("Beef Rendang Rice Box", "ready_meals", True, 2, "box", 22000, 45000, 4, 1, 6.0, 6.0),
    ("Fresh Fruit Cup", "ready_meals", True, 3, "cup", 9000, 20000, 4, 1, 7.0, 6.0),
    ("Garden Salad Bowl", "ready_meals", True, 2, "bowl", 15000, 33000, 3, 1, 4.0, 5.0),
    ("Fresh Milk 1L", "chilled_dairy", True, 5, "bottle", 18000, 27000, 6, 1, 6.0, 7.0),
    ("Greek Yogurt Cup", "chilled_dairy", True, 5, "cup", 9000, 17000, 6, 1, 7.0, 7.0),
    ("Cold Brew Bottle 250ml", "chilled_dairy", True, 5, "bottle", 12000, 28000, 6, 1, 10.0, 7.0),
    (
        "Iced Palm Sugar Coffee 250ml",
        "chilled_dairy",
        True,
        4,
        "bottle",
        10000,
        24000,
        6,
        1,
        14.0,
        7.0,
    ),
    ("Fresh Orange Juice 300ml", "chilled_dairy", True, 4, "bottle", 11000, 25000, 6, 1, 6.0, 6.0),
    ("Soy Milk 250ml", "chilled_dairy", True, 5, "bottle", 5000, 11000, 6, 1, 7.0, 7.0),
    ("Chocolate Milk 250ml", "chilled_dairy", True, 5, "bottle", 6000, 13000, 6, 1, 6.0, 7.0),
    ("Chia Pudding Cup", "chilled_dairy", True, 4, "cup", 8000, 19000, 4, 1, 4.0, 5.0),
    # Non-perishables: weekly distributor orders, 30+ day shelf life.
    ("Mineral Water 600ml", "beverages", False, 365, "bottle", 2500, 5000, 24, 3, 20.0, 6.0),
    ("Sparkling Water 330ml", "beverages", False, 365, "can", 5000, 10000, 12, 3, 5.0, 5.0),
    ("Jasmine Green Tea 500ml", "beverages", False, 270, "bottle", 4000, 8000, 12, 3, 10.0, 6.0),
    ("Isotonic Drink 500ml", "beverages", False, 365, "bottle", 5000, 9000, 12, 3, 8.0, 5.0),
    ("Canned Latte 240ml", "beverages", False, 270, "can", 6000, 12000, 12, 4, 7.0, 5.0),
    ("UHT Oat Milk 1L", "beverages", False, 240, "carton", 28000, 42000, 6, 5, 3.0, 4.0),
    ("UHT Chocolate Milk 200ml", "beverages", False, 240, "carton", 3500, 7000, 24, 3, 9.0, 5.0),
    ("Potato Chips 68g", "snacks", False, 180, "pack", 7000, 13000, 12, 4, 6.0, 4.0),
    ("Cassava Chips 60g", "snacks", False, 120, "pack", 5000, 10000, 12, 4, 5.0, 4.0),
    ("Dark Chocolate Bar 50g", "snacks", False, 270, "bar", 9000, 17000, 12, 5, 4.0, 4.0),
    ("Granola Bar", "snacks", False, 180, "bar", 6000, 12000, 12, 4, 5.0, 4.0),
    ("Roasted Mixed Nuts 40g", "snacks", False, 180, "pack", 8000, 15000, 12, 5, 3.0, 3.0),
    ("Butter Cookies 100g", "snacks", False, 240, "pack", 10000, 19000, 12, 5, 3.0, 3.0),
    ("Rice Crackers 80g", "snacks", False, 180, "pack", 5500, 11000, 12, 4, 4.0, 4.0),
    ("Arabica Coffee Beans 250g", "pantry", False, 180, "bag", 55000, 95000, 4, 5, 1.2, 3.0),
    ("Robusta Coffee Beans 250g", "pantry", False, 180, "bag", 38000, 65000, 4, 5, 0.9, 3.0),
    ("Drip Bag Coffee 10s", "pantry", False, 270, "box", 35000, 60000, 6, 5, 1.0, 3.0),
    ("Palm Sugar Syrup 750ml", "pantry", False, 365, "bottle", 45000, 75000, 2, 5, 0.5, 3.0),
    ("Instant Noodle Cup", "pantry", False, 240, "cup", 4500, 9000, 24, 3, 8.0, 4.0),
    ("Jasmine Tea Bags 25s", "pantry", False, 540, "box", 12000, 22000, 6, 5, 1.0, 3.0),
    ("Sugar Sticks 50s", "pantry", False, 730, "pack", 12000, 20000, 6, 5, 0.6, 3.0),
    ("Paper Cups 12oz 50s", "household", False, 730, "pack", 35000, 55000, 4, 5, 0.4, 3.0),
    ("Pocket Tissue 10s", "household", False, 730, "pack", 8000, 15000, 12, 4, 2.0, 3.0),
    ("Wet Wipes 20s", "household", False, 730, "pack", 9000, 16000, 12, 4, 1.5, 3.0),
    ("Hand Sanitizer 60ml", "household", False, 730, "bottle", 12000, 22000, 12, 5, 1.0, 3.0),
)

SKUS: tuple[Sku, ...] = tuple(
    Sku(f"SKU{index:03d}", *row) for index, row in enumerate(_SKU_ROWS, start=1)
)

# ---------------------------------------------------------------------------
# Business calendar (approximate, Indonesian-style)
# ---------------------------------------------------------------------------
PUBLIC_HOLIDAYS: dict[date, str] = {
    date(2024, 12, 25): "Christmas Day",
    date(2025, 1, 1): "New Year's Day",
    date(2025, 1, 29): "Chinese New Year (approx.)",
    date(2025, 3, 29): "Day of Silence (approx.)",
    date(2025, 3, 31): "Eid al-Fitr (approx.)",
    date(2025, 4, 1): "Eid al-Fitr, day 2 (approx.)",
    date(2025, 4, 18): "Good Friday",
    date(2025, 5, 1): "Labour Day",
    date(2025, 5, 12): "Vesak (approx.)",
    date(2025, 5, 29): "Ascension Day",
    date(2025, 6, 1): "Pancasila Day",
    date(2025, 6, 6): "Eid al-Adha (approx.)",
    date(2025, 6, 27): "Islamic New Year (approx.)",
    date(2025, 8, 17): "Independence Day",
    date(2025, 9, 5): "Prophet's Birthday (approx.)",
    date(2025, 12, 25): "Christmas Day",
    date(2026, 1, 1): "New Year's Day",
    date(2026, 2, 17): "Chinese New Year (approx.)",
    date(2026, 3, 19): "Day of Silence (approx.)",
    date(2026, 3, 20): "Eid al-Fitr (approx.)",
    date(2026, 3, 21): "Eid al-Fitr, day 2 (approx.)",
    date(2026, 4, 3): "Good Friday",
    date(2026, 5, 1): "Labour Day",
    date(2026, 5, 14): "Ascension Day",
    date(2026, 5, 27): "Eid al-Adha (approx.)",
    date(2026, 5, 31): "Vesak (approx.)",
    date(2026, 6, 1): "Pancasila Day",
    date(2026, 6, 16): "Islamic New Year (approx.)",
    date(2026, 8, 17): "Independence Day",
    date(2026, 8, 25): "Prophet's Birthday (approx.)",
    date(2026, 12, 25): "Christmas Day",
    date(2027, 1, 1): "New Year's Day",
}

# First day of Eid al-Fitr (approx.) per year; drives the Ramadan / Lebaran seasons.
EID_AL_FITR: tuple[date, ...] = (date(2025, 3, 31), date(2026, 3, 20))
RAMADAN_DAYS = 30
PRE_LEBARAN_DAYS = 7
LEBARAN_WEEK_DAYS = 7


def _in_range(day: date, start: date, length: int) -> bool:
    return start <= day < start + timedelta(days=length)


def season_label(day: date) -> str | None:
    """Public season label for ``day``. Precedence: lebaran_week > pre_lebaran > ramadan >
    year_end > school_break."""
    for eid in EID_AL_FITR:
        if _in_range(day, eid, LEBARAN_WEEK_DAYS):
            return "lebaran_week"
        if _in_range(day, eid - timedelta(days=PRE_LEBARAN_DAYS), PRE_LEBARAN_DAYS):
            return "pre_lebaran"
        if _in_range(day, eid - timedelta(days=RAMADAN_DAYS), RAMADAN_DAYS):
            return "ramadan"
    if day.month == 12 and day.day >= 15:
        return "year_end"
    if is_school_break(day):
        return "school_break"
    return None


def is_school_break(day: date) -> bool:
    """Approximate academic breaks: July-August and 20 December - 15 January."""
    return (
        day.month in (7, 8)
        or (day.month == 12 and day.day >= 20)
        or (day.month == 1 and day.day <= 15)
    )


def is_payday_window(day: date) -> bool:
    """Payday window: the 25th of a month through the 2nd of the next."""
    return day.day >= 25 or day.day <= 2


@dataclass(frozen=True)
class CalendarDay:
    cal_date: date
    day_of_week: int
    is_weekend: bool
    is_payday: bool
    is_holiday: bool
    holiday_name: str | None
    season_label: str | None


def build_calendar(start: date, end: date) -> list[CalendarDay]:
    """Calendar rows for every date in ``[start, end]``."""
    if end < start:
        raise ValueError("calendar end must not be before start")
    days = []
    current = start
    while current <= end:
        holiday = PUBLIC_HOLIDAYS.get(current)
        days.append(
            CalendarDay(
                cal_date=current,
                day_of_week=current.isoweekday(),
                is_weekend=current.isoweekday() >= 6,
                is_payday=is_payday_window(current),
                is_holiday=holiday is not None,
                holiday_name=holiday,
                season_label=season_label(current),
            )
        )
        current += timedelta(days=1)
    return days
