"""Seed the subscription plans and optionally backfill initial payments.

    cd MI_server
    python -m scripts.seed_plans
    python -m scripts.seed_plans --backfill-payments
"""
import argparse
import asyncio

from app.db import close_db, ensure_indexes, get_db
from app.serializers import now

# Pricing and limits are intentionally kept here for easy adjustment.
BASIC_PRICE_MONTHLY = 30.0
STANDARD_PRICE_MONTHLY = 60.0
PREMIUM_PRICE_MONTHLY = 120.0

PLANS = (
    {
        "_id": "basic",
        "name": "Basic",
        "price_monthly": BASIC_PRICE_MONTHLY,
        "currency": "TND",
        "max_eleveurs": 15,
        "max_cows": 100,
        "active": True,
    },
    {
        "_id": "standard",
        "name": "Standard",
        "price_monthly": STANDARD_PRICE_MONTHLY,
        "currency": "TND",
        "max_eleveurs": 50,
        "max_cows": 200,
        "active": True,
    },
    {
        "_id": "premium",
        "name": "Premium",
        "price_monthly": PREMIUM_PRICE_MONTHLY,
        "currency": "TND",
        "max_eleveurs": 100,
        "max_cows": 500,
        "active": True,
    },
)


async def main(backfill_payments: bool = False) -> None:
    db = get_db()
    await ensure_indexes()
    created_at = now()
    for plan in PLANS:
        await db.plans.update_one(
            {"_id": plan["_id"]},
            {"$set": {key: value for key, value in plan.items() if key != "_id"},
             "$setOnInsert": {"created_at": created_at}},
            upsert=True,
        )

    result = await db.admins.update_many(
        {"$or": [{"plan_code": {"$exists": False}}, {"plan_code": None}]},
        [{"$set": {
            "plan_code": "basic",
            "subscription_started_at": {
                "$ifNull": ["$accepted_at", {"$ifNull": ["$created_at", created_at]}]
            },
        }}],
    )
    print(f"Plans upserted; assigned basic to {result.modified_count} admin(s).")

    if backfill_payments:
        superadmin = await db.superadmin.find_one({}, {"_id": 1})
        pipeline = [
            {"$match": {
                "status": "active",
                "subscription_started_at": {"$type": "date"},
            }},
            {"$lookup": {
                "from": "subscription_payments",
                "let": {"admin_id": "$_id"},
                "pipeline": [
                    {"$match": {"$expr": {"$eq": ["$admin_id", "$$admin_id"]}}},
                    {"$limit": 1},
                ],
                "as": "_existing_payments",
            }},
            {"$match": {"_existing_payments": {"$size": 0}}},
            {"$project": {
                "_id": 0,
                "admin_id": "$_id",
                "plan_code": {"$literal": "basic"},
                "months": {"$literal": 1},
                "amount": {"$literal": BASIC_PRICE_MONTHLY},
                "currency": {"$literal": "TND"},
                "paid_at": "$subscription_started_at",
                "method": {"$literal": "cash"},
                "recorded_by": {"$literal": superadmin["_id"] if superadmin else None},
                "request_id": {"$literal": None},
            }},
        ]
        missing_payments = await (await db.admins.aggregate(pipeline)).to_list()
        if missing_payments:
            await db.subscription_payments.insert_many(missing_payments)
        print(f"Backfilled {len(missing_payments)} initial payment(s).")
    await close_db()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--backfill-payments", action="store_true")
    args = parser.parse_args()
    asyncio.run(main(args.backfill_payments))
