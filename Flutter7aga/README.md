# Event Management System

## Overview

A full-stack event management platform that connects event organizers with participants through a centralized application. It simplifies event discovery, organization, and registration while providing role-based access and efficient event management.

The system consists of a Flutter mobile application integrated with a Django REST Framework backend through RESTful APIs.

## Key Features

- **Event Discovery:** Browse events and view details, including descriptions, locations, schedules, categories, and availability.
- **Event Management:** Create, update, and manage events with capacity and guest information.
- **Booking System:** Reserve and cancel event bookings with capacity validation and duplicate booking prevention.
- **Favorites:** Save and manage favorite events.
- **Guest Management:** Add and manage event guests and their profiles.
- **Authentication:** User registration and token-based authentication.
- **Role-Based Access Control:** Manage permissions based on user roles.

## User Roles

| Role | Responsibilities |
|---|---|
| Participant | Explore events, manage bookings, and save favorites. |
| Organizer | Create and manage owned events, guests, and bookings. |
| Manager | Manage users, roles, events, guests, and bookings across the platform. |

## Technologies & Architecture

**Frontend**
- Flutter & Dart
- Structured application architecture
- Models, Repositories, and Services
- State Management
- REST API Integration

**Backend**
- Python & Django
- Django REST Framework
- SQLite Database
- Token-Based Authentication
- Role-Based Permissions

## System Architecture

The application follows a client-server architecture:

- **Flutter:** Handles the mobile interface, application state, and user interactions.
- **Django REST Framework:** Handles business logic, authentication, authorization, and API endpoints.
- **SQLite:** Stores application data, including users, events, bookings, favorites, and guests.

The frontend communicates with the backend through RESTful APIs, ensuring separation between presentation and business logic.

## Technical Highlights

- Server-side validation and permission enforcement.
- Database transactions to prevent booking conflicts and overbooking.
- Event ownership validation for organizer operations.
- Image upload validation and file handling.
- Optimized database queries using related-object loading and aggregation.

## Project Structure

```text
Event-Management-System/
│
├── frontend/
│   └── Flutter Application
│       └── lib/
│           ├── core/
│           ├── data/
│           ├── models/
│           ├── repositories/
│           ├── screens/
│           ├── services/
│           ├── state/
│           ├── widgets/
│           └── main.dart
│
└── backend/
    ├── config/
    ├── api/
    ├── media/
    ├── manage.py
    └── requirements.txt
```

## Getting Started

### Backend

```bash
cd backend
pip install -r requirements.txt
python manage.py migrate
python manage.py runserver
```

### Frontend

```bash
cd frontend
flutter pub get
flutter run
```

## Contributors

Developed as an academic full-stack software development project.
