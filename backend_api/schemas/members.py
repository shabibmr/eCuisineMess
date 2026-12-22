from pydantic import BaseModel, Field, field_validator
from typing import Literal, Optional


class MemberProfileFields(BaseModel):
    company_name: Optional[str] = Field(None, max_length=150)
    member_type: Optional[Literal['SENIOR', 'JUNIOR']] = None

    @field_validator('company_name', mode='before')
    @classmethod
    def normalize_company_name(cls, value):
        return (value.strip() or None) if isinstance(value, str) else value

    @field_validator('member_type', mode='before')
    @classmethod
    def normalize_member_type(cls, value):
        return value.strip().upper() if isinstance(value, str) else value


class MemberCreate(MemberProfileFields):
    name: str = Field(..., min_length=1, max_length=150)
    rfid_tag: str = Field(..., min_length=1, max_length=64)
    phone: Optional[str] = None
    email: Optional[str] = None
    cuisine_id: Optional[str] = None
    validity_start: str = Field(..., description="YYYY-MM-DD")
    validity_end: str = Field(..., description="YYYY-MM-DD")
    status: str = "ACTIVE"
    photo_url: Optional[str] = None

class MemberUpdate(MemberProfileFields):
    name: Optional[str] = None
    rfid_tag: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    cuisine_id: Optional[str] = None
    validity_start: Optional[str] = None
    validity_end: Optional[str] = None
    status: Optional[str] = None
    photo_url: Optional[str] = None

class MemberStatusUpdate(BaseModel):
    status: str = Field(..., description="ACTIVE or SUSPENDED")
