import base64
import binascii
import re
from pydantic import BaseModel, Field, field_validator
from typing import Optional

# Store a bounded, versioned 1-bit raster instead of an arbitrary file.
# Format: v1:<width>:<height>:<base64, MSB-first rows padded to whole bytes>.
MAX_LOGO_WIDTH = 480
MAX_LOGO_HEIGHT = 240
MAX_LOGO_LENGTH = 19232


class OrganizationLogoFields(BaseModel):
    logo_raster: Optional[str] = Field(None, max_length=MAX_LOGO_LENGTH)

    @field_validator("logo_raster")
    @classmethod
    def validate_logo_raster(cls, value):
        if value is None:
            return None
        match = re.fullmatch(r"v1:([1-9][0-9]{0,2}):([1-9][0-9]{0,2}):([A-Za-z0-9+/]+={0,2})", value)
        if match is None:
            raise ValueError("Invalid thermal logo format")
        width, height = int(match[1]), int(match[2])
        if not (width <= MAX_LOGO_WIDTH and height <= MAX_LOGO_HEIGHT):
            raise ValueError("Thermal logo exceeds 480 x 240 dots")
        try:
            pixels = base64.b64decode(match[3], validate=True)
        except (ValueError, binascii.Error):
            raise ValueError("Invalid thermal logo data") from None
        stride = (width + 7) // 8
        if len(pixels) != stride * height or base64.b64encode(pixels).decode("ascii") != match[3]:
            raise ValueError("Invalid thermal logo raster length or encoding")
        if width % 8:
            padding_mask = (1 << (8 - width % 8)) - 1
            if any(pixels[(y + 1) * stride - 1] & padding_mask for y in range(height)):
                raise ValueError("Invalid thermal logo row padding")
        if not any(pixels):
            raise ValueError("The thermal logo is blank")
        return value


class OrganizationCreate(OrganizationLogoFields):
    org_name: str = Field(..., min_length=1, max_length=150)
    trn: Optional[str] = Field(None, max_length=50)
    address: Optional[str] = None
    address_to_print: Optional[str] = None
    address_to_print_arabic: Optional[str] = None
    currency: str = Field("AED", max_length=10)
    phone: Optional[str] = Field(None, max_length=30)
    email: Optional[str] = Field(None, max_length=100)
    report_email: Optional[str] = Field(None, max_length=255)
    contact_person: Optional[str] = Field(None, max_length=100)
    website: Optional[str] = Field(None, max_length=150)
    notes: Optional[str] = Field(None, max_length=255)
    is_active: int = 1

class OrganizationUpdate(OrganizationLogoFields):
    org_name: Optional[str] = Field(None, min_length=1, max_length=150)
    trn: Optional[str] = Field(None, max_length=50)
    address: Optional[str] = None
    address_to_print: Optional[str] = None
    address_to_print_arabic: Optional[str] = None
    currency: Optional[str] = Field(None, max_length=10)
    phone: Optional[str] = Field(None, max_length=30)
    email: Optional[str] = Field(None, max_length=100)
    report_email: Optional[str] = Field(None, max_length=255)
    contact_person: Optional[str] = Field(None, max_length=100)
    website: Optional[str] = Field(None, max_length=150)
    notes: Optional[str] = Field(None, max_length=255)
    is_active: Optional[int] = None
