import 'package:flutter/material.dart';

/// Presentation of ride API values shared by history and tracking screens.
String rideStatusLabel(Object? status) {
  final normalized = status is String && status.startsWith('ride_')
      ? status.substring(5)
      : status;
  switch (normalized) {
    case 'searching':
      return 'Searching for a driver';
    case 'accepted':
      return 'Driver accepted';
    case 'arrived':
      return 'Driver arrived';
    case 'started':
      return 'Ride in progress';
    case 'completed':
      return 'Completed';
    case 'cancelled_by_rider':
      return 'Cancelled by rider';
    case 'cancelled_by_driver':
      return 'Cancelled by driver';
    case 'expired':
      return 'Request expired';
    default:
      return 'Status unavailable';
  }
}

String formatRideDateTime(BuildContext context, Object? value) {
  final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
  if (date == null) return 'Not available';
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(date)} • ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
}

String? rideCancellationReason(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  final reason = value.trim();
  switch (reason.toLowerCase()) {
    case 'no_driver_accepted':
      return 'No driver accepted the request.';
    case 'cancelled_by_rider':
      return 'Cancelled by rider.';
    case 'cancelled_by_driver':
      return 'Cancelled by driver.';
  }
  // Unknown machine codes should not be shown as prose.
  if (RegExp(r'^[a-z0-9]+(?:_[a-z0-9]+)+$').hasMatch(reason)) return null;
  return reason;
}
