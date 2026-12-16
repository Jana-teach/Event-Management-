import os
import struct

from rest_framework import serializers

MAX_EVENT_IMAGE_BYTES = 5 * 1024 * 1024  # 5 MB
ALLOWED_IMAGE_EXTENSIONS = {
    ".jpg": "jpeg",
    ".jpeg": "jpeg",
    ".png": "png",
    ".webp": "webp",
}


def _detect_image_format(header: bytes) -> str | None:
    """Inspect magic bytes and structural markers to verify actual image content."""
    if len(header) < 12:
        return None
    if header[:3] == b"\xff\xd8\xff":
        return "jpeg"
    if header[:8] == b"\x89PNG\r\n\x1a\n" and len(header) >= 24:
        if header[12:16] == b"IHDR":
            width, height = struct.unpack(">II", header[16:24])
            if width > 0 and height > 0:
                return "png"
        return None
    if header[:4] == b"RIFF" and header[8:12] == b"WEBP":
        return "webp"
    return None


def validate_event_image_file(uploaded_file):
    """Validate file size, extension, and actual magic bytes for JPEG/PNG/WebP."""
    if uploaded_file is None:
        return None

    size = getattr(uploaded_file, "size", None)
    if size is None or size <= 0:
        raise serializers.ValidationError("Uploaded image file is empty.")
    if size > MAX_EVENT_IMAGE_BYTES:
        raise serializers.ValidationError(
            "Image exceeds maximum allowed size of 5 MB."
        )

    ext = os.path.splitext(getattr(uploaded_file, "name", "") or "")[1].lower()
    expected_fmt = ALLOWED_IMAGE_EXTENSIONS.get(ext)
    if expected_fmt is None:
        raise serializers.ValidationError(
            "Unsupported image extension. Allowed types: JPEG, PNG, WebP."
        )

    pos = uploaded_file.tell() if hasattr(uploaded_file, "tell") else 0
    if hasattr(uploaded_file, "seek"):
        uploaded_file.seek(0)
    header = uploaded_file.read(32)
    if hasattr(uploaded_file, "seek"):
        uploaded_file.seek(pos)

    detected_fmt = _detect_image_format(header)
    if detected_fmt is None:
        raise serializers.ValidationError(
            "Invalid or corrupted image content. Only JPEG, PNG, and WebP images are allowed."
        )
    if detected_fmt != expected_fmt:
        raise serializers.ValidationError(
            f"File extension ({ext}) does not match actual {detected_fmt.upper()} image content."
        )

    return uploaded_file


def cleanup_unreferenced_image(
    model_cls,
    field_name: str,
    storage,
    file_name: str,
    exclude_id: int | None = None,
):
    """Delete stored image file if no other model record references it."""
    if not file_name or storage is None:
        return
    qs = model_cls.objects.filter(**{field_name: file_name})
    if exclude_id is not None:
        qs = qs.exclude(id=exclude_id)
    if not qs.exists() and storage.exists(file_name):
        storage.delete(file_name)


def cleanup_unreferenced_event_image(
    storage, file_name: str, exclude_event_id: int | None = None
):
    from .models import Event

    cleanup_unreferenced_image(
        Event, "image", storage, file_name, exclude_id=exclude_event_id
    )
