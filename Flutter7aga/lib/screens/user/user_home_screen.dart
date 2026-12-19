import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/demo_events.dart';
import '../../models/app_event.dart';
import '../../services/api_client.dart';
import '../../state/controller_scope.dart';
import '../../widgets/event_card.dart';
import '../shared/event_detail_screen.dart';
import 'user_favorites_screen.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _selectedCategory = 'All';
  bool _onlyAvailableSeats = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      ControllerScope.of(context).searchEvents(
        query: value,
        category: _selectedCategory,
        availableOnly: _onlyAvailableSeats,
      );
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {});
    ControllerScope.of(context).searchEvents(
      query: '',
      category: _selectedCategory,
      availableOnly: _onlyAvailableSeats,
    );
  }

  void _selectCategory(String category) {
    setState(() => _selectedCategory = category);
    ControllerScope.of(context).searchEvents(
      query: _searchController.text,
      category: category,
      availableOnly: _onlyAvailableSeats,
    );
  }

  Future<void> _toggleFavorite(AppEvent event) async {
    try {
      await ControllerScope.of(context).toggleFavorite(event);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Filter Events',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Only show events with available spots'),
                    value: _onlyAvailableSeats,
                    activeThumbColor: AppColors.primaryBlue,
                    onChanged: (value) {
                      setState(() => _onlyAvailableSeats = value);
                      setSheetState(() {});
                      ControllerScope.of(context).searchEvents(
                        query: _searchController.text,
                        category: _selectedCategory,
                        availableOnly: value,
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ControllerScope.of(context);
    final session = controller.session;
    final events = controller.visibleHomeEvents;

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.primaryBlue,
        backgroundColor: AppColors.card,
        onRefresh: () async {
          await Future.wait([
            controller.refreshEvents(),
            controller.refreshFavorites(),
          ]);
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            gradient: AppColors.accentGradient,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            (session?.displayName.isNotEmpty ?? false)
                                ? session!.displayName[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Event Hub • Welcome back',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                session?.displayName ?? 'Explorer',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Registered Events',
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const UserFavoritesScreen(
                                  initialShowBookings: true,
                                  showAppBar: true,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.confirmation_number_outlined,
                            color: AppColors.primaryBlue,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.card,
                            side: const BorderSide(color: AppColors.border),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: _onSearchChanged,
                            decoration: InputDecoration(
                              hintText: 'Search events, categories, venues...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear search',
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: _clearSearch,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton(
                          tooltip: 'Filter',
                          onPressed: _openFilterSheet,
                          icon: Icon(
                            Icons.tune_rounded,
                            color: _onlyAvailableSeats
                                ? AppColors.primaryBlue
                                : AppColors.textSecondary,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: _onlyAvailableSeats
                                ? AppColors.lightBlue
                                : AppColors.card,
                            fixedSize: const Size(50, 50),
                            side: BorderSide(
                              color: _onlyAvailableSeats
                                  ? AppColors.primaryBlue
                                  : AppColors.border,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Categories',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _selectCategory('All'),
                          child: const Text(
                            'See all',
                            style: TextStyle(
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: kEventCategories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final cat = kEventCategories[index];
                          final selected = _selectedCategory == cat.name;
                          return InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () => _selectCategory(cat.name),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primaryBlue
                                    : AppColors.card,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primaryBlue
                                      : AppColors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (cat.assetPath != null) ...[
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundImage:
                                          AssetImage(cat.assetPath!),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    cat.name,
                                    style: TextStyle(
                                      color: selected
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (controller.eventsError != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorLight,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.wifi_off_rounded,
                                color: AppColors.error, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                controller.eventsError!,
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: controller.refreshEvents,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ),
            if (controller.isEventsLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primaryBlue),
                  ),
                ),
              ),
            if (!controller.isEventsLoading && events.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.search_off_rounded,
                          size: 46,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _searchController.text.trim().isNotEmpty
                              ? 'No events found matching "${_searchController.text.trim()}".'
                              : 'No events available for this selection.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                        if (controller.hasActiveSearchOrFilter) ...[
                          const SizedBox(height: 14),
                          OutlinedButton(
                            onPressed: () {
                              setState(() {
                                _selectedCategory = 'All';
                                _onlyAvailableSeats = false;
                              });
                              _clearSearch();
                            },
                            child: const Text('Reset Search & Filters'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList.separated(
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final event = events[index];
                    return EventCard(
                      event: event,
                      isFavorite: controller.isFavorite(event),
                      isBooked: controller.isBooked(event),
                      actionLabel: controller.isBooked(event)
                          ? 'Reserved ✓'
                          : (event.isFull ? 'Full' : 'View Details'),
                      onToggleFavorite: () => _toggleFavorite(event),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EventDetailScreen(eventId: event.id),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
