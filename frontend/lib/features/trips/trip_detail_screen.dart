import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/core/widgets/app_error_state.dart';
import 'package:trill_covoit/features/trips/trip.dart';
import 'package:trill_covoit/features/trips/trip_display_helpers.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';
import 'package:trill_covoit/features/user/public_user.dart';
import 'package:trill_covoit/features/vehicles/vehicle.dart';

class TripDetailScreen extends StatefulWidget {
  final int tripId;
  final Trip? initialTrip;

  const TripDetailScreen({super.key, required this.tripId, this.initialTrip});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TripProvider>().loadTripDetail(widget.tripId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TripProvider>();
    final trip = provider.selectedTrip?.tripId == widget.tripId
        ? provider.selectedTrip
        : widget.initialTrip;

    return Scaffold(
      appBar: AppBar(title: const Text('Détail du trajet')),
      body: _buildBody(context, provider, trip),
    );
  }

  Widget _buildBody(BuildContext context, TripProvider provider, Trip? trip) {
    if (provider.isLoadingDetail && trip == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.detailErrorMessage != null && trip == null) {
      return AppErrorState(
        message: provider.detailErrorMessage!,
        onRetry: () =>
            context.read<TripProvider>().loadTripDetail(widget.tripId),
      );
    }

    if (trip == null) {
      return const SizedBox.shrink();
    }

    return RefreshIndicator(
      onRefresh: () =>
          context.read<TripProvider>().loadTripDetail(widget.tripId),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s24,
        ),
        children: [
          if (provider.detailErrorMessage != null) ...[
            AppErrorBanner(message: provider.detailErrorMessage!),
            const SizedBox(height: AppSpace.s16),
          ],
          _HeaderRow(trip: trip),
          const SizedBox(height: AppSpace.s24),
          // Section carte.
          _ItinerarySection(trip: trip),
          const SizedBox(height: AppSpace.s24),
          const Divider(),
          const SizedBox(height: AppSpace.s24),
          _PricingSection(trip: trip),
          const SizedBox(height: AppSpace.s24),
          const Divider(),
          const SizedBox(height: AppSpace.s24),
          _DriverAndVehicleSection(driver: trip.driver, vehicle: trip.vehicle),
          // Les actions conducteur (modifier/annuler) et passager.
          const SizedBox(height: AppSpace.s24),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  final Trip trip;

  const _HeaderRow({required this.trip});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            formatTripDateTime(trip.departureDatetime),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        TripStatusBadge(status: trip.status),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        color: colors.onSurface.withValues(alpha: 0.7),
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _ItinerarySection extends StatelessWidget {
  final Trip trip;

  const _ItinerarySection({required this.trip});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AddressStop(
          icon: Icons.trip_origin,
          iconColor: colors.primary,
          label: 'Départ',
          address: trip.departureAddress,
        ),
        Padding(
          padding: const EdgeInsets.only(left: 9, top: 4, bottom: 4),
          child: Container(width: 2, height: 18, color: colors.outline),
        ),
        _AddressStop(
          icon: Icons.place_outlined,
          iconColor: colors.secondary,
          label: 'Arrivée',
          address: trip.arrivalAddress,
        ),
        const SizedBox(height: AppSpace.s16),
        Wrap(
          spacing: AppSpace.s16,
          runSpacing: AppSpace.s8,
          children: [
            _MetricItem(
              icon: Icons.straighten_outlined,
              label: formatTripDistance(trip.distanceKm),
              color: muted,
            ),
            _MetricItem(
              icon: Icons.schedule_outlined,
              label: formatTripDuration(trip.durationMinutes),
              color: muted,
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        _MetricItem(
          icon: Icons.event_seat_outlined,
          label: formatTripSeatsDetail(trip),
          color: theme.colorScheme.onSurface,
        ),
      ],
    );
  }
}

class _AddressStop extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String address;

  const _AddressStop({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.address,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 20, color: iconColor),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(color: muted),
              ),
              const SizedBox(height: 2),
              Text(
                address,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MetricItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpace.s4),
        Flexible(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _PricingSection extends StatelessWidget {
  final Trip trip;

  const _PricingSection({required this.trip});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Partage de frais'),
        const SizedBox(height: AppSpace.s12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Participation par place',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            Text(
              formatTripPrice(trip.pricePerSeat),
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Coût total estimé',
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ),
            Text(
              formatTripPrice(trip.estimatedTotalCost),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: muted),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  trip.pricingRule,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DriverAndVehicleSection extends StatelessWidget {
  final PublicUser driver;
  final Vehicle vehicle;

  const _DriverAndVehicleSection({required this.driver, required this.vehicle});

  static const _frenchMonths = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  String _formatMemberSince(DateTime date) {
    final local = date.toLocal();
    return '${_frenchMonths[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);
    final bio = driver.bio?.trim();
    final photoUrl = driver.photoUrl?.trim();

    Widget fallbackAvatar() => CircleAvatar(
      radius: 24,
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSecondaryContainer,
      child: Text(
        driver.initials,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final avatar = (photoUrl == null || photoUrl.isEmpty)
        ? fallbackAvatar()
        : ClipOval(
            child: Image.network(
              photoUrl,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallbackAvatar(),
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Conducteur'),
        const SizedBox(height: AppSpace.s12),
        Row(
          children: [
            avatar,
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    driver.displayName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Membre depuis ${_formatMemberSince(driver.createdAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (bio != null && bio.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s12),
          Text(
            bio,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface.withValues(alpha: 0.8),
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: AppSpace.s16),
        Row(
          children: [
            Icon(Icons.directions_car_outlined, size: 18, color: muted),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                vehicle.displayName,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
