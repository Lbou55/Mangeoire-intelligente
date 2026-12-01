from typing import Literal

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel, Field

from ..db import get_db
from ..deps import Principal, auth
from ..errors import bad_request, not_found
from ..hub import hub
from ..serializers import clean, now, to_oid
from .profiles import farm_cow

router = APIRouter(prefix="/alerts", tags=["alerts"])


def alert_json(a: dict) -> dict:
    out = {
        "id": str(a["_id"]),
        "source": a.get("source"),
        "type": a.get("type"),
        "severity": a.get("severity", "info"),
        "message": a.get("message", ""),
        "cow_id": a.get("cow_id"),
        "admin_id": str(a["admin_id"]) if a.get("admin_id") else None,
        "action": a.get("action"),
        "status": a.get("status", "unread"),
        "created_at": a.get("created_at"),
        "read_at": a.get("read_at"),
        "done": a.get("done", False),
        "done_at": a.get("done_at"),
        "done_by": a.get("done_by"),
        "ref_alert_id": str(a["ref_alert_id"]) if a.get("ref_alert_id") else None,
    }
    if a.get("appetite_class"):
        out["appetite_class"] = a["appetite_class"]
        out["appetite_pct"] = a.get("appetite_pct")
    return clean(out)


class AlertIn(BaseModel):
    message: str = Field(min_length=1, max_length=500)
    severity: Literal["info", "warning", "critical"] = "info"
    cow_id: str | None = Field(default=None, max_length=20)
    action: Literal["sell", "vet", "butcher", "weigh"] | None = None


@router.post("", status_code=201)
async def create_alert(body: AlertIn, p: Principal = Depends(auth("admin", farm=True))):
    cow_id = None
    if body.cow_id:
        cow_id = (await farm_cow(p, body.cow_id))["cow_id"]
    doc = {
        "source": "admin",
        "type": "custom_message",
        "severity": body.severity,
        "message": body.message.strip(),
        "cow_id": cow_id,
        "admin_id": p.doc["_id"],
        "action": body.action,
        "status": "unread",
        "created_at": now(),
        "read_at": None,
    }
    res = await get_db().alerts.insert_one(doc)
    doc["_id"] = res.inserted_id
    out = alert_json(doc)
    await hub.broadcast(str(p.doc["_id"]), {"type": "alert", "alert": out})
    return out


@router.get("")
async def list_alerts(
    status: Literal["read", "unread"] | None = None,
    limit: int = Query(50, ge=1, le=200),
    p: Principal = Depends(auth("admin", "eleveur", farm=True)),
):
    query: dict = {"admin_id": p.farm_admin["_id"]}
    if p.role == "eleveur":
        query["type"] = {"$ne": "task_done"}
    if status:
        query["status"] = status
    cursor = get_db().alerts.find(query).sort("created_at", -1).limit(limit)
    return [alert_json(a) for a in await cursor.to_list()]


@router.post("/{alert_id}/done")
async def mark_done(alert_id: str, p: Principal = Depends(auth("eleveur", farm=True))):
    db = get_db()
    source_id = to_oid(alert_id)
    source = await db.alerts.find_one(
        {"_id": source_id, "admin_id": p.farm_admin["_id"]}
    )
    if source is None:
        raise not_found()
    if not source.get("action"):
        raise bad_request("alert_action_missing", "Cette alerte n'a aucune action")
    if source.get("done"):
        raise bad_request("alert_already_done", "Cette action est déjà terminée")

    eleveur_name = p.doc.get("name", "")
    completed_at = now()
    updated = await db.alerts.update_one(
        {
            "_id": source_id,
            "admin_id": p.farm_admin["_id"],
            "action": {"$ne": None},
            "done": {"$ne": True},
        },
        {"$set": {"done": True, "done_at": completed_at, "done_by": eleveur_name}},
    )
    if updated.matched_count == 0:
        raise bad_request("alert_already_done", "Cette action est déjà terminée")

    admin_id = p.farm_admin["_id"]
    done_alert = {
        "source": "eleveur",
        "type": "task_done",
        "severity": "info",
        "cow_id": source.get("cow_id"),
        "admin_id": admin_id,
        "action": source["action"],
        "status": "unread",
        "created_at": completed_at,
        "done_by": eleveur_name,
        "ref_alert_id": source_id,
        "message": f"{eleveur_name} a terminé : {source['action']} ({source.get('cow_id')})",
    }
    result = await db.alerts.insert_one(done_alert)
    done_alert["_id"] = result.inserted_id
    out = alert_json(done_alert)
    await hub.broadcast(str(admin_id), {"type": "alert", "alert": out})
    return {"ok": True}


@router.get("/unread-count")
async def unread_count(p: Principal = Depends(auth("admin", "eleveur", farm=True))):
    n = await get_db().alerts.count_documents(
        {"admin_id": p.farm_admin["_id"], "status": "unread"}
    )
    return {"count": n}


@router.patch("/{alert_id}/read")
async def mark_read(alert_id: str, p: Principal = Depends(auth("admin", "eleveur", farm=True))):
    res = await get_db().alerts.update_one(
        {"_id": to_oid(alert_id), "admin_id": p.farm_admin["_id"]},
        {"$set": {"status": "read", "read_at": now()}},
    )
    if res.matched_count == 0:
        raise not_found()
    return {"ok": True}


@router.delete("/{alert_id}")
async def delete_alert(alert_id: str, p: Principal = Depends(auth("admin", "eleveur", farm=True))):
    res = await get_db().alerts.delete_one(
        {"_id": to_oid(alert_id), "admin_id": p.farm_admin["_id"]}
    )
    if res.deleted_count == 0:
        raise not_found()
    return {"ok": True}
