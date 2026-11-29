"""Shared subscription-plan lookups and calendar-month arithmetic."""
import calendar
from datetime import datetime, timezone

from .errors import bad_request, forbidden
from .serializers import now

BASIC_PLAN = {
    "_id": "basic",
    "name": "Basic",
    "price_monthly": 30.0,
    "currency": "TND",
    "max_eleveurs": 15,
    "max_cows": 100,
    "active": True,
}


async def get_plan(db, plan_code: str | None) -> dict | None:
    code = plan_code or "basic"
    plan = await db.plans.find_one({"_id": code})
    return (plan or BASIC_PLAN) if code == "basic" else plan


async def require_plan(db, plan_code: str) -> dict:
    plan = await db.plans.find_one({"_id": plan_code})
    if plan is None:
        raise bad_request("invalid_plan", "Plan does not exist")
    return plan


async def enforce_plan_limit(db, admin: dict, resource: str) -> None:
    plan = await get_plan(db, admin.get("plan_code"))
    if plan is None:
        plan = BASIC_PLAN
    if resource == "cows":
        maximum = plan["max_cows"]
        count = await db.cow_profiles.count_documents({"admin_id": admin["_id"]})
        noun = "cows"
    else:
        maximum = plan["max_eleveurs"]
        count = await db.eleveurs.count_documents({"admin_id": admin["_id"]})
        noun = "farmers"
    if count >= maximum:
        raise forbidden("plan_limit_reached", f"Your plan allows {maximum} {noun}")


async def enforce_invite_limit(db, admin: dict) -> None:
    plan = await get_plan(db, admin.get("plan_code"))
    if plan is None:
        plan = BASIC_PLAN
    maximum = plan["max_eleveurs"]
    t = now()
    farmers = await db.eleveurs.count_documents({"admin_id": admin["_id"]})
    pending_invites = await db.invites.count_documents({
        "admin_id": admin["_id"],
        "used_at": None,
        "expires_at": {"$gt": t},
    })
    if farmers + pending_invites >= maximum:
        raise forbidden("plan_limit_reached", f"Your plan allows {maximum} farmers")


def add_months(value: datetime, months: int) -> datetime:
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    month_index = value.month - 1 + months
    year = value.year + month_index // 12
    month = month_index % 12 + 1
    day = min(value.day, calendar.monthrange(year, month)[1])
    return value.replace(year=year, month=month, day=day)


def renewal_start(expires_at: datetime | None) -> datetime:
    current = now()
    if expires_at is None:
        return current
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    return max(current, expires_at)
