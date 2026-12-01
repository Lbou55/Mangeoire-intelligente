"""Superadmin plan management and dashboard statistics."""
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel, ConfigDict, Field

from ..db import get_db
from ..deps import Principal, auth
from ..errors import bad_request, not_found
from ..plan_utils import add_months
from ..serializers import iso, now, to_oid

router = APIRouter(prefix="/superuser", tags=["superuser"])
public_router = APIRouter(tags=["plans"])

PLAN_FIELDS = {
    "_id": 1,
    "name": 1,
    "price_monthly": 1,
    "currency": 1,
    "max_eleveurs": 1,
    "max_cows": 1,
    "active": 1,
}


def _plan_json(plan: dict) -> dict:
    return {
        "code": plan["_id"],
        "name": plan.get("name"),
        "price_monthly": float(plan.get("price_monthly", 0)),
        "currency": plan.get("currency", "TND"),
        "max_eleveurs": plan.get("max_eleveurs", 0),
        "max_cows": plan.get("max_cows", 0),
        "active": bool(plan.get("active", True)),
    }


@router.get("/plans")
async def superuser_plans(_: Principal = Depends(auth("superadmin"))):
    return [_plan_json(p) for p in await get_db().plans.find({}, PLAN_FIELDS).sort("_id", 1).to_list()]


@public_router.get("/plans")
async def available_plans(_: Principal = Depends(auth("admin"))):
    return [_plan_json(p) for p in await get_db().plans.find({}, PLAN_FIELDS).sort("_id", 1).to_list()]


class PlanUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    price_monthly: float | None = Field(default=None, ge=0)
    max_eleveurs: int | None = Field(default=None, ge=0)
    max_cows: int | None = Field(default=None, ge=0)
    name: str | None = Field(default=None, min_length=1, max_length=80)
    active: bool | None = None


@router.put("/plans/{code}")
async def update_plan(
    code: str, body: PlanUpdate, _: Principal = Depends(auth("superadmin"))
):
    db = get_db()
    changes = body.model_dump(exclude_unset=True, exclude_none=True)
    plan = await db.plans.find_one({"_id": code})
    if plan is None:
        raise not_found()
    if changes:
        await db.plans.update_one({"_id": code}, {"$set": changes})
        plan.update(changes)
    return _plan_json(plan)


@router.get("/stats/revenue")
async def revenue_stats(
    months: int = Query(12, ge=1, le=36),
    _: Principal = Depends(auth("superadmin")),
):
    db = get_db()
    current = now()
    month_start = datetime(current.year, current.month, 1, tzinfo=timezone.utc)
    first_month = add_months(month_start, -(months - 1))
    payment_match = {"paid_at": {"$gte": first_month, "$lt": add_months(month_start, 1)}}
    payments = db.subscription_payments

    revenue_rows = await (await payments.aggregate([
        {"$group": {"_id": None, "total": {"$sum": "$amount"}, "count": {"$sum": 1}}},
    ])).to_list()
    current_rows = await (await payments.aggregate([
        {"$match": {"paid_at": {"$gte": month_start, "$lt": add_months(month_start, 1)}}},
        {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
    ])).to_list()
    monthly_rows = await (await payments.aggregate([
        {"$match": payment_match},
        {"$group": {
            "_id": {"$dateToString": {"format": "%Y-%m", "date": "$paid_at", "timezone": "UTC"}},
            "revenue": {"$sum": "$amount"},
        }},
    ])).to_list()
    monthly = {r["_id"]: float(r["revenue"]) for r in monthly_rows}
    by_month = [
        {"month": add_months(first_month, offset).strftime("%Y-%m"),
         "revenue": monthly.get(add_months(first_month, offset).strftime("%Y-%m"), 0.0)}
        for offset in range(months)
    ]

    plans = await db.plans.find({}).sort("_id", 1).to_list()
    payment_by_plan_rows = await (await payments.aggregate([
        {"$group": {"_id": "$plan_code", "revenue": {"$sum": "$amount"}}},
    ])).to_list()
    admin_by_plan_rows = await (await db.admins.aggregate([
        {"$group": {"_id": {"$ifNull": ["$plan_code", "basic"]}, "admins": {"$sum": 1}}},
    ])).to_list()
    payment_by_plan = {r["_id"]: float(r["revenue"]) for r in payment_by_plan_rows}
    admin_by_plan = {r["_id"]: r["admins"] for r in admin_by_plan_rows}
    plan_revenue_total = sum(payment_by_plan.values())
    admin_total = sum(admin_by_plan.values())
    by_plan = [
        {
            "plan_code": plan["_id"],
            "plan_name": plan.get("name", plan["_id"]),
            "revenue": payment_by_plan.get(plan["_id"], 0.0),
            "revenue_pct": round(payment_by_plan.get(plan["_id"], 0.0) * 100 / plan_revenue_total, 2) if plan_revenue_total else 0.0,
            "admins": admin_by_plan.get(plan["_id"], 0),
            "admins_pct": round(admin_by_plan.get(plan["_id"], 0) * 100 / admin_total, 2) if admin_total else 0.0,
        }
        for plan in plans
    ]

    async def sum_admin_plan_prices(expired: bool) -> float:
        expiry_match = {"$lte": current} if expired else {"$gt": current}
        rows = await (await db.admins.aggregate([
            {"$match": {"status": "active", "subscription_expires_at": expiry_match}},
            {"$addFields": {"resolved_plan_code": {"$ifNull": ["$plan_code", "basic"]}}},
            {"$lookup": {
                "from": "plans",
                "localField": "resolved_plan_code",
                "foreignField": "_id",
                "as": "plan",
            }},
            {"$unwind": {"path": "$plan", "preserveNullAndEmptyArrays": True}},
            {"$group": {
                "_id": None,
                "total": {"$sum": {"$ifNull": ["$plan.price_monthly", 30.0]}},
            }},
        ])).to_list()
        return float(rows[0]["total"]) if rows else 0.0

    return {
        "currency": "TND",
        "total_revenue": float(revenue_rows[0]["total"]) if revenue_rows else 0.0,
        "current_month_revenue": float(current_rows[0]["total"]) if current_rows else 0.0,
        "expected_monthly_revenue": await sum_admin_plan_prices(False),
        "lost_revenue": await sum_admin_plan_prices(True),
        "payments_count": revenue_rows[0]["count"] if revenue_rows else 0,
        "subscriptions_count": revenue_rows[0]["count"] if revenue_rows else 0,
        "by_month": by_month,
        "by_plan": by_plan,
    }


@router.get("/stats/activity")
async def activity_stats(
    days: int = Query(30, ge=1, le=180),
    _: Principal = Depends(auth("superadmin")),
):
    db = get_db()
    end = now()
    start = datetime.combine(end.date(), datetime.min.time(), tzinfo=timezone.utc)
    start -= timedelta(days=days - 1)
    match = {"action": {"$ne": None}, "type": {"$ne": "task_done"}, "created_at": {"$gte": start, "$lt": end}}
    action_sums = {
        action: {"$sum": {"$cond": [{"$eq": ["$action", action]}, 1, 0]}}
        for action in ("sell", "vet", "butcher", "weigh")
    }
    totals_rows = await (await db.alerts.aggregate([
        {"$match": match},
        {"$group": {
            "_id": None,
            **action_sums,
            "total": {"$sum": 1},
            "read": {"$sum": {"$cond": [{"$eq": ["$status", "read"]}, 1, 0]}},
        }},
    ])).to_list()
    day_rows = await (await db.alerts.aggregate([
        {"$match": match},
        {"$group": {
            "_id": {"$dateToString": {"format": "%Y-%m-%d", "date": "$created_at", "timezone": "UTC"}},
            **action_sums,
        }},
    ])).to_list()
    by_date = {row["_id"]: row for row in day_rows}
    by_day = []
    for offset in range(days):
        day = start + timedelta(days=offset)
        row = by_date.get(day.strftime("%Y-%m-%d"), {})
        by_day.append({
            "date": day.strftime("%Y-%m-%d"),
            **{action: row.get(action, 0) for action in ("sell", "vet", "butcher", "weigh")},
        })
    admin_rows = await (await db.alerts.aggregate([
        {"$match": match},
        {"$group": {"_id": "$admin_id", **action_sums}},
        {"$lookup": {
            "from": "admins",
            "localField": "_id",
            "foreignField": "_id",
            "as": "admin",
        }},
        {"$unwind": {"path": "$admin", "preserveNullAndEmptyArrays": True}},
        {"$project": {
            "_id": 0,
            "admin_id": {"$toString": "$_id"},
            "admin_name": {"$ifNull": ["$admin.name", ""]},
            "sell": 1,
            "vet": 1,
            "butcher": 1,
            "weigh": 1,
            "total": {"$add": ["$sell", "$vet", "$butcher", "$weigh"]},
        }},
        {"$sort": {"total": -1, "admin_name": 1}},
    ])).to_list()
    totals = totals_rows[0] if totals_rows else {}
    total = totals.get("total", 0)
    return {
        "days": days,
        "totals": {
            **{action: totals.get(action, 0) for action in ("sell", "vet", "butcher", "weigh")},
            "read_pct": round(totals.get("read", 0) * 100 / total, 2) if total else 0.0,
        },
        "by_day": by_day,
        "by_admin": [
            {key: row[key] for key in ("admin_id", "admin_name", "sell", "vet", "butcher", "weigh")}
            for row in admin_rows
        ],
    }


@router.get("/activity")
async def recent_activity(
    limit: int = Query(30, ge=1, le=100),
    action: str | None = None,
    admin_id: str | None = None,
    _: Principal = Depends(auth("superadmin")),
):
    match: dict = {"action": {"$ne": None}}
    if action and action not in ("sell", "vet", "butcher", "weigh"):
        raise bad_request("invalid_action", "Action must be sell, vet, butcher, or weigh")
    if action:
        match["action"] = action
    if admin_id:
        match["admin_id"] = to_oid(admin_id)
    rows = await (await get_db().alerts.aggregate([
        {"$match": match},
        {"$sort": {"created_at": -1}},
        {"$limit": limit},
        {"$lookup": {
            "from": "admins",
            "localField": "admin_id",
            "foreignField": "_id",
            "as": "admin",
        }},
        {"$unwind": {"path": "$admin", "preserveNullAndEmptyArrays": True}},
        {"$project": {
            "_id": 1,
            "admin_id": 1,
            "admin_name": {"$ifNull": ["$admin.name", ""]},
            "action": 1,
            "cow_id": 1,
            "message": 1,
            "severity": 1,
            "status": 1,
            "created_at": 1,
        }},
    ])).to_list()
    return [
        {
            "id": str(row["_id"]),
            "admin_id": str(row["admin_id"]) if row.get("admin_id") else None,
            "admin_name": row.get("admin_name", ""),
            "action": row.get("action"),
            "cow_id": row.get("cow_id"),
            "message": row.get("message", ""),
            "severity": row.get("severity", "info"),
            "status": row.get("status", "unread"),
            "created_at": iso(row.get("created_at")),
        }
        for row in rows
    ]
