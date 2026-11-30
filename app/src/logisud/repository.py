import secrets
from datetime import UTC, datetime
from typing import Any

from logisud.database import Database
from logisud.models import Delivery, DeliveryCreate, DeliveryStats, DeliveryStatus

_RETURNING = """
    id, tracking_code, customer, origin_city, destination_city,
    weight_kg::float AS weight_kg, status, photo_key IS NOT NULL AS has_photo,
    created_at, updated_at
"""

_LIST = (
    "SELECT" + _RETURNING + "FROM deliveries"
    " WHERE %(status)s::text IS NULL OR status = %(status)s::text"
    " ORDER BY created_at DESC, id DESC"
    " LIMIT %(limit)s OFFSET %(offset)s"
)
_GET = "SELECT" + _RETURNING + "FROM deliveries WHERE id = %s"
_INSERT = (
    "INSERT INTO deliveries (tracking_code, customer, origin_city, destination_city, weight_kg)"
    " VALUES (%s, %s, %s, %s, %s) RETURNING" + _RETURNING
)
_UPDATE_STATUS = "UPDATE deliveries SET status = %s, updated_at = now() WHERE id = %s RETURNING" + _RETURNING
_UPDATE_PHOTO = (
    "UPDATE deliveries SET photo_key = %s, updated_at = now() WHERE id = %s RETURNING" + _RETURNING
)
_PHOTO_KEY = "SELECT photo_key FROM deliveries WHERE id = %s"
_COUNT_BY_STATUS = "SELECT status, count(*) AS total FROM deliveries GROUP BY status"
_DELIVERED_TODAY = (
    "SELECT count(*) AS total FROM deliveries"
    " WHERE status = 'delivered' AND updated_at >= date_trunc('day', now())"
)


def _to_delivery(row: dict[str, Any] | None) -> Delivery | None:
    return None if row is None else Delivery.model_validate(row)


def _tracking_code() -> str:
    return f"LS-{datetime.now(UTC):%y%m}-{secrets.token_hex(3).upper()}"


class DeliveryRepository:
    def __init__(self, database: Database) -> None:
        self._db = database

    async def list(self, status: DeliveryStatus | None, limit: int, offset: int) -> list[Delivery]:
        rows = await self._db.fetch_all(_LIST, {"status": status, "limit": limit, "offset": offset})

        return [Delivery.model_validate(row) for row in rows]

    async def get(self, delivery_id: int) -> Delivery | None:
        return _to_delivery(await self._db.fetch_one(_GET, (delivery_id,)))

    async def create(self, data: DeliveryCreate) -> Delivery:
        row = await self._db.fetch_one(
            _INSERT,
            (_tracking_code(), data.customer, data.origin_city, data.destination_city, data.weight_kg),
        )
        delivery = _to_delivery(row)

        if delivery is None:
            raise RuntimeError("INSERT returned no row")

        return delivery

    async def update_status(self, delivery_id: int, status: DeliveryStatus) -> Delivery | None:
        return _to_delivery(await self._db.fetch_one(_UPDATE_STATUS, (status, delivery_id)))

    async def photo_key(self, delivery_id: int) -> str | None:
        row = await self._db.fetch_one(_PHOTO_KEY, (delivery_id,))

        return None if row is None else row["photo_key"]

    async def attach_photo(self, delivery_id: int, key: str) -> Delivery | None:
        return _to_delivery(await self._db.fetch_one(_UPDATE_PHOTO, (key, delivery_id)))

    async def stats(self) -> DeliveryStats:
        rows = await self._db.fetch_all(_COUNT_BY_STATUS)
        today = await self._db.fetch_one(_DELIVERED_TODAY)
        by_status = dict.fromkeys(DeliveryStatus, 0)

        by_status.update({DeliveryStatus(row["status"]): row["total"] for row in rows})

        return DeliveryStats(
            total=sum(by_status.values()),
            by_status=by_status,
            delivered_today=today["total"] if today else 0,
        )
