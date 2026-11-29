"""Monthly subscription. The admin asks for a renewal; the superadmin approves it."""
from typing import Literal

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field

from ..db import get_db
from ..deps import Principal, auth, subscription_active
from ..errors import bad_request, not_found
from ..plan_utils import add_months, require_plan, renewal_start
from ..serializers import iso, now, to_oid

router = APIRouter(prefix="/subscription", tags=["subscription"])


def _days_left(expires) -> int:
    if expires is None:
        return 0
    if expires.tzinfo is None:
        from datetime import timezone

        expires = expires.replace(tzinfo=timezone.utc)
    return max((expires - now()).days + (1 if (expires - now()).seconds else 0), 0)


@router.get("/me")
async def my_subscription(p: Principal = Depends(auth("admin"))):
    db = get_db()
    expires = p.doc.get("subscription_expires_at")
    pending = await db.subscription_requests.find_one(
        {"admin_id": p.doc["_id"], "status": "pending"}
    )
    plan = await db.plans.find_one({"_id": p.doc.get("plan_code") or "basic"})
    if plan is None:
        plan = {"_id": "basic", "name": "Basic", "max_eleveurs": 15, "max_cows": 100}
    eleveurs_count = await db.eleveurs.count_documents({"admin_id": p.doc["_id"]})
    cows_count = await db.cow_profiles.count_documents({"admin_id": p.doc["_id"]})
    return {
        "active": subscription_active(p.doc),
        "expires_at": iso(expires),
        "days_left": _days_left(expires),
        "pending_request": pending is not None,
        "plan": {
            "code": plan["_id"],
            "name": plan.get("name", "Basic"),
            "max_eleveurs": plan.get("max_eleveurs", 15),
            "max_cows": plan.get("max_cows", 100),
        },
        "usage": {"eleveurs": eleveurs_count, "cows": cows_count},
    }


class RequestIn(BaseModel):
    note: str | None = Field(default=None, max_length=300)


class ApprovalIn(BaseModel):
    months: int = Field(default=1, ge=1, le=24)
    plan_code: str | None = Field(default=None, min_length=1, max_length=32)
    method: Literal["cash", "transfer", "other"] = "cash"


@router.post("/requests", status_code=201)
async def request_renewal(body: RequestIn | None = None, p: Principal = Depends(auth("admin"))):
    db = get_db()
    if await db.subscription_requests.find_one({"admin_id": p.doc["_id"], "status": "pending"}):
        raise bad_request("request_pending", "Une demande est déjà en cours")
    doc = {
        "admin_id": p.doc["_id"],
        "admin_name": p.doc.get("name"),
        "admin_email": p.doc.get("email"),
        "note": body.note if body else None,
        "status": "pending",
        "created_at": now(),
        "resolved_at": None,
    }
    res = await db.subscription_requests.insert_one(doc)
    return {"id": str(res.inserted_id), "status": "pending", "created_at": iso(doc["created_at"])}


@router.get("/requests")
async def list_requests(status: str | None = None, _: Principal = Depends(auth("superadmin"))):
    query = {"status": status} if status in ("pending", "approved", "rejected") else {}
    cursor = get_db().subscription_requests.find(query).sort("created_at", -1).limit(200)
    return [
        {
            "id": str(r["_id"]),
            "admin_id": str(r["admin_id"]),
            "admin_name": r.get("admin_name"),
            "admin_email": r.get("admin_email"),
            "note": r.get("note"),
            "status": r.get("status"),
            "created_at": iso(r.get("created_at")),
            "resolved_at": iso(r.get("resolved_at")),
        }
        for r in await cursor.to_list()
    ]


async def _resolve_rejection(request_id: str) -> dict:
    db = get_db()
    t = now()
    req = await db.subscription_requests.find_one_and_update(
        {"_id": to_oid(request_id), "status": "pending"},
        {"$set": {"status": "rejected", "resolved_at": t}},
    )
    if req is None:
        raise not_found("not_found", "Demande introuvable ou déjà traitée")
    return {"ok": True}


@router.post("/requests/{request_id}/approve")
async def approve(
    request_id: str,
    body: ApprovalIn | None = None,
    p: Principal = Depends(auth("superadmin")),
):
    db = get_db()
    request_oid = to_oid(request_id)
    req = await db.subscription_requests.find_one({"_id": request_oid, "status": "pending"})
    if req is None:
        raise not_found("not_found", "Demande introuvable ou déjà traitée")
    admin = await db.admins.find_one({"_id": req["admin_id"]})
    if admin is None:
        raise not_found("not_found", "Administrateur introuvable")
    approval = body or ApprovalIn()
    plan_code = approval.plan_code or admin.get("plan_code") or "basic"
    plan = await require_plan(db, plan_code)
    claimed = await db.subscription_requests.find_one_and_update(
        {"_id": request_oid, "status": "pending"},
        {"$set": {"status": "processing"}},
    )
    if claimed is None:
        raise not_found("not_found", "Demande introuvable ou déjà traitée")

    paid_at = now()
    expires_at = add_months(renewal_start(admin.get("subscription_expires_at")), approval.months)
    await db.admins.update_one(
        {"_id": admin["_id"]},
        {"$set": {
            "plan_code": plan_code,
            "subscription_started_at": admin.get("subscription_started_at") or paid_at,
            "subscription_expires_at": expires_at,
        }},
    )
    await db.subscription_payments.insert_one({
        "admin_id": admin["_id"],
        "plan_code": plan_code,
        "months": approval.months,
        "amount": float(plan["price_monthly"]) * approval.months,
        "currency": plan.get("currency", "TND"),
        "paid_at": paid_at,
        "method": approval.method,
        "recorded_by": to_oid(p.id),
        "request_id": request_oid,
    })
    await db.subscription_requests.update_one(
        {"_id": request_oid, "status": "processing"},
        {"$set": {"status": "approved", "resolved_at": now()}},
    )
    return {"ok": True}


@router.post("/requests/{request_id}/reject")
async def reject(request_id: str, _: Principal = Depends(auth("superadmin"))):
    return await _resolve_rejection(request_id)
