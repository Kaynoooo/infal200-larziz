import asyncio

from httpx import AsyncClient


async def test_metrics_expose_http_and_business_series(
    client: AsyncClient, delivery_payload: dict[str, object]
) -> None:
    await client.post("/api/deliveries", json=delivery_payload)
    await asyncio.sleep(0.3)

    metrics = (await client.get("/metrics")).text

    assert 'http_requests_total{method="POST",route="/api/deliveries",status="201"}' in metrics
    assert 'logisud_deliveries{status="pending"} 1.0' in metrics
    assert "logisud_database_ready 1.0" in metrics
    assert "process_cpu_seconds_total" not in metrics
    assert "python_info" not in metrics


async def test_health_and_metrics_are_not_counted(client: AsyncClient) -> None:
    await client.get("/health/ready")

    metrics = (await client.get("/metrics")).text

    assert 'route="/health/ready"' not in metrics
    assert 'route="/metrics"' not in metrics


async def test_cpu_load_endpoint(client: AsyncClient) -> None:
    response = await client.post("/api/load/cpu", params={"duration_ms": 50})

    assert response.status_code == 200
    assert response.json() == {"duration_ms": 50}
    assert (await client.post("/api/load/cpu", params={"duration_ms": 10_000})).status_code == 422
