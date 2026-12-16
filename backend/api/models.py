from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    ROLES = [("manager", "Manager"), ("organizer", "Organizer"), ("user", "User")]
    name = models.CharField(max_length=100)
    email = models.EmailField(unique=True)
    role = models.CharField(max_length=10, choices=ROLES, default="user")


class Event(models.Model):
    title = models.CharField(max_length=100)
    details = models.TextField()
    place = models.CharField(max_length=100)
    address = models.CharField(max_length=255, blank=True, default="")
    latitude = models.FloatField(null=True, blank=True)
    longitude = models.FloatField(null=True, blank=True)
    category = models.CharField(max_length=60, blank=True, default="General")
    # Deprecated: all events are free; kept with default=0 for DB backward compatibility.
    price = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    date = models.DateField()
    time = models.TimeField()
    capacity = models.PositiveIntegerField()
    image = models.FileField(upload_to="event_covers/", null=True, blank=True)
    is_demo = models.BooleanField(default=False)
    created_by = models.ForeignKey(User, on_delete=models.CASCADE)


class EventGuest(models.Model):
    event = models.ForeignKey(
        Event, related_name="guests", on_delete=models.CASCADE
    )
    name = models.CharField(max_length=100)
    title = models.CharField(max_length=120, blank=True, default="")
    bio = models.TextField(blank=True, default="")
    photo = models.FileField(upload_to="guest_photos/", null=True, blank=True)
    is_sample = models.BooleanField(default=False)


class Booking(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE)
    event = models.ForeignKey(Event, on_delete=models.CASCADE)

    class Meta:
        unique_together = ("user", "event")


class Favorite(models.Model):
    user = models.ForeignKey(
        User, related_name="favorites", on_delete=models.CASCADE
    )
    event = models.ForeignKey(
        Event, related_name="favorited_by", on_delete=models.CASCADE
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ("user", "event")
