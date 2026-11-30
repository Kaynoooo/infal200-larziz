import socket

from fastapi import APIRouter

from logisud.dependencies import DatabaseDep, SettingsDep, StorageDep
from logisud.models import AppInfo
from logisud.storage import DiskPhotoStorage

router = APIRouter(prefix="/api", tags=["system"])


@router.get("/info")
async def info(settings: SettingsDep, database: DatabaseDep, storage: StorageDep) -> AppInfo:
    return AppInfo(
        title=settings.app_title,
        version=settings.app_version,
        hostname=socket.gethostname(),
        database_host=database.host,
        storage="disk" if isinstance(storage, DiskPhotoStorage) else "s3",
    )
