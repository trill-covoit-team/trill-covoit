import 'package:flutter/material.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/features/trips/trip.dart';

class TripStatusBadge extends StatelessWidget {
  final TripStatus status;

  const TripStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final (background, foreground) = switch (status) {
      TripStatus.published => (
        (isDark ? AppColors.primaryOnDark : AppColors.success).withValues(
          alpha: 0.14,
        ),
        isDark ? AppColors.primaryOnDark : AppColors.success,
      ),
      TripStatus.cancelled => (
        colors.error.withValues(alpha: 0.14),
        colors.error,
      ),
      TripStatus.completed => (
        colors.surfaceContainerHighest,
        colors.onSurface.withValues(alpha: 0.72),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s8,
        vertical: AppSpace.s4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        status.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

const _tripWeekdays = ['Lun.', 'Mar.', 'Mer.', 'Jeu.', 'Ven.', 'Sam.', 'Dim.'];
const _tripMonths = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

String formatTripDate(DateTime date) {
  return '${date.day} ${_tripMonths[date.month - 1]} ${date.year}';
}

String formatTripTime(TimeOfDay time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '${hour}h$minute';
}

String formatTripDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  final weekday = _tripWeekdays[local.weekday - 1];
  final time = formatTripTime(TimeOfDay(hour: local.hour, minute: local.minute));
  return '$weekday ${formatTripDate(local)} · $time';
}

String formatTripPrice(double amount) {
  return '${amount.toStringAsFixed(2).replaceAll('.', ',')} €';
}

String formatTripDuration(int minutes) {
  if (minutes < 60) {
    return '$minutes min';
  }
  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  if (remainingMinutes == 0) {
    return '$hours h';
  }
  return '$hours h ${remainingMinutes.toString().padLeft(2, '0')}';
}

String formatTripDistance(double distanceKm) {
  return '${distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km';
}

String formatTripSeatsCompact(Trip trip) {
  if (trip.availableSeats == 0) {
    return 'Complet (0/${trip.offeredSeats})';
  }
  final unit = trip.availableSeats == 1 ? 'place libre' : 'places libres';
  return '${trip.availableSeats} $unit / ${trip.offeredSeats}';
}

String formatTripSeatsDetail(Trip trip) {
  final offeredUnit = trip.offeredSeats == 1 ? 'proposée' : 'proposées';
  if (trip.availableSeats == 0) {
    return 'Complet (0 sur ${trip.offeredSeats} $offeredUnit)';
  }
  final unit = trip.availableSeats == 1 ? 'place libre' : 'places libres';
  return '${trip.availableSeats} $unit sur ${trip.offeredSeats} $offeredUnit';
}
