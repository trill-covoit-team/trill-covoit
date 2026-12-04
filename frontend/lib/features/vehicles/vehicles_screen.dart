import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/core/widgets/app_error_state.dart';
import 'package:trill_covoit/features/vehicles/vehicle.dart';
import 'package:trill_covoit/features/vehicles/vehicle_form_screen.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';

class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<VehicleProvider>().loadVehicles();
    });
  }

  Future<void> _confirmAndDelete(Vehicle vehicle) async {
    final colors = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer ce véhicule ?'),
        content: Text(
          'Voulez-vous vraiment supprimer ${vehicle.displayName} ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<VehicleProvider>();
    final ok = await provider.deleteVehicle(vehicle.vehicleId);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Véhicule supprimé.'
              : (provider.submitErrorMessage ??
                    'Impossible de supprimer le véhicule.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Mes véhicules')),
      body: _buildBody(context, provider),
      floatingActionButton: provider.hasLoaded
          ? FloatingActionButton.extended(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const VehicleFormScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Ajouter'),
            )
          : null,
    );
  }

  Widget _buildBody(BuildContext context, VehicleProvider provider) {
    if (provider.isLoading && !provider.hasLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && !provider.hasLoaded) {
      return AppErrorState(
        message: provider.errorMessage!,
        onRetry: () => context.read<VehicleProvider>().loadVehicles(),
      );
    }

    if (!provider.hasLoaded) {
      return const SizedBox.shrink();
    }

    return RefreshIndicator(
      onRefresh: () => context.read<VehicleProvider>().loadVehicles(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s16,
          AppSpace.s16,
          AppSpace.s16,
          88,
        ),
        children: [
          if (provider.errorMessage != null) ...[
            AppErrorBanner(message: provider.errorMessage!),
            const SizedBox(height: AppSpace.s16),
          ],
          if (provider.vehicles.isEmpty)
            const _EmptyState()
          else
            for (final vehicle in provider.vehicles) ...[
              _VehicleCard(
                vehicle: vehicle,
                onEdit: provider.isSubmitting
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => VehicleFormScreen(vehicle: vehicle),
                          ),
                        );
                      },
                onDelete: provider.isSubmitting
                    ? null
                    : () => _confirmAndDelete(vehicle),
              ),
              const SizedBox(height: AppSpace.s12),
            ],
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  final Vehicle vehicle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _VehicleCard({
    required this.vehicle,
    required this.onEdit,
    required this.onDelete,
  });

  String get _capacityLabel {
    final seats = vehicle.passengerCapacity;
    return seats == 1 ? '1 place passager' : '$seats places passagers';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s8,
        ),
        leading: CircleAvatar(
          backgroundColor: colors.secondaryContainer,
          foregroundColor: colors.onSecondaryContainer,
          child: const Icon(Icons.directions_car_outlined),
        ),
        title: Text(
          vehicle.displayName,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: AppSpace.s4),
          child: Row(
            children: [
              Icon(
                Icons.event_seat_outlined,
                size: 16,
                color: colors.onSurface.withValues(alpha: 0.65),
              ),
              const SizedBox(width: AppSpace.s4),
              Text(
                _capacityLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Modifier le véhicule',
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              color: colors.error,
              tooltip: 'Supprimer le véhicule',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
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
            'Aucun véhicule enregistré',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'Ajoutez un véhicule pour pouvoir proposer des trajets en covoiturage.',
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
