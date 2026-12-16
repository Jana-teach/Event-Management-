# Event Booking API
Django + DRF + SQLite. Roles: manager, organizer, user.
Any organizer can manage all events and event guests/speakers.

## Run (inside backend/)
    pip install -r requirements.txt
    python manage.py makemigrations api
    python manage.py migrate
    python manage.py seed_events
    python manage.py test api
    python manage.py createsuperuser
    python manage.py shell -c "from api.models import User; User.objects.filter(is_superuser=True).update(role='manager')"
    python manage.py runserver 0.0.0.0:8000

## Storage & Production Deployment Notes
- Event cover images (`media/event_covers/`) and guest photos (`media/guest_photos/`) are stored on disk under `MEDIA_ROOT` and served at `MEDIA_URL` (`/media/`).
- Image uploads are validated for file size (<= 5 MB), extension, and actual JPEG/PNG/WebP magic bytes; binaries are **not** stored in SQLite.
- **Deployment requirement:** Local `MEDIA_ROOT` disk storage requires a persistent volume in production (or an external object store such as S3/GCS via `django-storages`). Ephemeral container filesystems will lose uploaded media across redeployments.

## API (prefix /api/)
Send `Authorization: Token <token>` except on signup/login.

| Method + URL | Who | Body / Query | Status |
|---|---|---|---|
| POST signup/ | anyone | name, email, password | [Tested] |
| POST login/ | anyone | email, password | [Tested] |
| GET users/ | manager | optional `?q=`, `?role=` | [Tested] |
| PATCH users/<id>/role/ | manager | role (`user` or `organizer`, cannot alter self or managers) | [Tested] |
| GET events/ | logged in | optional `?q=`, `?category=`, `?available=true` | [Tested] |
| POST events/ | organizer | JSON or multipart (`title, details, place, date, time, capacity, address?, latitude?, longitude?, category?, image?`) | [Tested] |
| GET, PATCH, DELETE events/<id>/ | logged in (GET) / organizer (PATCH, DELETE) | any event field / multipart `image` / `clear_image` | [Tested] |
| GET, POST events/<id>/guests/ | logged in (GET) / organizer (POST) | `name, title?, bio?, photo?` (JSON or multipart) | [Tested] |
| PATCH, DELETE events/<id>/guests/<guest_id>/ | organizer | `name?, title?, bio?, photo?, clear_photo?` | [Tested] |
| GET favorites/ | logged in | returns authenticated user's favorited events | [Tested] |
| POST, DELETE events/<id>/favorite/ | logged in | idempotent favorite toggle | [Tested] |
| GET events/<id>/bookings/ | organizer | | [Tested] |
| POST, DELETE events/<id>/book/ | user | | [Tested] |
