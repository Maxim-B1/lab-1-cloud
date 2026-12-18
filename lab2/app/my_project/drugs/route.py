import os, time
from flask import Blueprint, jsonify, request
from .controller import DrugsController

bp = Blueprint("drugs", __name__, url_prefix="/drugs")
ctrl = DrugsController()
CACHE_TTL = int(os.getenv("CACHE_TTL", "45"))
_cache_store, _cache_stats = {}, {"hits": 0, "misses": 0}

def is_cache_enabled():
    return os.getenv("CACHE_ENABLED", "false").lower() == "true"

@bp.get("/cache-stats")
def cache_stats():
    total = _cache_stats["hits"] + _cache_stats["misses"]
    rate = round((_cache_stats["hits"] / total) * 100, 2) if total > 0 else 0.0
    return jsonify({"cache_enabled": is_cache_enabled(), "ttl": CACHE_TTL, "hits": _cache_stats["hits"], "misses": _cache_stats["misses"], "hit_rate_percent": rate})

@bp.get("/")
def get_all():
    if not is_cache_enabled():
        return jsonify(ctrl.get_all())
    now = time.time()
    entry = _cache_store.get("all_drugs")
    if entry and (now - entry["ts"] < CACHE_TTL):
        _cache_stats["hits"] += 1
        return jsonify(entry["data"])
    _cache_stats["misses"] += 1
    data = ctrl.get_all()
    _cache_store["all_drugs"] = {"data": data, "ts": now}
    return jsonify(data)

@bp.get("/<int:drug_id>")
def get_by_id(drug_id):
    res = ctrl.get_by_id(drug_id)
    return jsonify(res) if res else ("Not found", 404)

@bp.post("/")
def create():
    new_id = ctrl.create(request.get_json())
    _cache_store.clear()
    return jsonify({"created_id": new_id}), 201

@bp.put("/<int:drug_id>")
def update(drug_id):
    updated = ctrl.update(drug_id, request.get_json())
    _cache_store.clear()
    return jsonify({"updated_rows": updated})

@bp.delete("/<int:drug_id>")
def delete(drug_id):
    deleted = ctrl.delete(drug_id)
    _cache_store.clear()
    return jsonify({"deleted_rows": deleted})

@bp.get("/manufacturers")
def drugs_by_manufacturers():
    return jsonify(ctrl.get_drugs_by_manufacturers())

@bp.get("/with-ingredients")
def drugs_with_ingredients():
    return jsonify(ctrl.get_drugs_with_ingredients())

@bp.get("/with-usages")
def drugs_with_usages():
    return jsonify(ctrl.get_drugs_with_usages())
