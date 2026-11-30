import time
from typing import Annotated

from fastapi import APIRouter, Query
from starlette.concurrency import run_in_threadpool

router = APIRouter(prefix="/api/load", tags=["load"])


def _burn_cpu(duration: float) -> None:
    deadline = time.perf_counter() + duration

    while time.perf_counter() < deadline:
        sum(i * i for i in range(10_000))


@router.post("/cpu")
async def cpu(duration_ms: Annotated[int, Query(ge=1, le=5_000)] = 500) -> dict[str, int]:
    await run_in_threadpool(_burn_cpu, duration_ms / 1000)

    return {"duration_ms": duration_ms}
