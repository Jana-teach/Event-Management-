from django.core.exceptions import ValidationError
from django.core.validators import validate_email
from django.db import transaction
from django.db.models import Count, F, Q
from django.shortcuts import get_object_or_404
from rest_framework.authtoken.models import Token
from rest_framework.decorators import (
    api_view,
    authentication_classes,
    parser_classes,
    permission_classes,
)
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response

from .models import Booking, Event, EventGuest, Favorite, User
from .serializers import EventGuestSerializer, EventSerializer, UserSerializer
from .validators import cleanup_unreferenced_event_image, cleanup_unreferenced_image


def _can_manage_event(user, event):
    if user.role == "manager":
        return True
    if user.role == "organizer" and event.created_by_id == user.id:
        return True
    return False


def _can_view_event(user, event):
    if user.role in ("manager", "user"):
        return True
    if user.role == "organizer" and event.created_by_id == user.id:
        return True
    return False


def error(message, status=400):
    return Response({"error": message}, status=status)


@api_view(["POST"])
@authentication_classes([])
@permission_classes([])
def signup(request):
    name = str(request.data.get("name", "")).strip()
    email = str(request.data.get("email", "")).strip().lower()
    password = str(request.data.get("password", ""))
    if not name or not email or not password:
        return error("name, email and password are required")
    if len(name) > 100 or len(email) > 150:
        return error("name or email too long")
    try:
        validate_email(email)
    except ValidationError:
        return error("Invalid email")
    if User.objects.filter(email__iexact=email).exists():
        return error("Email already used")
    user = User.objects.create_user(
        username=email, email=email, password=password, name=name
    )
    return Response(UserSerializer(user).data, status=201)


@api_view(["POST"])
@authentication_classes([])
@permission_classes([])
def login(request):
    email = str(request.data.get("email", "")).strip()
    user = User.objects.filter(email__iexact=email).first()
    if not user or not user.check_password(str(request.data.get("password", ""))):
        return error("Wrong email or password")
    token, _ = Token.objects.get_or_create(user=user)
    return Response(
        {
            "id": user.id,
            "token": token.key,
            "role": user.role,
            "name": user.name,
        }
    )


@api_view(["GET"])
def me(request):
    return Response(UserSerializer(request.user).data)


@api_view(["GET"])
def users(request):
    if request.user.role != "manager":
        return error("Not allowed", 403)
    qs = User.objects.all().order_by("id")
    query = str(request.query_params.get("q", "")).strip()
    role_filter = str(request.query_params.get("role", "")).strip().lower()
    if query:
        qs = qs.filter(Q(name__icontains=query) | Q(email__icontains=query))
    if role_filter == "participant":
        role_filter = "user"
    if role_filter in ("manager", "organizer", "user"):
        qs = qs.filter(role=role_filter)
    return Response(UserSerializer(qs, many=True).data)


@api_view(["PATCH"])
def change_role(request, user_id):
    if request.user.role != "manager":
        return error("Not allowed", 403)
    user = get_object_or_404(User, id=user_id)
    if user.id == request.user.id:
        return error("Cannot change your own role", 400)
    role = request.data.get("role")
    if user.role == "manager" or role not in ["user", "organizer"]:
        return error("Only user <-> organizer")
    user.role = role
    user.save()
    return Response(UserSerializer(user).data)


@api_view(["GET", "POST"])
@parser_classes([JSONParser, MultiPartParser, FormParser])
def events(request):
    if request.method == "GET":
        qs = (
            Event.objects.select_related("created_by")
            .prefetch_related("guests")
            .all()
            .order_by("date", "time", "id")
        )
        if request.user.role == "organizer":
            qs = qs.filter(created_by=request.user)
        query = str(request.query_params.get("q", "")).strip()
        category = str(request.query_params.get("category", "")).strip()
        available_only = (
            str(request.query_params.get("available", "")).strip().lower()
            == "true"
        )
        booked_only = (
            str(request.query_params.get("booked", "")).strip().lower()
            == "true"
        )

        if query:
            qs = qs.filter(
                Q(title__icontains=query)
                | Q(details__icontains=query)
                | Q(category__icontains=query)
                | Q(place__icontains=query)
                | Q(address__icontains=query)
            )
        if category and category.lower() != "all":
            qs = qs.filter(category__iexact=category)
        if available_only:
            qs = qs.annotate(_booked=Count("booking")).filter(
                _booked__lt=F("capacity")
            )
        if booked_only:
            qs = qs.filter(booking__user=request.user).distinct()

        return Response(
            EventSerializer(qs, many=True, context={"request": request}).data
        )

    if request.user.role != "organizer":
        return error("Not allowed", 403)
    serializer = EventSerializer(data=request.data, context={"request": request})
    serializer.is_valid(raise_exception=True)
    serializer.save(created_by=request.user)
    return Response(serializer.data, status=201)


@api_view(["GET", "PATCH", "DELETE"])
@parser_classes([JSONParser, MultiPartParser, FormParser])
def event_detail(request, event_id):
    event = get_object_or_404(
        Event.objects.select_related("created_by").prefetch_related("guests"),
        id=event_id,
    )
    if request.method == "GET":
        if not _can_view_event(request.user, event):
            return error("Not allowed", 403)
        return Response(
            EventSerializer(event, context={"request": request}).data
        )
    if not _can_manage_event(request.user, event):
        return error("Not allowed", 403)
    if request.method == "DELETE":
        old_name = event.image.name if event.image else ""
        old_storage = event.image.storage if event.image else None
        guest_photos = [
            (g.id, g.photo.name, g.photo.storage)
            for g in event.guests.all()
            if g.photo
        ]
        deleted_id = event.id
        event.delete()
        if old_name and old_storage is not None:
            cleanup_unreferenced_event_image(
                old_storage, old_name, exclude_event_id=deleted_id
            )
        for gid, gname, gstorage in guest_photos:
            cleanup_unreferenced_image(
                EventGuest, "photo", gstorage, gname, exclude_id=gid
            )
        return Response(status=204)

    old_name = event.image.name if event.image else ""
    old_storage = event.image.storage if event.image else None
    serializer = EventSerializer(
        event, data=request.data, partial=True, context={"request": request}
    )
    serializer.is_valid(raise_exception=True)
    updated_event = serializer.save()
    new_name = updated_event.image.name if updated_event.image else ""
    if old_name and old_name != new_name and old_storage is not None:
        cleanup_unreferenced_event_image(
            old_storage, old_name, exclude_event_id=updated_event.id
        )
    return Response(serializer.data)


@api_view(["GET", "POST"])
@parser_classes([JSONParser, MultiPartParser, FormParser])
def event_guests(request, event_id):
    event = get_object_or_404(Event, id=event_id)
    if request.method == "GET":
        if not _can_view_event(request.user, event):
            return error("Not allowed", 403)
        guests = event.guests.all().order_by("id")
        return Response(
            EventGuestSerializer(
                guests, many=True, context={"request": request}
            ).data
        )
    if not _can_manage_event(request.user, event):
        return error("Not allowed", 403)
    serializer = EventGuestSerializer(
        data=request.data, context={"request": request}
    )
    serializer.is_valid(raise_exception=True)
    serializer.save(event=event)
    return Response(serializer.data, status=201)


@api_view(["PATCH", "DELETE"])
@parser_classes([JSONParser, MultiPartParser, FormParser])
def event_guest_detail(request, event_id, guest_id):
    guest = get_object_or_404(
        EventGuest.objects.select_related("event"),
        id=guest_id,
        event_id=event_id,
    )
    if not _can_manage_event(request.user, guest.event):
        return error("Not allowed", 403)
    if request.method == "DELETE":
        old_name = guest.photo.name if guest.photo else ""
        old_storage = guest.photo.storage if guest.photo else None
        gid = guest.id
        guest.delete()
        if old_name and old_storage is not None:
            cleanup_unreferenced_image(
                EventGuest, "photo", old_storage, old_name, exclude_id=gid
            )
        return Response(status=204)

    old_name = guest.photo.name if guest.photo else ""
    old_storage = guest.photo.storage if guest.photo else None
    serializer = EventGuestSerializer(
        guest, data=request.data, partial=True, context={"request": request}
    )
    serializer.is_valid(raise_exception=True)
    updated_guest = serializer.save()
    new_name = updated_guest.photo.name if updated_guest.photo else ""
    if old_name and old_name != new_name and old_storage is not None:
        cleanup_unreferenced_image(
            EventGuest, "photo", old_storage, old_name, exclude_id=updated_guest.id
        )
    return Response(serializer.data)


@api_view(["GET"])
def favorites(request):
    qs = (
        Event.objects.filter(favorited_by__user=request.user)
        .select_related("created_by")
        .prefetch_related("guests")
        .order_by("date", "time", "id")
    )
    if request.user.role == "organizer":
        qs = qs.filter(created_by=request.user)
    return Response(
        EventSerializer(qs, many=True, context={"request": request}).data
    )


@api_view(["POST", "DELETE"])
def toggle_favorite(request, event_id):
    event = get_object_or_404(Event, id=event_id)
    if not _can_view_event(request.user, event):
        return error("Not allowed", 403)
    if request.method == "DELETE":
        Favorite.objects.filter(user=request.user, event=event).delete()
        return Response(status=204)
    _, created = Favorite.objects.get_or_create(user=request.user, event=event)
    return Response(
        {"is_favorited": True, "event_id": event.id},
        status=201 if created else 200,
    )


@api_view(["GET"])
def event_bookings(request, event_id):
    event = get_object_or_404(Event, id=event_id)
    if not _can_manage_event(request.user, event):
        return error("Not allowed", 403)
    booked = User.objects.filter(booking__event=event).order_by("id")
    return Response(UserSerializer(booked, many=True).data)


@api_view(["POST", "DELETE"])
def book(request, event_id):
    if request.user.role != "user":
        return error("Not allowed", 403)
    if request.method == "DELETE":
        get_object_or_404(Booking, user=request.user, event_id=event_id).delete()
        return Response(status=204)
    with transaction.atomic():
        event = get_object_or_404(Event, id=event_id)
        if Booking.objects.filter(user=request.user, event=event).exists():
            return error("Already booked")
        if event.booking_set.count() >= event.capacity:
            return error("Event full")
        Booking.objects.create(user=request.user, event=event)
    return Response({"message": "Booked"}, status=201)
