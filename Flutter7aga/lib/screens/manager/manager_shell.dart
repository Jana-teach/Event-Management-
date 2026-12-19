import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_session.dart';
import '../../services/api_client.dart';
import '../../state/controller_scope.dart';
import '../../widgets/managed_event_card.dart';
import '../shared/profile_screen.dart';

class ManagerShell extends StatefulWidget {
  const ManagerShell({super.key});

  @override
  State<ManagerShell> createState() => _ManagerShellState();
}

class _ManagerShellState extends State<ManagerShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          _ManagerUsersScreen(),
          _ManagerEventsScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (v) => setState(() => _index = v),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: Icon(Icons.admin_panel_settings_rounded),
              label: 'Roles',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note_rounded),
              label: 'All Events',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _ManagerUsersScreen extends StatefulWidget {
  const _ManagerUsersScreen();

  @override
  State<_ManagerUsersScreen> createState() => _ManagerUsersScreenState();
}

class _ManagerUsersScreenState extends State<_ManagerUsersScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  UserRole? _roleFilter;
  List<AppUser> _users = const [];
  bool _loading = true;
  String? _error;
  final Set<int> _updatingUserIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadUsers());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ControllerScope.of(context).fetchUsersForManager(
        query: _searchController.text,
        roleFilter: _roleFilter,
      );
      if (mounted) {
        setState(() {
          _users = result;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _loadUsers);
  }

  Future<void> _onRoleSelected(AppUser user, UserRole? targetRole) async {
    if (targetRole == null || targetRole == user.role) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Role Change'),
        content: Text(
          'Change ${user.name.isNotEmpty ? user.name : user.email} from '
          '${user.role.displayLabel} to ${targetRole.displayLabel}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _updatingUserIds.add(user.id));
    try {
      final updated =
          await ControllerScope.of(context).changeUserRoleForManager(
        userId: user.id,
        role: targetRole,
      );
      if (!mounted) return;
      await _loadUsers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Updated ${updated.email} to ${updated.role.displayLabel}.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _updatingUserIds.remove(user.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final organizerCount =
        _users.where((u) => u.role == UserRole.organizer).length;
    final userCount = _users.where((u) => u.role == UserRole.user).length;

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.primaryBlue,
        backgroundColor: AppColors.card,
        onRefresh: _loadUsers,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.softBannerGradient,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Event Hub • Role & Access',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Search accounts and assign Participant or Organizer permissions. Role changes take effect immediately.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ManagerStatChip(
                    label: 'Accounts',
                    count: _users.length,
                    bg: AppColors.lightBlue,
                    fg: AppColors.deepBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ManagerStatChip(
                    label: 'Organizers',
                    count: organizerCount,
                    bg: AppColors.lightPink,
                    fg: AppColors.primaryPink,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ManagerStatChip(
                    label: 'Participants',
                    count: userCount,
                    bg: AppColors.successLight,
                    fg: AppColors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search accounts by name or email...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          _loadUsers();
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _RoleFilterChip(
                    label: 'All Roles',
                    selected: _roleFilter == null,
                    onTap: () {
                      setState(() => _roleFilter = null);
                      _loadUsers();
                    },
                  ),
                  const SizedBox(width: 8),
                  _RoleFilterChip(
                    label: 'Participant',
                    selected: _roleFilter == UserRole.user,
                    onTap: () {
                      setState(() => _roleFilter = UserRole.user);
                      _loadUsers();
                    },
                  ),
                  const SizedBox(width: 8),
                  _RoleFilterChip(
                    label: 'Organizer',
                    selected: _roleFilter == UserRole.organizer,
                    onTap: () {
                      setState(() => _roleFilter = UserRole.organizer);
                      _loadUsers();
                    },
                  ),
                  const SizedBox(width: 8),
                  _RoleFilterChip(
                    label: 'Manager',
                    selected: _roleFilter == UserRole.manager,
                    onTap: () {
                      setState(() => _roleFilter = UserRole.manager);
                      _loadUsers();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryBlue,
                  ),
                ),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _loadUsers,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (_users.isEmpty)
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'No accounts match your current search or role filter.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              for (final u in _users)
                _UserRoleCard(
                  user: u,
                  isUpdating: _updatingUserIds.contains(u.id),
                  onRoleSelected: (role) => _onRoleSelected(u, role),
                ),
          ],
        ),
      ),
    );
  }
}

class _ManagerStatChip extends StatelessWidget {
  const _ManagerStatChip({
    required this.label,
    required this.count,
    required this.bg,
    required this.fg,
  });

  final String label;
  final int count;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: fg,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleFilterChip extends StatelessWidget {
  const _RoleFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primaryBlue,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _UserRoleCard extends StatelessWidget {
  const _UserRoleCard({
    required this.user,
    required this.isUpdating,
    required this.onRoleSelected,
  });

  final AppUser user;
  final bool isUpdating;
  final ValueChanged<UserRole?> onRoleSelected;

  @override
  Widget build(BuildContext context) {
    final canEdit =
        user.role == UserRole.user || user.role == UserRole.organizer;
    final initial = user.name.isNotEmpty
        ? user.name[0].toUpperCase()
        : (user.email.isNotEmpty ? user.email[0].toUpperCase() : 'U');

    final Color badgeBg;
    final Color badgeFg;
    switch (user.role) {
      case UserRole.organizer:
        badgeBg = AppColors.lightPink;
        badgeFg = AppColors.primaryPink;
      case UserRole.manager:
        badgeBg = AppColors.surfaceSubtle;
        badgeFg = AppColors.textPrimary;
      default:
        badgeBg = AppColors.lightBlue;
        badgeFg = AppColors.deepBlue;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: badgeBg,
                child: Text(
                  initial,
                  style: TextStyle(
                    color: badgeFg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name.isNotEmpty ? user.name : 'Unnamed Account',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  user.role.displayLabel,
                  style: TextStyle(
                    color: badgeFg,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (canEdit) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  'Assigned Role',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: isUpdating
                      ? const Align(
                          alignment: Alignment.centerRight,
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        )
                      : DropdownButtonFormField<UserRole>(
                          initialValue: user.role,
                          isDense: true,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem<UserRole>(
                              value: UserRole.user,
                              child: Text('Participant'),
                            ),
                            DropdownMenuItem<UserRole>(
                              value: UserRole.organizer,
                              child: Text('Organizer'),
                            ),
                          ],
                          onChanged: onRoleSelected,
                        ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ManagerEventsScreen extends StatefulWidget {
  const _ManagerEventsScreen();

  @override
  State<_ManagerEventsScreen> createState() => _ManagerEventsScreenState();
}

class _ManagerEventsScreenState extends State<_ManagerEventsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ControllerScope.of(context);
    final query = _searchController.text.trim().toLowerCase();
    final events = controller.myManagedEvents.where((e) {
      if (query.isEmpty) return true;
      return '${e.title} ${e.place} ${e.address} ${e.category} ${e.details} ${e.organizerName ?? ''}'
          .toLowerCase()
          .contains(query);
    }).toList();
    final totalParticipants =
        events.fold<int>(0, (sum, e) => sum + e.bookedCount);

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.primaryBlue,
        backgroundColor: AppColors.card,
        onRefresh: controller.refreshEvents,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.softBannerGradient,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Event Hub • All System Events',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'View and manage events across all organizers, review guests, and inspect registered participants.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ManagerStatChip(
                    label: 'Total Events',
                    count: events.length,
                    bg: AppColors.lightBlue,
                    fg: AppColors.deepBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ManagerStatChip(
                    label: 'Participants',
                    count: totalParticipants,
                    bg: AppColors.lightPink,
                    fg: AppColors.primaryPink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search all events or organizers...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            if (controller.isEventsLoading && events.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryBlue,
                  ),
                ),
              )
            else if (controller.eventsError != null && events.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      controller.eventsError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: controller.refreshEvents,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (events.isEmpty)
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'No events match your current search.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              for (final event in events)
                ManagedEventCard(event: event, showOrganizer: true),
          ],
        ),
      ),
    );
  }
}
