from datetime import datetime
from enum import StrEnum
from typing import Literal

from pydantic import BaseModel, Field


class DeliveryStatus(StrEnum):
    PENDING = "pending"
    IN_TRANSIT = "in_transit"
    DELIVERED = "delivered"
    INCIDENT = "incident"


class DeliveryCreate(BaseModel):
    customer: str = Field(min_length=1, max_length=120)
    origin_city: str = Field(min_length=1, max_length=80)
    destination_city: str = Field(min_length=1, max_length=80)
    weight_kg: float = Field(gt=0, le=30_000)


class DeliveryStatusUpdate(BaseModel):
    status: DeliveryStatus


class Delivery(BaseModel):
    id: int
    tracking_code: str
    customer: str
    origin_city: str
    destination_city: str
    weight_kg: float
    status: DeliveryStatus
    has_photo: bool
    created_at: datetime
    updated_at: datetime


class PhotoLink(BaseModel):
    url: str
    expires_in: int | None


class DeliveryStats(BaseModel):
    total: int
    by_status: dict[DeliveryStatus, int]
    delivered_today: int


class AppInfo(BaseModel):
    title: str
    version: str
    hostname: str
    database_host: str | None
    storage: Literal["disk", "s3"]
