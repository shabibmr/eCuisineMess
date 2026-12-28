from pydantic import BaseModel, Field
from typing import List, Optional

class MemberCreate(BaseModel):
    name: str = Field(..., min_length=1, max_length=150)
    rfid_tag: str = Field(..., min_length=1, max_length=64)
    phone: Optional[str] = None
    email: Optional[str] = None
    cuisine_id: Optional[str] = None
    validity_start: str = Field(..., description="YYYY-MM-DD")
    validity_end: str = Field(..., description="YYYY-MM-DD")
    status: str = "ACTIVE"
    grade: str = "JUNIOR"
    company_name: Optional[str] = None
    photo_url: Optional[str] = None

class MemberUpdate(BaseModel):
    name: Optional[str] = None
    rfid_tag: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    cuisine_id: Optional[str] = None
    validity_start: Optional[str] = None
    validity_end: Optional[str] = None
    status: Optional[str] = None
    grade: Optional[str] = None
    company_name: Optional[str] = None
    photo_url: Optional[str] = None

class MemberStatusUpdate(BaseModel):
    status: str = Field(..., description="ACTIVE or SUSPENDED")

class MemberImportRow(BaseModel):
    row: int = 2
    name: str = ""
    rfid_tag: str = ""
    phone: Optional[str] = None
    email: Optional[str] = None
    cuisine: Optional[str] = None
    company_name: Optional[str] = None
    grade: Optional[str] = None
    validity_start: str = ""
    validity_end: str = ""
    status: Optional[str] = None

class MemberImportRequest(BaseModel):
    rows: List[MemberImportRow] = Field(default_factory=list)
