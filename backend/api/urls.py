from django.urls import path

from . import views

urlpatterns = [
    path("signup/", views.signup),
    path("login/", views.login),
    path("me/", views.me),
    path("users/", views.users),
    path("users/<int:user_id>/role/", views.change_role),
    path("events/", views.events),
    path("events/<int:event_id>/", views.event_detail),
    path("events/<int:event_id>/guests/", views.event_guests),
    path("events/<int:event_id>/guests/<int:guest_id>/", views.event_guest_detail),
    path("events/<int:event_id>/favorite/", views.toggle_favorite),
    path("favorites/", views.favorites),
    path("events/<int:event_id>/bookings/", views.event_bookings),
    path("events/<int:event_id>/book/", views.book),
]
