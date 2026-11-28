import io
import os
import unittest
import uuid
from pathlib import Path
from fastapi.testclient import TestClient
from PIL import Image

from app.main import app
from app.core.config import get_settings
from app.core.storage import (
    UPLOADS_ROOT,
    USERS_UPLOADS_DIR,
    QUARANTINE_DIR,
    get_user_scan_dir,
)


class TestPhase6(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client = TestClient(app)
        cls.settings = get_settings()

        # Helper: Create sample JPEG bytes for testing scan upload
        img = Image.new("RGB", (224, 224), color=(180, 150, 80))
        buf = io.BytesIO()
        img.save(buf, format="JPEG")
        cls.sample_image_bytes = buf.getvalue()

    def _register_mobile_user(self, name_prefix="User"):
        mobile = f"+9188{uuid.uuid4().int % 100000000:08d}"
        send_res = self.client.post("/api/v1/auth/otp/send", json={"mobile_number": mobile})
        self.assertEqual(send_res.status_code, 200)
        otp = send_res.json()["dev_otp"]

        verif_res = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": otp})
        self.assertEqual(verif_res.status_code, 200)
        verif_token = verif_res.json()["verification_token"]

        reg_res = self.client.post("/api/v1/auth/register-mobile", json={
            "verification_token": verif_token,
            "name": f"{name_prefix}_{uuid.uuid4().hex[:6]}",
            "password": "StrongPassword123!",
        })
        self.assertEqual(reg_res.status_code, 201)
        token = reg_res.json()["access_token"]

        me = self.client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token}"}).json()
        return {
            "token": token,
            "id": me["id"],
            "email": me["email"],
            "mobile": mobile,
        }

    def _login_admin(self, email=None, password=None):
        email = email or self.settings.admin_1_email
        password = password or self.settings.admin_1_password
        res = self.client.post("/api/v1/auth/login", json={"email": email, "password": password})
        self.assertEqual(res.status_code, 200)
        return res.json()["access_token"]

    def test_01_storage_hierarchy_and_quarantine_integrity(self):
        """Verify storage hierarchy exists and legacy quarantine folder is intact."""
        self.assertTrue(UPLOADS_ROOT.exists(), "Base uploads directory must exist")
        self.assertTrue(USERS_UPLOADS_DIR.exists(), "users directory must exist")
        self.assertTrue(QUARANTINE_DIR.exists(), "legacy_quarantine directory must exist")

    def test_02_multi_user_data_isolation(self):
        """
        Verify strict user data isolation:
        - User A uploads a scan.
        - User B cannot see User A's scan in lists.
        - User B cannot view User A's scan details (404/403).
        - User B cannot stream User A's scan images (403/404).
        - User B cannot delete User A's scan (404/403).
        """
        user_a = self._register_mobile_user("UserA")
        user_b = self._register_mobile_user("UserB")

        # 1. User A uploads image to storage
        upload_res = self.client.post(
            "/api/v1/uploads",
            files={"file": ("obverse.jpg", io.BytesIO(self.sample_image_bytes), "image/jpeg")},
            headers={"Authorization": f"Bearer {user_a['token']}"},
        )
        self.assertEqual(upload_res.status_code, 200)
        upload_data = upload_res.json()
        self.assertEqual(upload_data["user_id"], user_a["id"])
        scan_uuid = upload_data["scan_id"]
        image_path = upload_data["image_path"]

        # 2. User A creates scan record
        scan_create_res = self.client.post(
            "/api/v1/scans",
            json={
                "image_path": image_path,
                "thumbnail_path": image_path,
                "primary_script": "Brahmi",
                "primary_confidence": 0.94,
                "regions": [],
            },
            headers={"Authorization": f"Bearer {user_a['token']}"},
        )
        self.assertEqual(scan_create_res.status_code, 201)
        scan_a = scan_create_res.json()
        scan_a_id = scan_a["id"]
        self.assertEqual(scan_a["user_id"], user_a["id"])

        # 3. Verify disk directory isolation
        user_a_scan_dir = Path(get_user_scan_dir(user_a["id"], scan_uuid))
        self.assertTrue(user_a_scan_dir.exists())
        self.assertTrue(str(user_a["id"]) in str(user_a_scan_dir))

        # 4. User B queries /api/v1/scans/
        list_b_res = self.client.get(
            "/api/v1/scans",
            headers={"Authorization": f"Bearer {user_b['token']}"},
        )
        self.assertEqual(list_b_res.status_code, 200)
        scans_b = list_b_res.json()
        scan_ids_b = [s["id"] for s in scans_b]
        self.assertNotIn(scan_a_id, scan_ids_b, "User B must not see User A's scan in list")

        # 5. User B tries to get User A's scan details directly
        get_b_res = self.client.get(
            f"/api/v1/scans/{scan_a_id}",
            headers={"Authorization": f"Bearer {user_b['token']}"},
        )
        self.assertIn(get_b_res.status_code, [403, 404], "User B must be forbidden or not found")

        # 6. User B tries to access User A's scan files directly
        file_b_res = self.client.get(
            f"/api/v1/scans/files/{user_a['id']}/{scan_uuid}/obverse.jpg",
            headers={"Authorization": f"Bearer {user_b['token']}"},
        )
        self.assertEqual(file_b_res.status_code, 403, "Direct file streaming across users must return 403")

        # 7. User B tries to delete User A's scan
        del_b_res = self.client.delete(
            f"/api/v1/scans/{scan_a_id}",
            headers={"Authorization": f"Bearer {user_b['token']}"},
        )
        self.assertIn(del_b_res.status_code, [403, 404], "User B cannot delete User A's scan")

        # 8. Verify User A can still access their own scan
        get_a_res = self.client.get(
            f"/api/v1/scans/{scan_a_id}",
            headers={"Authorization": f"Bearer {user_a['token']}"},
        )
        self.assertEqual(get_a_res.status_code, 200)
        self.assertEqual(get_a_res.json()["id"], scan_a_id)

    def test_03_admin_global_visibility_and_diagnostics(self):
        """
        Verify Admin capabilities:
        - Admin can see global scans from all users via /api/v1/scans/admin/all.
        - Admin can access /api/v1/admin/diagnostics.
        """
        admin_token = self._login_admin()

        # Admin global scans
        admin_scans_res = self.client.get(
            "/api/v1/scans/all",
            headers={"Authorization": f"Bearer {admin_token}"},
        )
        self.assertEqual(admin_scans_res.status_code, 200)
        self.assertIsInstance(admin_scans_res.json(), list)

        # Admin system diagnostics
        diag_res = self.client.get(
            "/api/v1/admin/diagnostics",
            headers={"Authorization": f"Bearer {admin_token}"},
        )
        self.assertEqual(diag_res.status_code, 200)
        diag = diag_res.json()
        self.assertEqual(diag["status"], "ok")
        self.assertIn("storage", diag)
        self.assertIn("initial_admins_provisioned", diag)
        self.assertIn(self.settings.admin_1_email, diag["initial_admins_provisioned"])
        self.assertIn(self.settings.admin_2_email, diag["initial_admins_provisioned"])
        self.assertTrue(diag["storage"]["user_isolated_folders_count"] >= 1)

    def test_04_unauthenticated_access_strictly_blocked(self):
        """Verify unauthenticated requests to protected endpoints return 401 or 403."""
        # 1. Endpoints strictly requiring valid JWT token -> 401
        strict_jwt_endpoints = [
            ("GET", "/api/v1/scans/all"),
            ("GET", "/api/v1/users/me"),
            ("GET", "/api/v1/admin/diagnostics"),
            ("GET", "/api/v1/users/"),
        ]
        for method, endpoint in strict_jwt_endpoints:
            res = self.client.get(endpoint)
            self.assertEqual(
                res.status_code,
                401,
                f"Endpoint {endpoint} must reject unauthenticated requests with 401, got {res.status_code}",
            )

        # 2. Endpoints requiring ownership or admin authorization -> 403
        file_res = self.client.get(f"/api/v1/scans/files/1/{uuid.uuid4()}/obverse.jpg")
        self.assertEqual(file_res.status_code, 403, "Unauthenticated file access must return 403")

    def test_05_session_logout_token_revocation(self):
        """Verify that logging out revokes the token and blocks subsequent calls."""
        user = self._register_mobile_user("RevokeTest")
        token = user["token"]

        # Call with valid token -> 200
        res1 = self.client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(res1.status_code, 200)

        # Logout -> 200
        logout_res = self.client.post("/api/v1/auth/logout", headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(logout_res.status_code, 200)

        # Subsequent call with revoked token -> 401
        res2 = self.client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(res2.status_code, 401, "Revoked token must be rejected with 401")

    def test_06_public_health_check_safe(self):
        """Verify public health endpoint is lightweight and contains zero internal server secrets."""
        res = self.client.get("/api/v1/health")
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertEqual(data.get("status"), "ok")
        self.assertNotIn("storage", data)
        self.assertNotIn("initial_admins_provisioned", data)
        self.assertNotIn("total_users", data)


if __name__ == "__main__":
    unittest.main()
