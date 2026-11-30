from httpx import AsyncClient


async def test_live(client: AsyncClient) -> None:
    response = await client.get("/health/live")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


async def test_ready(client: AsyncClient) -> None:
    response = await client.get("/health/ready")

    assert response.status_code == 200


async def test_info(client: AsyncClient) -> None:
    body = (await client.get("/api/info")).json()

    assert body["title"] == "Logisud Tracker"
    assert body["hostname"]
    assert body["storage"] == "disk"


async def test_index_is_served(client: AsyncClient) -> None:
    response = await client.get("/")

    assert response.status_code == 200
    assert "Logisud Tracker" in response.text
