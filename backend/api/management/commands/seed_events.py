from datetime import date, time
from decimal import Decimal
from pathlib import Path

from django.core.files import File
from django.core.management.base import BaseCommand
from django.db import transaction

from api.models import Booking, Event, EventGuest, User


DEMO_EVENTS = [
    {
        "title": "CARERHA Women Health & Wellness Summit",
        "details": "Flagship CARERHA summit uniting physicians, wellness coaches, and community leaders for live panels, preventive care workshops, and interactive Q&A sessions.",
        "place": "Cairo International Convention Center",
        "address": "El-Nasr Rd, Nasr City, Cairo, Egypt",
        "latitude": 30.0686,
        "longitude": 31.3095,
        "category": "Health & Wellness",
        "date": date(2026, 12, 22),
        "time": time(10, 0),
        "capacity": 240,
        "image_file": "carerha_summit.jpg",
        "guests": [
            {
                "name": "Dr. Salma Nabil",
                "title": "Preventive Care Specialist (Sample Guest)",
                "bio": "Leads community health outreach and interactive maternal wellness workshops.",
                "photo_file": "carerha_summit.jpg",
            },
            {
                "name": "Laila El-Masry",
                "title": "Nutrition & Lifestyle Coach (Sample Guest)",
                "bio": "Focuses on practical daily habits and holistic recovery programs.",
                "photo_file": "event_09_ux.jpg",
            },
        ],
    },
    {
        "title": "Skyline Acoustic & Electronic Showcase",
        "details": "An open-air live showcase featuring synchronized stage lighting, live acoustic arrangements, and collaborative performances under the night sky.",
        "place": "Madison Square Garden",
        "address": "4 Pennsylvania Plaza, New York, NY 10001, USA",
        "latitude": 40.7505,
        "longitude": -73.9934,
        "category": "Live shows",
        "date": date(2026, 12, 24),
        "time": time(20, 30),
        "capacity": 1500,
        "image_file": "event_01_concert.jpg",
        "guests": [
            {
                "name": "Aria Vance",
                "title": "Vocalist & Stage Director (Sample Guest)",
                "bio": "Curates live spatial sound sets and visual stage choreography.",
                "photo_file": "event_01_concert.jpg",
            },
        ],
    },
    {
        "title": "Gala Night of Electronic & DJ Sets",
        "details": "Community music night featuring back-to-back vinyl DJ sets, spatial audio workshops, and visual lighting showcases.",
        "place": "The Echo Club",
        "address": "1822 Sunset Blvd, Los Angeles, CA 90026, USA",
        "latitude": 34.0777,
        "longitude": -118.2606,
        "category": "Live shows",
        "date": date(2026, 12, 26),
        "time": time(22, 0),
        "capacity": 320,
        "image_file": "event_02_dj.jpg",
        "guests": [
            {
                "name": "Mira Kouri",
                "title": "Electronic Producer & DJ (Sample Guest)",
                "bio": "Demonstrates live analog synth layering and vinyl mixing techniques.",
                "photo_file": "event_02_dj.jpg",
            },
        ],
    },
    {
        "title": "Alpine Indie Film Screening",
        "details": "Open-air mountain premiere featuring three independent short films followed by a fireside Q&A with visiting filmmakers.",
        "place": "Egyptian Theatre",
        "address": "328 Main St, Park City, UT 84060, USA",
        "latitude": 40.6442,
        "longitude": -111.4956,
        "category": "Film & Arts",
        "date": date(2026, 12, 28),
        "time": time(19, 0),
        "capacity": 280,
        "image_file": "event_03_film.jpg",
        "guests": [
            {
                "name": "Jonas Lindqvist",
                "title": "Independent Filmmaker (Sample Guest)",
                "bio": "Discusses low-light cinematography and documentary storytelling.",
                "photo_file": "event_03_film.jpg",
            },
        ],
    },
    {
        "title": "Redsketch Academy Color Grading Lab",
        "details": "Hands-on cinema color grading, rhythm cutting, and sound-design workshop led by post-production directors.",
        "place": "Redsketch Media Studio",
        "address": "Calle de Colon 42, 46004 Valencia, Spain",
        "latitude": 39.4699,
        "longitude": -0.3763,
        "category": "Workshops",
        "date": date(2026, 12, 30),
        "time": time(9, 0),
        "capacity": 60,
        "image_file": "event_04_editing.jpg",
        "guests": [
            {
                "name": "Mateo Navarro",
                "title": "Senior Colorist (Sample Guest)",
                "bio": "Guides attendees through ACES color pipelines and look development.",
                "photo_file": "event_04_editing.jpg",
            },
        ],
    },
    {
        "title": "The Drawing Academy Portrait Studio",
        "details": "Intensive figure and portrait painting session exploring dramatic studio lighting, layered brushwork, and expressive color mixing.",
        "place": "Valencia Arts Quarter",
        "address": "Calle del Museo 2, 46003 Valencia, Spain",
        "latitude": 39.4796,
        "longitude": -0.3788,
        "category": "Film & Arts",
        "date": date(2027, 1, 2),
        "time": time(11, 0),
        "capacity": 40,
        "image_file": "event_05_painting.jpg",
        "guests": [
            {
                "name": "Elena Serrano",
                "title": "Fine Arts Instructor (Sample Guest)",
                "bio": "Specializes in expressive portraiture and directional studio lighting.",
                "photo_file": "event_05_painting.jpg",
            },
        ],
    },
    {
        "title": "Kyoto Lantern Heritage Night Walk",
        "details": "Guided evening photography and heritage walk through glowing paper-lantern alleys and historic tea house lanes.",
        "place": "Gion Hanamikoji",
        "address": "Gionmachi Minamigawa, Higashiyama Ward, Kyoto, Japan",
        "latitude": 35.0037,
        "longitude": 135.7756,
        "category": "Tourism",
        "date": date(2027, 1, 5),
        "time": time(20, 0),
        "capacity": 35,
        "image_file": "event_06_lantern.jpg",
        "guests": [
            {
                "name": "Kenji Takahashi",
                "title": "Cultural Historian & Photographer (Sample Guest)",
                "bio": "Shares local architectural history and night street photography tips.",
                "photo_file": "event_06_lantern.jpg",
            },
        ],
    },
    {
        "title": "Sahara Milky Way Stargazing Camp",
        "details": "Overnight desert expedition with computerized deep-sky telescopes, astrophotography coaching, and evening astronomy talks.",
        "place": "Wadi El Rayan Dark Sky Camp",
        "address": "Wadi El Rayan Protected Area, Faiyum, Egypt",
        "latitude": 29.2055,
        "longitude": 30.3917,
        "category": "Tourism",
        "date": date(2027, 1, 8),
        "time": time(21, 0),
        "capacity": 45,
        "image_file": "event_07_stargazing.jpg",
        "guests": [
            {
                "name": "Karim Zaki",
                "title": "Astrophotography Guide (Sample Guest)",
                "bio": "Walks guests through deep-sky telescope alignment and night exposures.",
                "photo_file": "event_07_stargazing.jpg",
            },
        ],
    },
    {
        "title": "AI & Mobile Builders Summit",
        "details": "Full-day engineering summit covering on-device inference, resilient Flutter architectures, and distributed backends.",
        "place": "Pier 27 Pavilion",
        "address": "The Embarcadero, San Francisco, CA 94111, USA",
        "latitude": 37.8065,
        "longitude": -122.4017,
        "category": "Tech & Design",
        "date": date(2027, 1, 12),
        "time": time(9, 30),
        "capacity": 600,
        "image_file": "event_08_tech.jpg",
        "guests": [
            {
                "name": "Nora Al-Mansoor",
                "title": "Principal Mobile Architect (Sample Guest)",
                "bio": "Presents clean state management and offline-tolerant Flutter sync.",
                "photo_file": "event_08_tech.jpg",
            },
            {
                "name": "Devon Brooks",
                "title": "Systems Engineer (Sample Guest)",
                "bio": "Covers scalable API design and media storage architectures.",
                "photo_file": "event_09_ux.jpg",
            },
        ],
    },
    {
        "title": "UX Motion & Prototyping Jam",
        "details": "Collaborative design sprint where product designers and engineers craft micro-interactions and interactive prototypes in teams.",
        "place": "Kreuzberg Design Loft",
        "address": "Oranienstrasse 185, 10999 Berlin, Germany",
        "latitude": 52.5006,
        "longitude": 13.4216,
        "category": "Tech & Design",
        "date": date(2027, 1, 15),
        "time": time(14, 0),
        "capacity": 80,
        "image_file": "event_09_ux.jpg",
        "guests": [
            {
                "name": "Hanna Weber",
                "title": "Design Systems Lead (Sample Guest)",
                "bio": "Facilitates hands-on prototyping critiques and motion timing labs.",
                "photo_file": "event_09_ux.jpg",
            },
        ],
    },
    {
        "title": "Gala Night of Hilarious Comedy",
        "details": "Five headlining stand-up comedians bring sharp storytelling and unscripted crowd work to an intimate theater stage.",
        "place": "Comedy Cellar Stage",
        "address": "117 MacDougal St, New York, NY 10012, USA",
        "latitude": 40.7303,
        "longitude": -74.0006,
        "category": "Live shows",
        "date": date(2027, 1, 18),
        "time": time(21, 30),
        "capacity": 220,
        "image_file": "event_10_comedy.jpg",
        "guests": [
            {
                "name": "Samir Adel",
                "title": "Headlining Comedian (Sample Guest)",
                "bio": "Hosts the evening lineup with observational comedy and improv.",
                "photo_file": "event_10_comedy.jpg",
            },
        ],
    },
    {
        "title": "Skyline Chef Table Tasting",
        "details": "Seven-course seasonal tasting menu plated live on an open rooftop terrace overlooking the illuminated skyline.",
        "place": "West Loop Rooftop Terrace",
        "address": "845 W Fulton Market, Chicago, IL 60607, USA",
        "latitude": 41.8868,
        "longitude": -87.6489,
        "category": "Food & Nightlife",
        "date": date(2027, 1, 21),
        "time": time(19, 30),
        "capacity": 50,
        "image_file": "event_11_rooftop.jpg",
        "guests": [
            {
                "name": "Chef Rami Khoury",
                "title": "Executive Culinary Director (Sample Guest)",
                "bio": "Prepares live seasonal plates and shares local sourcing stories.",
                "photo_file": "event_11_rooftop.jpg",
            },
        ],
    },
    {
        "title": "Acoustic Courtyard Jazz Sessions",
        "details": "Candlelit brass quartet performing modern standards and original improvisations in a historic brick courtyard.",
        "place": "Preservation Courtyard",
        "address": "726 St Peter St, New Orleans, LA 70116, USA",
        "latitude": 29.9584,
        "longitude": -90.0653,
        "category": "Live shows",
        "date": date(2027, 1, 24),
        "time": time(18, 30),
        "capacity": 140,
        "image_file": "event_12_jazz.jpg",
        "guests": [
            {
                "name": "Marcus Bell",
                "title": "Tenor Saxophonist (Sample Guest)",
                "bio": "Leads the quartet through modern jazz arrangements.",
                "photo_file": "event_12_jazz.jpg",
            },
        ],
    },
]

DEMO_PARTICIPANTS = [
    ("nadia.hassan@example.com", "Nadia Hassan"),
    ("omar.farouk@example.com", "Omar Farouk"),
    ("maya.lin@example.com", "Maya Lin"),
    ("liam.carter@example.com", "Liam Carter"),
]


class Command(BaseCommand):
    help = "Idempotently seed demonstration events, sample guests/speakers, cover images, and sample bookings."

    @transaction.atomic
    def handle(self, *args, **options):
        assets_dir = Path(__file__).resolve().parents[2] / "seed_assets"
        if not assets_dir.exists():
            self.stderr.write(self.style.ERROR(f"Missing seed_assets at {assets_dir}"))
            return

        organizers = list(User.objects.filter(role="organizer").order_by("id"))
        if not organizers:
            org, _ = User.objects.get_or_create(
                email="org@x.com",
                defaults={
                    "username": "org@x.com",
                    "name": "Demo Organizer",
                    "role": "organizer",
                },
            )
            if not org.has_usable_password():
                org.set_password("pass123")
                org.save()
            organizers = [org]

        participant_users = list(User.objects.filter(role="user").order_by("id"))
        for email, full_name in DEMO_PARTICIPANTS:
            user, created = User.objects.get_or_create(
                email=email,
                defaults={
                    "username": email,
                    "name": full_name,
                    "role": "user",
                },
            )
            if created:
                user.set_password("DemoPass123!")
                user.save()
            if user not in participant_users:
                participant_users.append(user)

        created_count = 0
        updated_count = 0
        bookings_created = 0
        guests_created = 0

        for idx, spec in enumerate(DEMO_EVENTS):
            organizer = organizers[idx % len(organizers)]
            defaults = {
                "details": spec["details"],
                "place": spec["place"],
                "address": spec["address"],
                "latitude": spec["latitude"],
                "longitude": spec["longitude"],
                "category": spec["category"],
                "price": Decimal("0.00"),
                "date": spec["date"],
                "time": spec["time"],
                "capacity": spec["capacity"],
                "created_by": organizer,
                "is_demo": True,
            }

            event, created = Event.objects.update_or_create(
                title=spec["title"],
                is_demo=True,
                defaults=defaults,
            )
            if created:
                created_count += 1
            else:
                updated_count += 1

            image_path = assets_dir / spec["image_file"]
            target_rel = f"event_covers/{spec['image_file']}"
            if image_path.exists() and (not event.image or not event.image.storage.exists(event.image.name)):
                with image_path.open("rb") as fh:
                    event.image.save(spec["image_file"], File(fh), save=True)
            elif event.image and event.image.name != target_rel and image_path.exists():
                with image_path.open("rb") as fh:
                    event.image.save(spec["image_file"], File(fh), save=True)

            # Idempotently seed sample speakers/guests for this event.
            for g_spec in spec.get("guests", []):
                guest, g_created = EventGuest.objects.update_or_create(
                    event=event,
                    name=g_spec["name"],
                    is_sample=True,
                    defaults={
                        "title": g_spec["title"],
                        "bio": g_spec["bio"],
                    },
                )
                if g_created:
                    guests_created += 1
                g_photo_path = assets_dir / g_spec["photo_file"]
                if g_photo_path.exists() and (not guest.photo or not guest.photo.storage.exists(guest.photo.name)):
                    with g_photo_path.open("rb") as fh:
                        guest.photo.save(
                            f"guest_{g_spec['photo_file']}", File(fh), save=True
                        )

            # Seed deterministic bookings up to capacity.
            if participant_users:
                num_to_book = min(len(participant_users), 2 + (idx % 3), event.capacity)
                for p_idx in range(num_to_book):
                    participant = participant_users[(idx + p_idx) % len(participant_users)]
                    _, b_created = Booking.objects.get_or_create(
                        user=participant,
                        event=event,
                    )
                    if b_created:
                        bookings_created += 1

        self.stdout.write(
            self.style.SUCCESS(
                f"Seed complete: {created_count} created, {updated_count} updated, "
                f"{guests_created} new sample guests, {bookings_created} new bookings."
            )
        )
