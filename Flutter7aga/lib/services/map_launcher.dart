import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_event.dart';

class MapLauncher {
  static Uri? buildPrimaryUri(AppEvent event) {
    if (event.hasCoordinates) {
      final lat = event.latitude!;
      final lon = event.longitude!;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final label = Uri.encodeComponent(event.place);
        return Uri.parse('geo:$lat,$lon?q=$lat,$lon($label)');
      }
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        final label = Uri.encodeComponent(event.place);
        return Uri.parse('comgooglemaps://?q=$lat,$lon($label)&center=$lat,$lon');
      }
      return buildGoogleMapsWebUri(event);
    }

    final queryText = event.address.trim().isNotEmpty
        ? '${event.place}, ${event.address}'
        : event.place;
    if (queryText.trim().isEmpty) return null;
    return Uri.https(
      'www.google.com',
      '/maps/search/',
      {'api': '1', 'query': queryText},
    );
  }

  static Uri? buildGoogleMapsWebUri(AppEvent event) {
    if (event.hasCoordinates) {
      return Uri.https(
        'www.google.com',
        '/maps/search/',
        {
          'api': '1',
          'query': '${event.latitude},${event.longitude}',
        },
      );
    }
    final queryText = event.address.trim().isNotEmpty
        ? '${event.place}, ${event.address}'
        : event.place;
    if (queryText.trim().isEmpty) return null;
    return Uri.https(
      'www.google.com',
      '/maps/search/',
      {'api': '1', 'query': queryText},
    );
  }

  static Future<bool> openEventLocation(
    BuildContext context,
    AppEvent event,
  ) async {
    final primary = buildPrimaryUri(event);
    final fallback = buildGoogleMapsWebUri(event);

    if (primary == null && fallback == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No location information is available for this event.'),
          ),
        );
      }
      return false;
    }

    try {
      if (primary != null && await canLaunchUrl(primary)) {
        final launched = await launchUrl(
          primary,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return true;
      }
    } catch (_) {
      // Fall through to Google Maps HTTPS fallback
    }

    try {
      if (fallback != null) {
        final launched = await launchUrl(
          fallback,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return true;
      }
    } catch (_) {
      // Handled below
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open an external map application on this device.'),
        ),
      );
    }
    return false;
  }
}
