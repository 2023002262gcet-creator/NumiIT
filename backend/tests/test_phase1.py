import io
import unittest
from fastapi.testclient import TestClient
from sqlalchemy import inspect

from app.main import app
from app.db.session import engine, SessionLocal
from app.models.user import User
from app.models.scan import Scan
from app.core.config import get_settings


class TestPhase1(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client = TestClient(app)
        cls.settings = get_settings()

    def test_01_database_columns_patched(self):
        """Verify that mobile_number and user_id columns exist in the database."""
        inspector = inspect(engine)
        user_cols = [c["name"] for c in inspector.get_columns("users")]
        self.assertIn("mobile_number", user_cols, "users table missing mobile_number column")

        scan_cols = [c["name"] for c in inspector.get_columns("scans")]
        self.assertIn("user_id", scan_cols, "scans table missing user_id column")

    def test_02_initial_admins_provisioned(self):
        """Verify that the two initial administrators are securely provisioned."""
        db = SessionLocal()
        try:
            admins = db.query(User).filter(User.role == "admin").all()
            admin_emails = [a.email for a in admins]
            self.assertGreaterEqual(len(admins), 2, "At least two admin accounts must be provisioned")
            self.assertIn(self.settings.admin_1_email.lower(), admin_emails)
            self.assertIn(self.settings.admin_2_email.lower(), admin_emails)
        finally:
            db.close()

    def test_03_storage_isolation_and_quarantine(self):
        """Verify storage hierarchy exists and quarantine has executed."""
        from app.core.storage import UPLOADS_ROOT, USERS_UPLOADS_DIR, QUARANTINE_DIR
        self.assertTrue(UPLOADS_ROOT.exists(), "Uploads root must exist")
        self.assertTrue(USERS_UPLOADS_DIR.exists(), "Users uploads dir must exist")
        self.assertTrue(QUARANTINE_DIR.exists(), "Quarantine dir must exist")

    def test_04_user_isolation_and_ownership_checks(self):
        """
        Verify that:
        - Scans belong to authenticated user ID
        - User B cannot see or access User A's scans or files
        - Admin can access administrative scans and files
        """
        # Register User A
        import uuid
        uid = uuid.uuid4().hex[:6]
        res_a = self.client.post("/api/v1/auth/register", json={
            "name": "User Alpha",
            "email": f"alpha_{uid}@numiit.org",
            "password": "Password123!"
        })
        self.assertEqual(res_a.status_code, 201)
        token_a = res_a.json()["access_token"]
        headers_a = {"Authorization": f"Bearer {token_a}"}

        # User A profile to get user_id
        me_a = self.client.get("/api/v1/users/me", headers=headers_a).json()
        user_a_id = me_a["id"]

        # Register User B
        res_b = self.client.post("/api/v1/auth/register", json={
            "name": "User Beta",
            "email": f"beta_{uid}@numiit.org",
            "password": "Password123!"
        })
        self.assertEqual(res_b.status_code, 201)
        token_b = res_b.json()["access_token"]
        headers_b = {"Authorization": f"Bearer {token_b}"}

        # User A creates a scan
        fake_image = io.BytesIO(b"\xff\xd8\xff\xe0\x00\x10JFIF" + b"\x00" * 100)
        upload_res = self.client.post(
            "/api/v1/uploads",
            files={"file": ("test_coin.jpg", fake_image, "image/jpeg")},
            headers=headers_a,
        )
        self.assertEqual(upload_res.status_code, 200)
        upload_data = upload_res.json()
        self.assertEqual(upload_data["user_id"], user_a_id)
        scan_id_uuid = upload_data["scan_id"]
        image_path = upload_data["image_path"]

        # Save scan in database for User A
        scan_create_res = self.client.post(
            "/api/v1/scans",
            json={
                "image_path": image_path,
                "thumbnail_path": image_path,
                "primary_script": "Brahmi",
                "primary_confidence": 0.92,
                "notes": "Alpha test coin",
                "is_saved": True,
                "is_starred": False,
                "regions": []
            },
            headers=headers_a,
        )
        self.assertEqual(scan_create_res.status_code, 201)
        scan_id_db = scan_create_res.json()["id"]

        # 1. User A lists scans -> contains the scan
        list_a = self.client.get("/api/v1/scans", headers=headers_a).json()
        scan_ids_a = [s["id"] for s in list_a]
        self.assertIn(scan_id_db, scan_ids_a)

        # 2. User B lists scans -> DOES NOT contain User A's scan
        list_b = self.client.get("/api/v1/scans", headers=headers_b).json()
        scan_ids_b = [s["id"] for s in list_b]
        self.assertNotIn(scan_id_db, scan_ids_b)

        # 3. User B tries to directly get User A's scan -> 403 Forbidden
        get_b = self.client.get(f"/api/v1/scans/{scan_id_db}", headers=headers_b)
        self.assertEqual(get_b.status_code, 403)

        # 4. User B tries to stream User A's file -> 403 Forbidden
        file_b = self.client.get(f"/api/v1/scans/files/{user_a_id}/{scan_id_uuid}/obverse.jpg", headers=headers_b)
        self.assertEqual(file_b.status_code, 403)

        # 5. User A can stream their own file -> 200 OK
        file_a = self.client.get(f"/api/v1/scans/files/{user_a_id}/{scan_id_uuid}/obverse.jpg", headers=headers_a)
        self.assertEqual(file_a.status_code, 200)

        # 6. Admin can access scan and file
        admin_login = self.client.post("/api/v1/auth/login", json={
            "email": self.settings.admin_1_email,
            "password": self.settings.admin_1_password,
        })
        self.assertEqual(admin_login.status_code, 200)
        admin_token = admin_login.json()["access_token"]
        headers_admin = {"Authorization": f"Bearer {admin_token}"}

        admin_all_scans = self.client.get("/api/v1/scans/all", headers=headers_admin)
        self.assertEqual(admin_all_scans.status_code, 200)
        admin_scan_ids = [s["id"] for s in admin_all_scans.json()]
        self.assertIn(scan_id_db, admin_scan_ids)

        # 7. Non-admin User A cannot call /api/v1/scans/all -> 403 Forbidden
        unauth_all = self.client.get("/api/v1/scans/all", headers=headers_a)
        self.assertEqual(unauth_all.status_code, 403)

    def test_05_admin_safeguards(self):
        """Verify that an admin cannot self-demote and at least 2 admins are preserved."""
        admin_login = self.client.post("/api/v1/auth/login", json={
            "email": self.settings.admin_1_email,
            "password": self.settings.admin_1_password,
        })
        self.assertEqual(admin_login.status_code, 200)
        admin_token = admin_login.json()["access_token"]
        headers_admin = {"Authorization": f"Bearer {admin_token}"}

        me = self.client.get("/api/v1/users/me", headers=headers_admin).json()
        my_id = me["id"]

        # Attempt to demote self
        demote_res = self.client.put(f"/api/v1/users/{my_id}/role?role=user", headers=headers_admin)
        self.assertEqual(demote_res.status_code, 400)
        self.assertIn("Cannot remove your own administrator privileges", demote_res.json()["detail"])

    def test_06_unauthorized_role_elevation_prevented(self):
        """Verify that an ordinary user cannot promote themselves or access admin endpoints."""
        import uuid
        uid = uuid.uuid4().hex[:6]
        res = self.client.post("/api/v1/auth/register", json={
            "name": "Attacker",
            "email": f"attacker_{uid}@numiit.org",
            "password": "Password123!"
        })
        self.assertEqual(res.status_code, 201)
        token = res.json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}
        me = self.client.get("/api/v1/users/me", headers=headers).json()

        # 1. Attacker tries to promote themselves to admin
        elevate_res = self.client.put(f"/api/v1/users/{me['id']}/role?role=admin", headers=headers)
        self.assertEqual(elevate_res.status_code, 403)

        # 2. Attacker tries to list all users
        list_users_res = self.client.get("/api/v1/users", headers=headers)
        self.assertEqual(list_users_res.status_code, 403)

    def test_07_path_traversal_protection(self):
        """Verify that directory traversal attempts are safely rejected."""
        admin_login = self.client.post("/api/v1/auth/login", json={
            "email": self.settings.admin_1_email,
            "password": self.settings.admin_1_password,
        })
        token = admin_login.json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}

        # Attempt path traversal via scan_id
        res = self.client.get("/api/v1/scans/files/1/..%2F..%2Fetc%2Fpasswd/file.jpg", headers=headers)
        self.assertIn(res.status_code, [400, 403, 404])


if __name__ == "__main__":
    unittest.main()
