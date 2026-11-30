import shutil

import pytest
from httpx import AsyncClient

from logisud.config import Settings


async def test_create_and_get(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    created = await client.post("/api/deliveries", json=delivery_payload)

    assert created.status_code == 201

    body = created.json()

    assert body["tracking_code"].startswith("LS-")
    assert body["status"] == "pending"
    assert body["has_photo"] is False

    fetched = await client.get(f"/api/deliveries/{body['id']}")

    assert fetched.json() == body


@pytest.mark.parametrize(
    "override",
    [{"weight_kg": 0}, {"weight_kg": 40_000}, {"customer": ""}, {"origin_city": "x" * 81}],
)
async def test_create_rejects_invalid_payload(
    client: AsyncClient, delivery_payload: dict[str, object], override: dict[str, object]
) -> None:
    response = await client.post("/api/deliveries", json=delivery_payload | override)

    assert response.status_code == 422


async def test_unknown_delivery_returns_404(client: AsyncClient) -> None:
    assert (await client.get("/api/deliveries/999")).status_code == 404

    patched = await client.patch("/api/deliveries/999", json={"status": "delivered"})

    assert patched.status_code == 404


async def test_update_status_and_filter(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    first = (await client.post("/api/deliveries", json=delivery_payload)).json()

    await client.post("/api/deliveries", json=delivery_payload)

    patched = await client.patch(f"/api/deliveries/{first['id']}", json={"status": "in_transit"})

    assert patched.json()["status"] == "in_transit"

    in_transit = (await client.get("/api/deliveries", params={"status": "in_transit"})).json()

    assert [delivery["id"] for delivery in in_transit] == [first["id"]]
    assert len((await client.get("/api/deliveries")).json()) == 2


async def test_rejects_unknown_status(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    created = (await client.post("/api/deliveries", json=delivery_payload)).json()
    response = await client.patch(f"/api/deliveries/{created['id']}", json={"status": "lost"})

    assert response.status_code == 422


async def test_pagination(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    for _ in range(5):
        await client.post("/api/deliveries", json=delivery_payload)

    page = (await client.get("/api/deliveries", params={"limit": 2, "offset": 4})).json()

    assert len(page) == 1
    assert (await client.get("/api/deliveries", params={"limit": 500})).status_code == 422


async def test_stats(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    created = (await client.post("/api/deliveries", json=delivery_payload)).json()

    await client.post("/api/deliveries", json=delivery_payload)
    await client.patch(f"/api/deliveries/{created['id']}", json={"status": "delivered"})

    stats = (await client.get("/api/stats")).json()

    assert stats["total"] == 2
    assert stats["by_status"] == {"pending": 1, "in_transit": 0, "delivered": 1, "incident": 0}
    assert stats["delivered_today"] == 1


async def test_photo_is_stored_on_disk(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    created = (await client.post("/api/deliveries", json=delivery_payload)).json()
    upload = await client.put(
        f"/api/deliveries/{created['id']}/photo", files={"file": ("parcel.jpg", b"jpeg", "image/jpeg")}
    )

    assert upload.status_code == 200
    assert upload.json()["has_photo"] is True

    link = (await client.get(f"/api/deliveries/{created['id']}/photo")).json()

    assert link == {"url": f"/api/deliveries/{created['id']}/photo/file", "expires_in": None}

    photo = await client.get(link["url"])

    assert photo.status_code == 200
    assert photo.content == b"jpeg"
    assert photo.headers["content-type"] == "image/jpeg"
    assert photo.headers["content-security-policy"] == "sandbox"


async def test_photo_file_missing_from_disk(
    client: AsyncClient, settings: Settings, delivery_payload: dict[str, object]
) -> None:
    created = (await client.post("/api/deliveries", json=delivery_payload)).json()

    await client.put(
        f"/api/deliveries/{created['id']}/photo", files={"file": ("parcel.jpg", b"jpeg", "image/jpeg")}
    )
    shutil.rmtree(settings.storage_dir / "photos" / str(created["id"]))

    response = await client.get(f"/api/deliveries/{created['id']}/photo/file")

    assert response.status_code == 404
    assert response.json()["detail"] == "photo file not found"


async def test_photo_not_found(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    created = (await client.post("/api/deliveries", json=delivery_payload)).json()

    for path in (f"/api/deliveries/{created['id']}/photo", f"/api/deliveries/{created['id']}/photo/file"):
        response = await client.get(path)

        assert response.status_code == 404
        assert response.json()["detail"] == "photo not found"


async def test_photo_upload_limits(client: AsyncClient, delivery_payload: dict[str, object]) -> None:
    created = (await client.post("/api/deliveries", json=delivery_payload)).json()
    too_large = await client.put(
        f"/api/deliveries/{created['id']}/photo",
        files={"file": ("parcel.jpg", b"x" * (5 * 1024 * 1024 + 1), "image/jpeg")},
    )
    unknown = await client.put(
        "/api/deliveries/999/photo", files={"file": ("parcel.jpg", b"jpeg", "image/jpeg")}
    )

    assert too_large.status_code == 413
    assert unknown.status_code == 404
