import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_event.dart';
import '../../models/event_guest.dart';
import '../../services/api_client.dart';
import '../../state/controller_scope.dart';

class ManageGuestsScreen extends StatefulWidget {
  const ManageGuestsScreen({super.key, required this.event});

  final AppEvent event;

  @override
  State<ManageGuestsScreen> createState() => _ManageGuestsScreenState();
}

class _ManageGuestsScreenState extends State<ManageGuestsScreen> {
  Future<List<EventGuest>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<List<EventGuest>> _load() {
    final id = widget.event.backendId;
    if (id == null) return Future.value(const []);
    return ControllerScope.of(context).fetchEventGuests(id);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _openGuestEditor({EventGuest? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _GuestFormSheet(
        eventId: widget.event.backendId!,
        existing: existing,
      ),
    );
    if (saved == true && mounted) {
      _reload();
    }
  }

  Future<void> _confirmDelete(EventGuest guest) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Speaker'),
        content: Text(
          'Remove "${guest.name}" from ${widget.event.title}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ControllerScope.of(context).deleteEventGuest(
        eventId: widget.event.backendId!,
        guestId: guest.id,
      );
      if (mounted) {
        _reload();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Removed ${guest.name}.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Speakers & Guests'),
        actions: [
          IconButton(
            tooltip: 'Add Speaker',
            onPressed: () => _openGuestEditor(),
            icon: const Icon(Icons.person_add_alt_1_rounded,
                color: AppColors.primaryBlue),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openGuestEditor(),
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Guest'),
      ),
      body: FutureBuilder<List<EventGuest>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primaryBlue),
            );
          }

          if (snapshot.hasError) {
            final err = snapshot.error;
            final msg = err is ApiException ? err.message : err.toString();
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      msg,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _reload,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final guests = snapshot.data ?? const [];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.event.title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${guests.length} invited speaker(s) & guest(s)',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (guests.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.mic_none_rounded,
                        size: 42,
                        color: AppColors.primaryBlue,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No speakers or guests added yet.\nTap "Add Guest" to feature speakers for this event.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final guest in guests) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _GuestAvatar(guest: guest, radius: 26),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                guest.name,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (guest.title.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  guest.title,
                                  style: const TextStyle(
                                    color: AppColors.primaryBlue,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (guest.bio.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  guest.bio,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'edit') {
                              _openGuestEditor(existing: guest);
                            } else if (action == 'delete') {
                              _confirmDelete(guest);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit Guest'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                'Remove',
                                style: TextStyle(color: AppColors.error),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _GuestAvatar extends StatelessWidget {
  const _GuestAvatar({required this.guest, this.radius = 24});

  final EventGuest guest;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.lightBlue,
      backgroundImage:
          guest.photoUrl != null ? NetworkImage(guest.photoUrl!) : null,
      child: guest.photoUrl == null
          ? Text(
              guest.initials,
              style: TextStyle(
                color: AppColors.deepBlue,
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.62,
              ),
            )
          : null,
    );
  }
}

class _GuestFormSheet extends StatefulWidget {
  const _GuestFormSheet({
    required this.eventId,
    this.existing,
  });

  final int eventId;
  final EventGuest? existing;

  @override
  State<_GuestFormSheet> createState() => _GuestFormSheetState();
}

class _GuestFormSheetState extends State<_GuestFormSheet> {
  static const int _maxBytes = 5 * 1024 * 1024;
  static const Set<String> _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _titleController = TextEditingController();
  final _bioController = TextEditingController();
  final _picker = ImagePicker();

  Uint8List? _photoBytes;
  String? _photoFilename;
  String? _existingPhotoUrl;
  bool _clearExistingPhoto = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _nameController.text = existing.name;
      _titleController.text = existing.title;
      _bioController.text = existing.bio;
      _existingPhotoUrl = existing.photoUrl;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _titleController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final ext =
          picked.name.contains('.') ? picked.name.split('.').last.toLowerCase() : '';
      if (!_allowedExtensions.contains(ext)) {
        setState(() => _error = 'Please choose a JPEG, PNG, or WebP image.');
        return;
      }
      if (bytes.length > _maxBytes) {
        setState(() => _error = 'Photo must be 5 MB or smaller.');
        return;
      }
      setState(() {
        _photoBytes = bytes;
        _photoFilename = picked.name;
        _clearExistingPhoto = false;
        _error = null;
      });
    } on PlatformException catch (e) {
      setState(() => _error = e.message ?? 'Could not pick photo.');
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final payload = GuestRequestPayload(
      name: _nameController.text.trim(),
      title: _titleController.text.trim(),
      bio: _bioController.text.trim(),
      photoBytes: _photoBytes,
      photoFilename: _photoFilename,
      clearPhoto: _clearExistingPhoto,
    );

    final controller = ControllerScope.of(context);
    try {
      if (widget.existing == null) {
        await controller.addEventGuest(
          eventId: widget.eventId,
          payload: payload,
        );
      } else {
        await controller.updateEventGuest(
          eventId: widget.eventId,
          guestId: widget.existing!.id,
          payload: payload,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasPhoto =
        _photoBytes != null || (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'Add Speaker / Guest' : 'Edit Speaker / Guest',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.lightBlue,
                    backgroundImage: _photoBytes != null
                        ? MemoryImage(_photoBytes!)
                        : (_existingPhotoUrl != null &&
                                _existingPhotoUrl!.isNotEmpty
                            ? NetworkImage(_existingPhotoUrl!) as ImageProvider
                            : null),
                    child: !hasPhoto
                        ? const Icon(Icons.person_outline_rounded,
                            color: AppColors.primaryBlue, size: 28)
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _pickPhoto,
                          icon: const Icon(Icons.photo_outlined, size: 18),
                          label: Text(hasPhoto ? 'Change Photo' : 'Add Photo'),
                        ),
                        if (hasPhoto)
                          TextButton(
                            onPressed: _saving
                                ? null
                                : () => setState(() {
                                      _photoBytes = null;
                                      _photoFilename = null;
                                      _existingPhotoUrl = null;
                                      _clearExistingPhoto = true;
                                    }),
                            child: const Text(
                              'Remove',
                              style: TextStyle(color: AppColors.error),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Speaker Name *',
                  hintText: 'e.g. Dr. Salma Nabil',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Speaker name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _titleController,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Title / Role',
                  hintText: 'e.g. Keynote Speaker & Product Lead',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _bioController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Short Bio',
                  hintText: 'Topic or background...',
                  alignLabelWithHint: true,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(widget.existing == null ? 'Add Speaker' : 'Save Changes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
