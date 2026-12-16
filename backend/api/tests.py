import io
import shutil
import tempfile

from django.core.files.uploadedfile import SimpleUploadedFile
from django.core.management import call_command
from django.test import override_settings
from rest_framework.test import APITestCase

from .models import Event, EventGuest, User


def _valid_png_bytes() -> bytes:
    return (
        b"\x89PNG\r\n\x1a\n"
        b"\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x02\x00\x00\x00"
        b"\x90wS\xde\x00\x00\x00\x0cIDATx\x9cc```\x00\x00\x00\x04\x00\x01\xf6\x178U"
        b"\x00\x00\x00\x00IEND\xaeB`\x82"
    )


def _valid_jpeg_bytes() -> bytes:
    return b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00\xff\xd9"


class FlowTest(APITestCase):
    def setUp(self):
        self._media_dir = tempfile.mkdtemp()
        self._media_override = override_settings(MEDIA_ROOT=self._media_dir)
        self._media_override.enable()

    def tearDown(self):
        self._media_override.disable()
        shutil.rmtree(self._media_dir, ignore_errors=True)

    def login_as(self, email):
        self.client.credentials()
        data = self.client.post(
            "/api/login/", {"email": email, "password": "pass123"}
        ).data
        self.client.credentials(HTTP_AUTHORIZATION="Token " + data["token"])

    def test_full_flow(self):
        boss = User.objects.create_user(
            username="boss", email="boss@x.com", password="pass123", role="manager"
        )
        for email in ["org@x.com", "a@x.com", "b@x.com"]:
            r = self.client.post(
                "/api/signup/",
                {"name": "N", "email": email, "password": "pass123"},
            )
            self.assertEqual((r.status_code, r.data["role"]), (201, "user"))

        self.login_as("boss@x.com")
        self.assertEqual(len(self.client.get("/api/users/").data), 4)
        self.assertEqual(len(self.client.get("/api/users/?q=org").data), 1)
        self.assertEqual(len(self.client.get("/api/users/?role=user").data), 3)
        # Manager cannot change their own role
        self.assertEqual(
            self.client.patch(
                f"/api/users/{boss.id}/role/", {"role": "user"}
            ).status_code,
            400,
        )

        org = User.objects.get(email="org@x.com")
        r = self.client.patch(
            f"/api/users/{org.id}/role/", {"role": "organizer"}
        )
        self.assertEqual(r.status_code, 200)

        # Non-manager cannot change roles
        self.login_as("a@x.com")
        self.assertEqual(
            self.client.patch(
                f"/api/users/{org.id}/role/", {"role": "user"}
            ).status_code,
            403,
        )

        self.login_as("org@x.com")
        event = {
            "title": "T",
            "details": "D",
            "place": "P",
            "date": "2027-01-01",
            "time": "10:00",
            "capacity": 1,
        }
        res_create = self.client.post("/api/events/", event)
        self.assertEqual(res_create.status_code, 201)
        self.assertNotIn("price", res_create.data)
        url = f"/api/events/{res_create.data['id']}/"

        self.login_as("a@x.com")
        self.assertEqual(
            self.client.get("/api/events/").data[0]["available_seats"], 1
        )
        self.assertEqual(self.client.delete(url).status_code, 403)
        self.assertEqual(self.client.post(url + "book/").status_code, 201)
        self.assertTrue(
            self.client.get("/api/events/").data[0]["booked_by_me"]
        )
        self.assertEqual(self.client.post(url + "book/").status_code, 400)

        self.login_as("b@x.com")
        self.assertEqual(self.client.post(url + "book/").status_code, 400)
        self.assertEqual(self.client.delete(url + "book/").status_code, 404)

        self.login_as("a@x.com")
        self.assertEqual(self.client.delete(url + "book/").status_code, 204)

        self.login_as("org@x.com")
        self.assertEqual(self.client.get(url + "bookings/").data, [])
        self.assertEqual(
            self.client.patch(url, {"title": "New"}).status_code, 200
        )
        self.assertEqual(self.client.delete(url).status_code, 204)

    def test_cors_headers_and_preflight(self):
        preflight = self.client.options(
            "/api/login/",
            HTTP_ORIGIN="http://localhost:5000",
            HTTP_ACCESS_CONTROL_REQUEST_METHOD="POST",
            HTTP_ACCESS_CONTROL_REQUEST_HEADERS="content-type,authorization",
        )
        self.assertEqual(preflight.status_code, 200)
        self.assertEqual(preflight["Access-Control-Allow-Origin"], "*")
        self.assertIn(
            "Authorization", preflight["Access-Control-Allow-Headers"]
        )

    def test_image_upload_validation_replacement_and_cleanup(self):
        User.objects.create_user(
            username="org@x.com",
            email="org@x.com",
            password="pass123",
            name="Org",
            role="organizer",
        )
        self.login_as("org@x.com")

        bad_file = SimpleUploadedFile(
            "fake.jpg", b"not-an-image-at-all", content_type="image/jpeg"
        )
        bad_res = self.client.post(
            "/api/events/",
            {
                "title": "Bad Img",
                "details": "D",
                "place": "P",
                "date": "2027-02-01",
                "time": "12:00",
                "capacity": 10,
                "image": bad_file,
            },
            format="multipart",
        )
        self.assertEqual(bad_res.status_code, 400)

        png_file = SimpleUploadedFile(
            "cover.png", _valid_png_bytes(), content_type="image/png"
        )
        create_res = self.client.post(
            "/api/events/",
            {
                "title": "Photo Event",
                "details": "D",
                "place": "Cairo",
                "address": "12 Tahrir Sq",
                "latitude": "30.0444",
                "longitude": "31.2357",
                "category": "Tech & Design",
                "date": "2027-02-01",
                "time": "12:00",
                "capacity": 10,
                "image": png_file,
            },
            format="multipart",
        )
        self.assertEqual(create_res.status_code, 201)
        event_id = create_res.data["id"]
        first_url = create_res.data["image_url"]
        self.assertIn("/media/event_covers/", first_url)
        self.assertNotIn(self._media_dir, first_url)

        event_obj = Event.objects.get(id=event_id)
        first_name = event_obj.image.name
        self.assertTrue(event_obj.image.storage.exists(first_name))

        jpg_file = SimpleUploadedFile(
            "replacement.jpg", _valid_jpeg_bytes(), content_type="image/jpeg"
        )
        patch_res = self.client.patch(
            f"/api/events/{event_id}/",
            {"image": jpg_file},
            format="multipart",
        )
        self.assertEqual(patch_res.status_code, 200)
        event_obj.refresh_from_db()
        second_name = event_obj.image.name
        self.assertNotEqual(first_name, second_name)
        self.assertFalse(event_obj.image.storage.exists(first_name))
        self.assertTrue(event_obj.image.storage.exists(second_name))

        del_res = self.client.delete(f"/api/events/{event_id}/")
        self.assertEqual(del_res.status_code, 204)
        self.assertFalse(event_obj.image.storage.exists(second_name))

    def test_guests_crud_and_permissions(self):
        org = User.objects.create_user(
            username="org@x.com",
            email="org@x.com",
            password="pass123",
            name="Org",
            role="organizer",
        )
        User.objects.create_user(
            username="u1@x.com",
            email="u1@x.com",
            password="pass123",
            name="Attendee",
            role="user",
        )
        event = Event.objects.create(
            title="Keynote Summit",
            details="D",
            place="Cairo",
            date="2027-02-01",
            time="14:00",
            capacity=20,
            created_by=org,
        )

        # User cannot add a guest
        self.login_as("u1@x.com")
        self.assertEqual(
            self.client.post(
                f"/api/events/{event.id}/guests/",
                {"name": "Unauthorized Guest", "title": "Speaker"},
            ).status_code,
            403,
        )

        # Organizer adds, edits, and deletes a guest with photo
        self.login_as("org@x.com")
        photo = SimpleUploadedFile(
            "speaker.png", _valid_png_bytes(), content_type="image/png"
        )
        g_res = self.client.post(
            f"/api/events/{event.id}/guests/",
            {
                "name": "Dr. Salma Nabil",
                "title": "Keynote Speaker",
                "bio": "Healthcare speaker",
                "photo": photo,
            },
            format="multipart",
        )
        self.assertEqual(g_res.status_code, 201)
        guest_id = g_res.data["id"]
        self.assertIn("/media/guest_photos/", g_res.data["photo_url"])

        # Visible to authenticated user on event detail and guests endpoint
        self.login_as("u1@x.com")
        detail = self.client.get(f"/api/events/{event.id}/")
        self.assertEqual(len(detail.data["guests"]), 1)
        self.assertEqual(detail.data["guests"][0]["name"], "Dr. Salma Nabil")

        # Organizer edits and deletes guest, verifying photo cleanup
        self.login_as("org@x.com")
        guest_obj = EventGuest.objects.get(id=guest_id)
        photo_name = guest_obj.photo.name
        edit_res = self.client.patch(
            f"/api/events/{event.id}/guests/{guest_id}/",
            {"title": "Lead Keynote Speaker"},
        )
        self.assertEqual(edit_res.status_code, 200)
        self.assertEqual(edit_res.data["title"], "Lead Keynote Speaker")

        self.assertEqual(
            self.client.delete(
                f"/api/events/{event.id}/guests/{guest_id}/"
            ).status_code,
            204,
        )
        self.assertFalse(guest_obj.photo.storage.exists(photo_name))

    def test_persistent_favorites_and_server_search(self):
        org = User.objects.create_user(
            username="org@x.com",
            email="org@x.com",
            password="pass123",
            name="Org",
            role="organizer",
        )
        User.objects.create_user(
            username="u1@x.com",
            email="u1@x.com",
            password="pass123",
            name="U1",
            role="user",
        )
        User.objects.create_user(
            username="u2@x.com",
            email="u2@x.com",
            password="pass123",
            name="U2",
            role="user",
        )
        e1 = Event.objects.create(
            title="Flutter Architecture Workshop",
            details="Deep dive into state management",
            place="Cairo Tech Hub",
            address="Downtown Cairo",
            category="Tech & Design",
            date="2027-02-01",
            time="10:00",
            capacity=30,
            created_by=org,
        )
        Event.objects.create(
            title="Desert Stargazing Night",
            details="Telescope astronomy evening",
            place="Faiyum Oasis",
            address="Wadi El Rayan",
            category="Tourism",
            date="2027-02-05",
            time="20:00",
            capacity=20,
            created_by=org,
        )

        # User 1 favorites e1 twice (no duplicate created)
        self.login_as("u1@x.com")
        self.assertEqual(
            self.client.post(f"/api/events/{e1.id}/favorite/").status_code, 201
        )
        self.assertEqual(
            self.client.post(f"/api/events/{e1.id}/favorite/").status_code, 200
        )
        favs = self.client.get("/api/favorites/").data
        self.assertEqual(len(favs), 1)
        self.assertTrue(favs[0]["is_favorited"])

        # Re-login / separate session still has the favorite
        self.login_as("u1@x.com")
        self.assertEqual(len(self.client.get("/api/favorites/").data), 1)

        # User 2 has zero favorites
        self.login_as("u2@x.com")
        self.assertEqual(len(self.client.get("/api/favorites/").data), 0)

        # Server-side search matches title, details, location, and category case-insensitively
        self.assertEqual(
            len(self.client.get("/api/events/?q=flutter").data), 1
        )
        self.assertEqual(
            len(self.client.get("/api/events/?q=astronomy").data), 1
        )
        self.assertEqual(
            len(self.client.get("/api/events/?q=downtown").data), 1
        )
        self.assertEqual(
            len(self.client.get("/api/events/?category=Tourism").data), 1
        )

        # User 1 removes favorite
        self.login_as("u1@x.com")
        self.assertEqual(
            self.client.delete(f"/api/events/{e1.id}/favorite/").status_code,
            204,
        )
        self.assertEqual(len(self.client.get("/api/favorites/").data), 0)

    def test_seed_events_is_idempotent_and_preserves_organizer_events(self):
        org = User.objects.create_user(
            username="org@x.com",
            email="org@x.com",
            password="pass123",
            name="Org",
            role="organizer",
        )
        Event.objects.create(
            title="Custom Organizer Event",
            details="Real organizer event",
            place="Alexandria",
            date="2027-03-01",
            time="18:00",
            capacity=50,
            created_by=org,
            is_demo=False,
        )

        out1 = io.StringIO()
        call_command("seed_events", stdout=out1)
        count_after_first = Event.objects.filter(is_demo=True).count()
        self.assertGreaterEqual(count_after_first, 10)
        self.assertGreaterEqual(
            EventGuest.objects.filter(is_sample=True).count(), 10
        )
        self.assertTrue(
            Event.objects.filter(
                title="Custom Organizer Event", is_demo=False
            ).exists()
        )

        out2 = io.StringIO()
        call_command("seed_events", stdout=out2)
        self.assertEqual(
            Event.objects.filter(is_demo=True).count(), count_after_first
        )
        self.assertIn("0 created", out2.getvalue())
