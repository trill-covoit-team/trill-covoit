import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/core/widgets/app_error_state.dart';
import 'package:trill_covoit/features/trips/trip.dart';
import 'package:trill_covoit/features/trips/trip_detail_screen.dart';
import 'package:trill_covoit/features/trips/trip_display_helpers.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';

class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({super.key});

  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TripProvider>().loadMyTrips();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TripProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Mes trajets')),
      body: _buildBody(context, provider),
    );
  }

  Widget _buildBody(BuildContext context, TripProvider provider) {
    if (provider.isLoading && !provider.hasLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && !provider.hasLoaded) {
      return AppErrorState(
        message: provider.errorMessage!,
        onRetry: () => context.read<TripProvider>().loadMyTrips(),
      );
    }

    if (!provider.hasLoaded) {
      return const SizedBox.shrink();
    }

    return RefreshIndicator(
      onRefresh: () => context.read<TripProvider>().loadMyTrips(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpace.s16),
        children: [
          if (provider.errorMessage != null) ...[
            AppErrorBanner(message: provider.errorMessage!),
            const SizedBox(height: AppSpace.s16),
          ],
          if (provider.myTrips.isEmpty)
            const _EmptyState()
          else
            for (final trip in provider.myTrips) ...[
              _TripCard(
                trip: trip,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TripDetailScreen(tripId: trip.tripId),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpace.s12),
            ],
        ],
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  final Trip trip;
  final VoidCallback? onTap;

  const _TripCard({required this.trip, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatTripDateTime(trip.departureDatetime),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  TripStatusBadge(status: trip.status),
                ],
              ),
              const SizedBox(height: AppSpace.s12),
              _RouteLine(
                icon: Icons.trip_origin,
                iconColor: colors.primary,
                address: trip.departureAddress,
              ),
              const SizedBox(height: AppSpace.s8),
              _RouteLine(
                icon: Icons.place_outlined,
                iconColor: colors.secondary,
                address: trip.arrivalAddress,
              ),
              const SizedBox(height: AppSpace.s12),
              const Divider(),
              const SizedBox(height: AppSpace.s12),
              Row(
                children: [
                  Icon(Icons.event_seat_outlined, size: 16, color: muted),
                  const SizedBox(width: AppSpace.s4),
                  Expanded(
                    child: Text(
                      formatTripSeatsCompact(trip),
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ),
                  Text(
                    '${formatTripPrice(trip.pricePerSeat)} / place',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteLine extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String address;

  const _RouteLine({
    required this.icon,
    required this.iconColor,
    required this.address,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(
            address,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s24,
        vertical: AppSpace.s48,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.directions_car_outlined,
            size: 56,
            color: colors.onSurface.withValues(alpha: 0.4),
          ),
          const SizedBox(height: AppSpace.s16),
          Text(
            'Aucun trajet publié',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'Vos trajets en tant que conducteur apparaîtront ici dès que vous en publierez un.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface.withValues(alpha: 0.65),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
