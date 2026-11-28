import unittest
import uuid
from fastapi.testclient import TestClient

from app.main import app
from app.core.config import get_settings
from app.core.otp import otp_service


class TestPhase2(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client = TestClient(app)
        cls.settings = get_settings()

    def test_01_mobile_normalization(self):
        """Test normalization of various mobile number input formats."""
        self.assertEqual(otp_service.normalize_mobile("9876543210"), "+919876543210")
        self.assertEqual(otp_service.normalize_mobile("+91 98765-43210"), "+919876543210")
        self.assertEqual(otp_service.normalize_mobile("09876543210"), "+919876543210")
        self.assertEqual(otp_service.normalize_mobile("+14155552671"), "+14155552671")

        # Invalid formats
        with self.assertRaises(Exception):
            otp_service.normalize_mobile("12345")
        with self.assertRaises(Exception):
            otp_service.normalize_mobile("invalid-phone")

    def test_02_otp_send_and_cooldown_rate_limiting(self):
        """Test OTP generation and 60-second cooldown rate-limiting."""
        mobile = f"+9199{uuid.uuid4().int % 100000000:08d}"

        # 1. First send -> Success
        res1 = self.client.post("/api/v1/auth/otp/send", json={"mobile_number": mobile})
        self.assertEqual(res1.status_code, 200)
        data1 = res1.json()
        self.assertIn("Demo OTP generated", data1["message"])
        self.assertIsNotNone(data1.get("dev_otp"))
        self.assertEqual(len(data1["dev_otp"]), 6)

        # 2. Immediate second send -> 429 Rate Limit
        res2 = self.client.post("/api/v1/auth/otp/send", json={"mobile_number": mobile})
        self.assertEqual(res2.status_code, 429)
        self.assertIn("Please wait", res2.json()["detail"])

    def test_03_otp_attempt_limits_and_replay_protection(self):
        """Test that 3 incorrect OTP attempts invalidate the OTP and replay is blocked."""
        mobile = f"+9198{uuid.uuid4().int % 100000000:08d}"
        send_res = self.client.post("/api/v1/auth/otp/send", json={"mobile_number": mobile})
        self.assertEqual(send_res.status_code, 200)
        correct_otp = send_res.json()["dev_otp"]

        # Attempt 1: wrong OTP
        wrong1 = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": "000000"})
        self.assertEqual(wrong1.status_code, 400)
        self.assertIn("2 attempt(s) remaining", wrong1.json()["detail"])

        # Attempt 2: wrong OTP
        wrong2 = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": "000000"})
        self.assertEqual(wrong2.status_code, 400)
        self.assertIn("1 attempt(s) remaining", wrong2.json()["detail"])

        # Attempt 3: correct OTP verifies successfully
        verify_res = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": correct_otp})
        self.assertEqual(verify_res.status_code, 200)
        verif_token = verify_res.json()["verification_token"]
        self.assertTrue(len(verif_token) > 20)

        # Replay attempt: using the same OTP again fails immediately
        replay = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": correct_otp})
        self.assertEqual(replay.status_code, 400)
        self.assertIn("No active OTP found", replay.json()["detail"])

    def test_04_mobile_registration_and_returning_login(self):
        """Test full user registration via mobile number, followed by mobile+password login."""
        mobile = f"+9197{uuid.uuid4().int % 100000000:08d}"
        send_res = self.client.post("/api/v1/auth/otp/send", json={"mobile_number": mobile})
        otp = send_res.json()["dev_otp"]

        verify_res = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": otp})
        verif_token = verify_res.json()["verification_token"]

        # 1. Register with verified mobile
        password = "SecurePassword@2026"
        reg_res = self.client.post("/api/v1/auth/register-mobile", json={
            "verification_token": verif_token,
            "name": "Mobile Tester",
            "password": password,
        })
        self.assertEqual(reg_res.status_code, 201)
        token = reg_res.json()["access_token"]

        # Check me
        me = self.client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token}"}).json()
        self.assertEqual(me["mobile_number"], mobile)
        self.assertEqual(me["role"], "user")

        # 2. Returning User Login with Mobile Number and Password
        login_res = self.client.post("/api/v1/auth/login-mobile", json={
            "mobile_number": mobile,
            "password": password,
        })
        self.assertEqual(login_res.status_code, 200)
        new_token = login_res.json()["access_token"]
        self.assertTrue(len(new_token) > 20)

        # Incorrect password fails with 401
        wrong_login = self.client.post("/api/v1/auth/login-mobile", json={
            "mobile_number": mobile,
            "password": "WrongPassword!",
        })
        self.assertEqual(wrong_login.status_code, 401)

    def test_05_session_revocation_and_logout(self):
        """Test that logout invalidates the session and subsequent requests fail."""
        mobile = f"+9196{uuid.uuid4().int % 100000000:08d}"
        send_res = self.client.post("/api/v1/auth/otp/send", json={"mobile_number": mobile})
        otp = send_res.json()["dev_otp"]
        verif_token = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": otp}).json()["verification_token"]

        reg_res = self.client.post("/api/v1/auth/register-mobile", json={
            "verification_token": verif_token,
            "name": "Logout Tester",
            "password": "Password123!",
        })
        token = reg_res.json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}

        # Request works before logout
        res_before = self.client.get("/api/v1/users/me", headers=headers)
        self.assertEqual(res_before.status_code, 200)

        # Perform logout
        logout_res = self.client.post("/api/v1/auth/logout", headers=headers)
        self.assertEqual(logout_res.status_code, 200)

        # Request using revoked token is rejected with 401
        res_after = self.client.get("/api/v1/users/me", headers=headers)
        self.assertEqual(res_after.status_code, 401)
        self.assertIn("revoked", res_after.json()["detail"].lower())

    def test_06_admin_only_health_diagnostics(self):
        """Test that public health ping is safe and system diagnostics are admin-only."""
        # 1. Public ping is open and safe (no diagnostic secrets leaked)
        public_res = self.client.get("/api/v1/health")
        self.assertEqual(public_res.status_code, 200)
        self.assertEqual(public_res.json(), {"status": "ok"})

        # 2. Ordinary user calling admin diagnostics -> 403 Forbidden
        mobile = f"+9195{uuid.uuid4().int % 100000000:08d}"
        send_res = self.client.post("/api/v1/auth/otp/send", json={"mobile_number": mobile})
        otp = send_res.json()["dev_otp"]
        verif_token = self.client.post("/api/v1/auth/otp/verify", json={"mobile_number": mobile, "otp": otp}).json()["verification_token"]
        token = self.client.post("/api/v1/auth/register-mobile", json={
            "verification_token": verif_token,
            "name": "Std User",
            "password": "Password123!",
        }).json()["access_token"]

        user_diag_res = self.client.get("/api/v1/admin/diagnostics", headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(user_diag_res.status_code, 403)

        # 3. Admin user calling admin diagnostics -> 200 OK with full diagnostics
        admin_login = self.client.post("/api/v1/auth/login", json={
            "email": self.settings.admin_1_email,
            "password": self.settings.admin_1_password,
        })
        admin_token = admin_login.json()["access_token"]
        admin_diag_res = self.client.get("/api/v1/admin/diagnostics", headers={"Authorization": f"Bearer {admin_token}"})
        self.assertEqual(admin_diag_res.status_code, 200)
        data = admin_diag_res.json()
        self.assertEqual(data["status"], "ok")
        self.assertIn("diagnostics", data)
        self.assertIn("python_executable", data["diagnostics"])
        self.assertIn("torch", data["diagnostics"])
        self.assertIn("ml_inference", data["diagnostics"])


if __name__ == "__main__":
    unittest.main()
