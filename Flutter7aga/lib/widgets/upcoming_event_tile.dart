import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/app_event.dart';
import '../services/map_launcher.dart';

class UpcomingEventTile extends StatelessWidget {
  const UpcomingEventTile({
    super.key,
    required this.event,
    required this.highlighted,
    required this.onTap,
  });

  final AppEvent event;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = highlighted ? AppColors.primaryBlue : AppColors.card;
    final titleColor = highlighted ? Colors.white : AppColors.textPrimary;
    final metaColor =
        highlighted ? Colors.white.withValues(alpha: 0.85) : AppColors.textSecondary;

    Widget thumb;
    if (event.imageUrl != null && event.imageUrl!.isNotEmpty) {
      thumb = Image.network(
        event.imageUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          color: highlighted ? AppColors.deepBlue : AppColors.lightBlue,
          child: Icon(
            Icons.event_rounded,
            color: highlighted ? Colors.white : AppColors.primaryBlue,
          ),
        ),
      );
    } else {
      thumb = Container(
        color: highlighted ? AppColors.deepBlue : AppColors.lightBlue,
        child: Icon(
          Icons.event_rounded,
          color: highlighted ? Colors.white : AppColors.primaryBlue,
          size: 24,
        ),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: highlighted ? AppColors.primaryGradient : null,
          color: highlighted ? null : bgColor,
          borderRadius: BorderRadius.circular(20),
          border: highlighted ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(width: 54, height: 54, child: thumb),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${event.category} • ${event.availableSeats} spots available',
                        style: TextStyle(
                          color: metaColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: highlighted
                        ? Colors.white.withValues(alpha: 0.18)
                        : AppColors.lightBlue,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.north_east_rounded,
                    size: 18,
                    color: highlighted ? Colors.white : AppColors.primaryBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.access_time_rounded, size: 15, color: metaColor),
                const SizedBox(width: 4),
                Text(
                  event.formattedTime12h,
                  style: TextStyle(
                    color: metaColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Text('•', style: TextStyle(color: metaColor)),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: () => MapLauncher.openEventLocation(context, event),
                    child: Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 15, color: metaColor),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            event.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: metaColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
