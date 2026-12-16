import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/event_guest.dart';

/// Non-clickable guest/speaker preview stack + optional count badge.
class GuestAvatarPreview extends StatelessWidget {
  const GuestAvatarPreview({
    super.key,
    required this.guests,
    this.bookedCount = 0,
    this.size = 28,
  });

  final List<EventGuest> guests;
  final int bookedCount;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (guests.isEmpty) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: AppColors.lightBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.people_outline_rounded,
              size: 16,
              color: AppColors.primaryBlue,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$bookedCount going',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    final shown = guests.take(3).toList();
    final stackWidth = size + (shown.length - 1) * (size * 0.65);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: stackWidth,
          height: size,
          child: Stack(
            children: [
              for (int i = 0; i < shown.length; i++)
                Positioned(
                  left: i * (size * 0.65),
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: i.isEven
                          ? AppColors.lightBlue
                          : AppColors.lightPink,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: ClipOval(
                      child: shown[i].photoUrl != null
                          ? Image.network(
                              shown[i].photoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  shown[i].initials,
                                  style: TextStyle(
                                    color: i.isEven
                                        ? AppColors.deepBlue
                                        : AppColors.primaryPink,
                                    fontSize: size * 0.36,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                shown[i].initials,
                                style: TextStyle(
                                  color: i.isEven
                                      ? AppColors.deepBlue
                                      : AppColors.primaryPink,
                                  fontSize: size * 0.36,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            guests.length == 1
                ? guests.first.name
                : '${guests.length} speakers',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
