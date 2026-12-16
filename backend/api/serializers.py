from rest_framework import serializers

from .models import Event, EventGuest, Favorite, User
from .validators import validate_event_image_file


class UserSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ["id", "name", "email", "role"]


class EventGuestSerializer(serializers.ModelSerializer):
    photo_url = serializers.SerializerMethodField()
    photo = serializers.FileField(write_only=True, required=False, allow_null=True)
    clear_photo = serializers.BooleanField(
        write_only=True, required=False, default=False
    )

    class Meta:
        model = EventGuest
        fields = [
            "id",
            "event",
            "name",
            "title",
            "bio",
            "photo",
            "clear_photo",
            "photo_url",
            "is_sample",
        ]
        read_only_fields = ["event", "is_sample"]

    def get_photo_url(self, guest):
        if not guest.photo:
            return None
        url = guest.photo.url
        request = self.context.get("request")
        if request is not None:
            return request.build_absolute_uri(url)
        return url

    def validate_photo(self, value):
        return validate_event_image_file(value)

    def create(self, validated_data):
        validated_data.pop("clear_photo", None)
        return super().create(validated_data)

    def update(self, instance, validated_data):
        clear_photo = validated_data.pop("clear_photo", False)
        if clear_photo and "photo" not in validated_data:
            validated_data["photo"] = None
        return super().update(instance, validated_data)


class EventSerializer(serializers.ModelSerializer):
    booked_count = serializers.SerializerMethodField()
    available_seats = serializers.SerializerMethodField()
    booked_by_me = serializers.SerializerMethodField()
    is_favorited = serializers.SerializerMethodField()
    image_url = serializers.SerializerMethodField()
    organizer_name = serializers.SerializerMethodField()
    guests = EventGuestSerializer(many=True, read_only=True)
    image = serializers.FileField(write_only=True, required=False, allow_null=True)
    clear_image = serializers.BooleanField(
        write_only=True, required=False, default=False
    )

    class Meta:
        model = Event
        fields = [
            "id",
            "title",
            "details",
            "place",
            "address",
            "latitude",
            "longitude",
            "category",
            "date",
            "time",
            "capacity",
            "created_by",
            "organizer_name",
            "booked_count",
            "available_seats",
            "booked_by_me",
            "is_favorited",
            "image",
            "clear_image",
            "image_url",
            "is_demo",
            "guests",
        ]
        read_only_fields = ["created_by", "is_demo"]

    def get_booked_count(self, event):
        return event.booking_set.count()

    def get_available_seats(self, event):
        return event.capacity - event.booking_set.count()

    def get_booked_by_me(self, event):
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if not user or not user.is_authenticated:
            return False
        return event.booking_set.filter(user=user).exists()

    def get_is_favorited(self, event):
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if not user or not user.is_authenticated:
            return False
        return Favorite.objects.filter(user=user, event=event).exists()

    def get_image_url(self, event):
        if not event.image:
            return None
        url = event.image.url
        request = self.context.get("request")
        if request is not None:
            return request.build_absolute_uri(url)
        return url

    def get_organizer_name(self, event):
        creator = getattr(event, "created_by", None)
        if creator is None:
            return "Organizer"
        name = (creator.name or "").strip()
        return name if name else f"Organizer #{creator.id}"

    def validate_image(self, value):
        return validate_event_image_file(value)

    def validate_capacity(self, value):
        if self.instance and value < self.instance.booking_set.count():
            raise serializers.ValidationError("Lower than booked seats")
        return value

    def validate(self, attrs):
        lat = attrs.get("latitude", getattr(self.instance, "latitude", None))
        lon = attrs.get("longitude", getattr(self.instance, "longitude", None))
        if (lat is None) != (lon is None):
            raise serializers.ValidationError(
                "Both latitude and longitude must be provided together."
            )
        if lat is not None and (lat < -90 or lat > 90):
            raise serializers.ValidationError(
                {"latitude": "Latitude must be between -90 and 90."}
            )
        if lon is not None and (lon < -180 or lon > 180):
            raise serializers.ValidationError(
                {"longitude": "Longitude must be between -180 and 180."}
            )
        return attrs

    def create(self, validated_data):
        validated_data.pop("clear_image", None)
        return super().create(validated_data)

    def update(self, instance, validated_data):
        clear_image = validated_data.pop("clear_image", False)
        if clear_image and "image" not in validated_data:
            validated_data["image"] = None
        return super().update(instance, validated_data)
