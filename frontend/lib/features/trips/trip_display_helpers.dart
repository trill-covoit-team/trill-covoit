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

String formatTripDateTime(DateTime dateTime) {
  const weekdays = ['Lun.', 'Mar.', 'Mer.', 'Jeu.', 'Ven.', 'Sam.', 'Dim.'];
  const months = [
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

  final local = dateTime.toLocal();
  final weekday = weekdays[local.weekday - 1];
  final month = months[local.month - 1];
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');

  return '$weekday ${local.day} $month ${local.year} · ${hour}h$minute';
}

String formatTripPrice(double amount) {
  return '${amount.toStringAsFixed(2).replaceAll('.', ',')} €';
}

String formatTripSeatsCompact(Trip trip) {
  if (trip.availableSeats == 0) {
    return 'Complet (0/${trip.offeredSeats})';
  }
  final unit = trip.availableSeats == 1 ? 'place libre' : 'places libres';
  return '${trip.availableSeats} $unit / ${trip.offeredSeats}';
}
