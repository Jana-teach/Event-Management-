import '../models/app_event.dart';

class EventCategoryItem {
  const EventCategoryItem({
    required this.name,
    this.assetPath,
  });

  final String name;
  final String? assetPath;
}

const List<EventCategoryItem> kEventCategories = [
  EventCategoryItem(name: 'All'),
  EventCategoryItem(
    name: 'Health & Wellness',
    assetPath: 'assets/images/events/event_09_ux.jpg',
  ),
  EventCategoryItem(
    name: 'Live shows',
    assetPath: 'assets/images/events/event_01_concert.jpg',
  ),
  EventCategoryItem(
    name: 'Tourism',
    assetPath: 'assets/images/events/event_06_lantern.jpg',
  ),
  EventCategoryItem(
    name: 'Workshops',
    assetPath: 'assets/images/events/event_04_editing.jpg',
  ),
  EventCategoryItem(
    name: 'Film & Arts',
    assetPath: 'assets/images/events/event_03_film.jpg',
  ),
  EventCategoryItem(
    name: 'Tech & Design',
    assetPath: 'assets/images/events/event_08_tech.jpg',
  ),
  EventCategoryItem(
    name: 'Food & Nightlife',
    assetPath: 'assets/images/events/event_11_rooftop.jpg',
  ),
  EventCategoryItem(name: 'General'),
];

const List<String> kSelectableEventCategories = [
  'Health & Wellness',
  'Live shows',
  'Tourism',
  'Workshops',
  'Film & Arts',
  'Tech & Design',
  'Food & Nightlife',
  'General',
];

List<AppEvent> buildStaticDemoEvents({DateTime? referenceDate}) => const [];
