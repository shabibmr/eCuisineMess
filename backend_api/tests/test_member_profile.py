"""Focused member profile tests; database calls are mocked, no server required."""

import csv
import io
import unittest
from datetime import date
from unittest.mock import patch

from fastapi import FastAPI
from fastapi.testclient import TestClient

from routers import members
from services import report_service


class MemberProfileTests(unittest.TestCase):
    def setUp(self):
        app = FastAPI()
        app.include_router(members.router)
        self.client = TestClient(app)
        self.payload = {
            "name": "Test Member",
            "rfid_tag": "PROFILE-1",
            "validity_start": "2026-01-01",
            "validity_end": "2026-12-31",
        }
        self.row = {
            **self.payload,
            "id": "member-1",
            "phone": None,
            "email": None,
            "cuisine_id": None,
            "status": "ACTIVE",
            "photo_url": None,
            "company_name": "Existing Company",
            "member_type": "SENIOR",
        }

    def test_create_trims_and_canonicalizes(self):
        with patch.object(members, "query_one", return_value=None), patch.object(members, "execute") as execute:
            response = self.client.post("/api/v1/members", json={
                **self.payload, "company_name": " Example Company ", "member_type": " junior ",
            })
        self.assertEqual(response.status_code, 200)
        sql, params = execute.call_args.args
        self.assertIn("company_name, member_type", sql)
        self.assertEqual(sql.count("%s"), len(params))
        self.assertEqual(params[-2:], ("Example Company", "JUNIOR"))

    def test_create_legacy_and_whitespace_company(self):
        with patch.object(members, "query_one", return_value=None), patch.object(members, "execute") as execute:
            for extra in ({}, {"company_name": "   ", "member_type": None}):
                response = self.client.post("/api/v1/members", json={**self.payload, **extra})
                self.assertEqual(response.status_code, 200)
                self.assertEqual(execute.call_args.args[1][-2:], (None, None))

    def test_invalid_profile_rejected_before_database_write(self):
        with patch.object(members, "query_one") as read, patch.object(members, "execute") as execute:
            for extra in ({"member_type": "Manager"}, {"member_type": ""}, {"company_name": "x" * 151}):
                self.assertEqual(self.client.post("/api/v1/members", json={**self.payload, **extra}).status_code, 422)
                self.assertEqual(self.client.put("/api/v1/members/member-1", json=extra).status_code, 422)
            read.assert_not_called()
            execute.assert_not_called()

    def test_update_omitted_profile_does_not_write_columns(self):
        with patch.object(members, "query_one", return_value=self.row), patch.object(members, "execute") as execute:
            response = self.client.put("/api/v1/members/member-1", json={"name": "Changed"})
        self.assertEqual(response.status_code, 200)
        sql, params = execute.call_args.args
        self.assertNotIn("company_name", sql)
        self.assertNotIn("member_type", sql)
        self.assertEqual(sql.count("%s"), len(params))

    def test_update_profile_and_explicit_clear(self):
        with patch.object(members, "query_one", return_value=self.row), patch.object(members, "execute") as execute:
            for data, expected in (
                ({"company_name": " New Company ", "member_type": "Junior"}, ("New Company", "JUNIOR")),
                ({"company_name": None, "member_type": None}, (None, None)),
                ({"company_name": "  ", "member_type": None}, (None, None)),
            ):
                response = self.client.put("/api/v1/members/member-1", json=data)
                self.assertEqual(response.status_code, 200)
                sql, params = execute.call_args.args
                self.assertIn("company_name = %s", sql)
                self.assertIn("member_type = %s", sql)
                self.assertEqual(sql.count("%s"), len(params))
                self.assertEqual(params[-3:], (*expected, "member-1"))

    def test_update_only_company_preserves_type(self):
        with patch.object(members, "query_one", return_value=self.row), patch.object(members, "execute") as execute:
            response = self.client.put("/api/v1/members/member-1", json={"company_name": "New Company"})
        self.assertEqual(response.status_code, 200)
        sql, params = execute.call_args.args
        self.assertIn("company_name = %s", sql)
        self.assertNotIn("member_type", sql)
        self.assertEqual(params[-2:], ("New Company", "member-1"))

    def test_search_and_reads_return_profile(self):
        with patch.object(members, "query", return_value=[self.row.copy()]) as query:
            response = self.client.get("/api/v1/members", params={"search": "Existing Company"})
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response.json()[0]["company_name"], "Existing Company")
            sql, params = query.call_args.args
            self.assertIn("m.company_name LIKE %s", sql)
            self.assertEqual(params, ("%Existing Company%",) * 4)
        with patch.object(members, "query_one", return_value=self.row.copy()):
            for path in ("/api/v1/members/member-1", "/api/v1/members/by-rfid/PROFILE-1"):
                result = self.client.get(path)
                self.assertEqual(result.status_code, 200)
                self.assertEqual(result.json()["member_type"], "SENIOR")

    def test_report_and_pipe_csv_preserve_profile_and_unclassified(self):
        rows = [
            {**self.row, "company_name": "Example | Company", "stored_status": "ACTIVE"},
            {**self.row, "id": "old-member", "company_name": None, "member_type": None, "stored_status": "ACTIVE"},
        ]
        with patch.object(report_service, "query", return_value=rows) as query, patch.object(
            report_service, "get_today", return_value=date(2026, 6, 1),
        ):
            result = report_service.get_members_register_data()
        self.assertIn("m.company_name, m.member_type", query.call_args.args[0])
        self.assertEqual(result["members"][0]["company_name"], "Example | Company")
        self.assertEqual(result["members"][0]["member_type"], "SENIOR")
        self.assertIsNone(result["members"][1]["member_type"])
        exported = report_service.generate_members_csv(result)
        self.assertTrue(exported.startswith("\ufeff"))
        parsed = list(csv.DictReader(io.StringIO(exported.lstrip("\ufeff")), delimiter="|"))
        self.assertEqual(parsed[0]["Company Name"], "Example | Company")
        self.assertEqual(parsed[0]["Member Type"], "Senior")
        self.assertEqual(parsed[1]["Company Name"], "")
        self.assertEqual(parsed[1]["Member Type"], "")


if __name__ == "__main__":
    unittest.main()
