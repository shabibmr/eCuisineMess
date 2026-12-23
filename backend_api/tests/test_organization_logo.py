"""Focused logo API tests, isolated from the live database."""

import base64
import unittest
from unittest.mock import patch

from fastapi import FastAPI
from fastapi.testclient import TestClient

from routers import organizations
from schemas.organizations import OrganizationCreate, OrganizationUpdate


class OrganizationLogoTests(unittest.TestCase):
    def setUp(self):
        app = FastAPI()
        app.include_router(organizations.router)
        self.client = TestClient(app)
        self.logo = "v1:9:2:gABAgA=="
        # 9 wide, 2 high: only the highest bit of every second byte is usable.
        self.row = {
            "id": "org-1", "org_name": "Organization", "trn": None,
            "address": None, "address_to_print": None, "address_to_print_arabic": None,
            "currency": "AED", "phone": None, "email": None, "report_email": None,
            "contact_person": None, "website": None, "notes": None, "is_active": 1,
            "logo_raster": self.logo,
        }

    def test_create_with_valid_logo_or_without_logo(self):
        with patch.object(organizations, "query_one", return_value=None), patch.object(
            organizations, "execute",
        ) as execute:
            for extra, expected in (({"logo_raster": self.logo}, self.logo), ({}, None)):
                result = self.client.post("/api/v1/organizations", json={"org_name": "Organization", **extra})
                self.assertEqual(result.status_code, 201)
                sql, params = execute.call_args.args
                self.assertIn("logo_raster", sql)
                self.assertEqual(sql.count("%s"), len(params))
                self.assertEqual(params[-1], expected)

    def test_logo_bounds_and_canonical_padding(self):
        maximum = "v1:480:240:" + base64.b64encode(b"\xff" * (60 * 240)).decode("ascii")
        self.assertEqual(OrganizationCreate(org_name="Max", logo_raster=maximum).logo_raster, maximum)
        self.assertEqual(OrganizationUpdate(logo_raster=self.logo).logo_raster, self.logo)

    def test_invalid_rasters_rejected_before_db(self):
        invalid = [
            "", "data:image/png;base64,AAAA", "v1:0:1:gA==", "v1:481:1:gA==",
            "v1:8:241:gA==", "v1:8:1:garbage!", "v1:8:1:gAAA",
            "v1:1:1:fw==",  # nonzero unused row bits
            "v1:8:1:AA==",  # blank
            "v1:8:1:gA==\n",
            "a" * 19233,
        ]
        with patch.object(organizations, "query_one") as read, patch.object(
            organizations, "execute",
        ) as execute:
            for raster in invalid:
                self.assertEqual(self.client.post(
                    "/api/v1/organizations", json={"org_name": "Org", "logo_raster": raster},
                ).status_code, 422, raster[:40])
                self.assertEqual(self.client.put(
                    "/api/v1/organizations/org-1", json={"logo_raster": raster},
                ).status_code, 422, raster[:40])
            read.assert_not_called()
            execute.assert_not_called()

    def test_legacy_update_and_recipient_only_update_preserve_logo(self):
        with patch.object(organizations, "query_one", return_value=self.row), patch.object(
            organizations, "execute",
        ) as execute:
            for update in ({"phone": "0000000"}, {"report_email": "reports@example.com"}):
                response = self.client.put("/api/v1/organizations/org-1", json=update)
                self.assertEqual(response.status_code, 200)
                sql, params = execute.call_args.args
                self.assertNotIn("logo_raster", sql)
                self.assertEqual(sql.count("%s"), len(params))

    def test_replace_and_remove_logo(self):
        with patch.object(organizations, "query_one", return_value=self.row), patch.object(
            organizations, "execute",
        ) as execute:
            for logo in ("v1:8:1:QA==", None):
                response = self.client.put("/api/v1/organizations/org-1", json={"logo_raster": logo})
                self.assertEqual(response.status_code, 200)
                sql, params = execute.call_args.args
                self.assertIn("logo_raster = %s", sql)
                self.assertEqual(sql.count("%s"), len(params))
                self.assertEqual(params[-2:], (logo, "org-1"))

    def test_read_and_list_include_persisted_logo(self):
        with patch.object(organizations, "query_one", return_value=self.row.copy()):
            response = self.client.get("/api/v1/organizations/org-1")
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response.json()["logo_raster"], self.logo)
        with patch.object(organizations, "query", return_value=[self.row.copy()]):
            response = self.client.get("/api/v1/organizations")
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response.json()[0]["logo_raster"], self.logo)


if __name__ == "__main__":
    unittest.main()
