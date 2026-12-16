import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../data/demo_events.dart';
import '../../models/app_event.dart';
import '../../services/api_client.dart';
import '../../state/controller_scope.dart';

class CreateEditEventScreen extends StatefulWidget {
  const CreateEditEventScreen({
    super.key,
    this.existingEvent,
    this.onEventSaved,
  });

  final AppEvent? existingEvent;
  final VoidCallback? onEventSaved;

  @override
  State<CreateEditEventScreen> createState() => _CreateEditEventScreenState();
}

class _CreateEditEventScreenState extends State<CreateEditEventScreen> {
  static const int _maxBytes = 5 * 1024 * 1024;
  static const Set<String> _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _detailsController = TextEditingController();
  final _placeController = TextEditingController();
  final _addressController = TextEditingController();
  final _latController = TextEditingController();
  final _lonController = TextEditingController();
  final _capacityController = TextEditingController();

  final _picker = ImagePicker();
  Uint8List? _pickedImageBytes;
  String? _pickedImageName;
  String? _existingImageUrl;
  bool _clearExistingImage = false;

  String _selectedCategory = kSelectableEventCategories.first;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  bool _submitting = false;
  String? _errorText;
  String? _validationHint;

  bool get _isEditing => widget.existingEvent != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEvent;
    if (existing != null) {
      _titleController.text = existing.title;
      _detailsController.text = existing.details;
      _placeController.text = existing.place;
      _addressController.text = existing.address;
      if (existing.latitude != null) {
        _latController.text = existing.latitude.toString();
      }
      if (existing.longitude != null) {
        _lonController.text = existing.longitude.toString();
      }
      _capacityController.text = existing.capacity.toString();
      _selectedCategory =
          kSelectableEventCategories.contains(existing.category)
              ? existing.category
              : 'General';
      _existingImageUrl = existing.imageUrl;
      _selectedDate = existing.date;
      final parts = existing.time.split(':');
      final hour = int.tryParse(parts.isNotEmpty ? parts[0] : '10') ?? 10;
      final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
      _selectedTime = TimeOfDay(hour: hour, minute: minute);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _detailsController.dispose();
    _placeController.dispose();
    _addressController.dispose();
    _latController.dispose();
    _lonController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final name = picked.name;
      final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';

      if (!_allowedExtensions.contains(ext)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unsupported file type. Please choose a JPEG, PNG, or WebP image.',
            ),
          ),
        );
        return;
      }

      if (bytes.length > _maxBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image exceeds the 5 MB upload limit.'),
          ),
        );
        return;
      }

      if (!mounted) return;
      setState(() {
        _pickedImageBytes = bytes;
        _pickedImageName = name;
        _clearExistingImage = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message ?? 'Selected image source is unavailable on this device.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Camera capture is unavailable here. Please choose from Gallery.'
                : 'Could not select image: $e',
          ),
        ),
      );
    }
  }

  void _removeImage() {
    setState(() {
      _pickedImageBytes = null;
      _pickedImageName = null;
      if (_existingImageUrl != null) {
        _existingImageUrl = null;
        _clearExistingImage = true;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _selectedDate ?? now.add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _validationHint = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final initial = _selectedTime ?? const TimeOfDay(hour: 18, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedTime = picked;
        _validationHint = null;
      });
    }
  }

  String _formatDate(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _titleController.clear();
    _detailsController.clear();
    _placeController.clear();
    _addressController.clear();
    _latController.clear();
    _lonController.clear();
    _capacityController.clear();
    setState(() {
      _selectedCategory = kSelectableEventCategories.first;
      _selectedDate = null;
      _selectedTime = null;
      _pickedImageBytes = null;
      _pickedImageName = null;
      _existingImageUrl = null;
      _clearExistingImage = false;
      _errorText = null;
      _validationHint = null;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _errorText = null;
      _validationHint = null;
    });

    final validFields = _formKey.currentState?.validate() ?? false;
    if (_selectedDate == null || _selectedTime == null) {
      setState(() {
        _validationHint = 'Please select both a start date and start time.';
      });
      return;
    }

    final latText = _latController.text.trim();
    final lonText = _lonController.text.trim();
    if ((latText.isEmpty) != (lonText.isEmpty)) {
      setState(() {
        _validationHint =
            'Enter both latitude and longitude together, or leave both blank.';
      });
      return;
    }

    if (!validFields) return;

    final capacity = int.parse(_capacityController.text.trim());
    final lat = latText.isEmpty ? null : double.parse(latText);
    final lon = lonText.isEmpty ? null : double.parse(lonText);

    final payload = EventRequestPayload(
      title: _titleController.text.trim(),
      details: _detailsController.text.trim(),
      place: _placeController.text.trim(),
      address: _addressController.text.trim(),
      latitude: lat,
      longitude: lon,
      category: _selectedCategory,
      date: _formatDate(_selectedDate!),
      time: _formatTime(_selectedTime!),
      capacity: capacity,
      imageBytes: _pickedImageBytes,
      imageFilename: _pickedImageName,
      clearImage: _clearExistingImage,
    );

    setState(() => _submitting = true);
    final controller = ControllerScope.of(context);

    try {
      if (_isEditing) {
        await controller.updateEvent(
          eventId: widget.existingEvent!.backendId!,
          payload: payload,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event updated successfully.')),
        );
        Navigator.of(context).pop(true);
      } else {
        final created = await controller.createEvent(payload);
        if (!mounted) return;
        _resetForm();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Event "${created.title}" published!'),
          ),
        );
        widget.onEventSaved?.call();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existingEvent;
    final hasAnyImage = _pickedImageBytes != null ||
        (_existingImageUrl != null && _existingImageUrl!.isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Event' : 'Create Event'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Event Cover Image',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_pickedImageName != null)
                            Flexible(
                              child: Text(
                                _pickedImageName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.primaryBlue,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          height: 175,
                          width: double.infinity,
                          color: AppColors.surfaceSubtle,
                          child: _pickedImageBytes != null
                              ? Image.memory(
                                  _pickedImageBytes!,
                                  fit: BoxFit.cover,
                                )
                              : (_existingImageUrl != null &&
                                      _existingImageUrl!.isNotEmpty)
                                  ? Image.network(
                                      _existingImageUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    )
                                  : const Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add_photo_alternate_outlined,
                                          size: 40,
                                          color: AppColors.primaryBlue,
                                        ),
                                        SizedBox(height: 8),
                                        Text(
                                          'Add a cover photo (JPEG, PNG, or WebP)',
                                          style: TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                    ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _pickImage(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined,
                                size: 18),
                            label: Text(hasAnyImage ? 'Replace' : 'Gallery'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _pickImage(ImageSource.camera),
                            icon:
                                const Icon(Icons.camera_alt_outlined, size: 18),
                            label: const Text('Camera'),
                          ),
                          if (hasAnyImage)
                            OutlinedButton.icon(
                              onPressed: _submitting ? null : _removeImage,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side: const BorderSide(color: AppColors.error),
                              ),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 18),
                              label: const Text('Remove'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _titleController,
                  maxLength: 100,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Event Title *',
                    hintText: 'e.g. Community Design Workshop',
                    prefixIcon: Icon(Icons.title_rounded),
                  ),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) return 'Event title is required';
                    if (v.length > 100) {
                      return 'Title must be 100 characters or fewer';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: kSelectableEventCategories
                      .map(
                        (c) => DropdownMenuItem<String>(
                          value: c,
                          child: Text(c),
                        ),
                      )
                      .toList(),
                  onChanged: _submitting
                      ? null
                      : (v) {
                          if (v != null) setState(() => _selectedCategory = v);
                        },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _detailsController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Event Description *',
                    hintText: 'Share the agenda, highlights, and what to expect...',
                    alignLabelWithHint: true,
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(bottom: 58),
                      child: Icon(Icons.description_outlined),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Event description is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _placeController,
                  maxLength: 100,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Venue Name *',
                    hintText: 'e.g. Cairo International Convention Center',
                    prefixIcon: Icon(Icons.location_city_outlined),
                  ),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) return 'Venue name is required';
                    if (v.length > 100) {
                      return 'Venue name must be 100 characters or fewer';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressController,
                  maxLength: 255,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Full Address',
                    hintText: 'Street, city, and country',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Latitude',
                          hintText: '30.0444',
                          prefixIcon: Icon(Icons.explore_outlined),
                        ),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return null;
                          final d = double.tryParse(v);
                          if (d == null || d < -90 || d > 90) {
                            return '-90 to 90';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lonController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                          hintText: '31.2357',
                          prefixIcon: Icon(Icons.explore_outlined),
                        ),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return null;
                          final d = double.tryParse(v);
                          if (d == null || d < -180 || d > 180) {
                            return '-180 to 180';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _PickerField(
                        label: 'Start Date *',
                        value: _selectedDate == null
                            ? 'Select date'
                            : _formatDate(_selectedDate!),
                        icon: Icons.calendar_today_outlined,
                        hasValue: _selectedDate != null,
                        onTap: _submitting ? null : _pickDate,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _PickerField(
                        label: 'Start Time *',
                        value: _selectedTime == null
                            ? 'Select time'
                            : _formatTime(_selectedTime!),
                        icon: Icons.access_time_rounded,
                        hasValue: _selectedTime != null,
                        onTap: _submitting ? null : _pickTime,
                      ),
                    ),
                  ],
                ),
                if (_validationHint != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _validationHint!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _capacityController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Total Capacity *',
                    hintText: 'e.g. 120',
                    prefixIcon: const Icon(Icons.event_seat_outlined),
                    helperText: existing != null
                        ? 'Currently registered: ${existing.bookedCount}'
                        : 'All events on EventPulse are free to attend.',
                  ),
                  validator: (value) {
                    final raw = value?.trim() ?? '';
                    final parsed = int.tryParse(raw);
                    if (parsed == null || parsed <= 0) {
                      return 'Enter a valid positive capacity';
                    }
                    if (existing != null && parsed < existing.bookedCount) {
                      return 'Cannot be lower than ${existing.bookedCount} registrations';
                    }
                    return null;
                  },
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _errorText!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            _isEditing
                                ? Icons.save_outlined
                                : Icons.publish_rounded,
                          ),
                    label: Text(
                      _submitting
                          ? (_isEditing ? 'Saving...' : 'Publishing...')
                          : (_isEditing ? 'Save Changes' : 'Publish Event'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.icon,
    required this.hasValue,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool hasValue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.primaryBlue),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      color: hasValue
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                      fontSize: 14,
                      fontWeight:
                          hasValue ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
