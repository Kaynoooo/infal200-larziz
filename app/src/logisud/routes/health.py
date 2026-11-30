from fastapi import APIRouter, HTTPException, status

from logisud.dependencies import DatabaseDep

router = APIRouter(prefix="/health", tags=["health"])


@router.get("/live")
async def live() -> dict[str, str]:
    return {"status": "ok"}


@router.get("/ready")
async def ready(database: DatabaseDep) -> dict[str, str]:
    if not await database.is_ready():
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "database unreachable")

    return {"status": "ok"}
