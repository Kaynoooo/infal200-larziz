import uuid
from pathlib import PurePath
from typing import Annotated

from fastapi import APIRouter, HTTPException, Query, UploadFile, status
from fastapi.responses import FileResponse

from logisud.dependencies import RepositoryDep, StorageDep
from logisud.models import (
    Delivery,
    DeliveryCreate,
    DeliveryStats,
    DeliveryStatus,
    DeliveryStatusUpdate,
    PhotoLink,
)
from logisud.repository import DeliveryRepository
from logisud.storage import PRESIGNED_URL_TTL, DiskPhotoStorage

router = APIRouter(prefix="/api", tags=["deliveries"])

MAX_PHOTO_BYTES = 5 * 1024 * 1024
UPLOADED_FILE_HEADERS = {"Content-Security-Policy": "sandbox", "X-Content-Type-Options": "nosniff"}


def _not_found() -> HTTPException:
    return HTTPException(status.HTTP_404_NOT_FOUND, "delivery not found")


async def _photo_key(repository: DeliveryRepository, delivery_id: int) -> str:
    key = await repository.photo_key(delivery_id)

    if key is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "photo not found")

    return key


@router.get("/deliveries")
async def list_deliveries(
    repository: RepositoryDep,
    delivery_status: Annotated[DeliveryStatus | None, Query(alias="status")] = None,
    limit: Annotated[int, Query(ge=1, le=200)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[Delivery]:
    return await repository.list(delivery_status, limit, offset)


@router.post("/deliveries", status_code=status.HTTP_201_CREATED)
async def create_delivery(payload: DeliveryCreate, repository: RepositoryDep) -> Delivery:
    return await repository.create(payload)


@router.get("/deliveries/{delivery_id}")
async def get_delivery(delivery_id: int, repository: RepositoryDep) -> Delivery:
    delivery = await repository.get(delivery_id)

    if delivery is None:
        raise _not_found()

    return delivery


@router.patch("/deliveries/{delivery_id}")
async def update_status(
    delivery_id: int, payload: DeliveryStatusUpdate, repository: RepositoryDep
) -> Delivery:
    delivery = await repository.update_status(delivery_id, payload.status)

    if delivery is None:
        raise _not_found()

    return delivery


@router.put("/deliveries/{delivery_id}/photo")
async def upload_photo(
    delivery_id: int, file: UploadFile, repository: RepositoryDep, storage: StorageDep
) -> Delivery:
    if await repository.get(delivery_id) is None:
        raise _not_found()

    body = await file.read(MAX_PHOTO_BYTES + 1)

    if len(body) > MAX_PHOTO_BYTES:
        raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, "photo exceeds 5 MB")

    suffix = PurePath(file.filename or "").suffix.lower()
    key = f"photos/{delivery_id}/{uuid.uuid4().hex}{suffix}"

    await storage.upload(key, body, file.content_type or "application/octet-stream")

    delivery = await repository.attach_photo(delivery_id, key)

    if delivery is None:
        raise _not_found()

    return delivery


@router.get("/deliveries/{delivery_id}/photo")
async def photo_link(delivery_id: int, repository: RepositoryDep, storage: StorageDep) -> PhotoLink:
    key = await _photo_key(repository, delivery_id)

    if isinstance(storage, DiskPhotoStorage):
        return PhotoLink(url=f"/api/deliveries/{delivery_id}/photo/file", expires_in=None)

    return PhotoLink(url=await storage.presigned_url(key), expires_in=PRESIGNED_URL_TTL)


@router.get("/deliveries/{delivery_id}/photo/file", response_class=FileResponse)
async def photo_file(delivery_id: int, repository: RepositoryDep, storage: StorageDep) -> FileResponse:
    key = await _photo_key(repository, delivery_id)
    path = storage.path(key) if isinstance(storage, DiskPhotoStorage) else None

    if path is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "photo file not found")

    return FileResponse(path, headers=UPLOADED_FILE_HEADERS)


@router.get("/stats")
async def stats(repository: RepositoryDep) -> DeliveryStats:
    return await repository.stats()
