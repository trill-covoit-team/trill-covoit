import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/location/address_autocomplete_field.dart';
import 'package:trill_covoit/core/location/address_suggestion.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/core/widgets/app_error_state.dart';
import 'package:trill_covoit/features/trips/trip_detail_screen.dart';
import 'package:trill_covoit/features/trips/trip_display_helpers.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';
import 'package:trill_covoit/features/vehicles/vehicle.dart';
import 'package:trill_covoit/features/vehicles/vehicle_form_screen.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';

class CreateTripScreen extends StatefulWidget {
  final DateTime Function()? nowProvider;

  const CreateTripScreen({super.key, this.nowProvider});

  @override
  State<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends State<CreateTripScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _departureController = TextEditingController();
  final _arrivalController = TextEditingController();

  AddressSuggestion? _departure;
  AddressSuggestion? _arrival;
  DateTime? _departureDate;
  TimeOfDay? _departureTime;
  int? _selectedVehicleId;
  int _offeredSeats = 1;
  bool _hasSubmitted = false;

  DateTime get _now => (widget.nowProvider ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TripProvider>().clearSubmitError();
      final vehicleProvider = context.read<VehicleProvider>();
      if (!vehicleProvider.hasLoaded) {
        vehicleProvider.loadVehicles();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _departureController.dispose();
    _arrivalController.dispose();
    super.dispose();
  }

  Vehicle? _resolveSelectedVehicle(List<Vehicle> vehicles) {
    if (vehicles.isEmpty) return null;
    return vehicles.where((v) => v.vehicleId == _selectedVehicleId).firstOrNull ?? vehicles.first;
  }

  DateTime? get _combinedDepartureDateTime {
    final date = _departureDate;
    final time = _departureTime;
    if (date == null || time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  String? _validateDateTime() {
    final combined = _combinedDepartureDateTime;
    if (combined == null) {
      return "La date et l'heure de départ sont obligatoires.";
    }
    if (!combined.isAfter(_now)) {
      return "La date et l'heure de départ doivent être dans le futur.";
    }
    return null;
  }

  bool _isSameLocation(AddressSuggestion a, AddressSuggestion b) {
    return a.label == b.label || (a.lat == b.lat && a.lng == b.lng);
  }

  void _clearSubmitError() => context.read<TripProvider>().clearSubmitError();

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: AppMotion.fast,
      curve: AppMotion.curve,
    );
  }

  Future<void> _openAddVehicle() async {
    final previousIds = context.read<VehicleProvider>().vehicles.map((v) => v.vehicleId).toSet();

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const VehicleFormScreen()),
    );

    if (!mounted) return;
    final added = context
        .read<VehicleProvider>()
        .vehicles
        .where((v) => !previousIds.contains(v.vehicleId))
        .firstOrNull;

    if (added != null) {
      setState(() {
        _selectedVehicleId = added.vehicleId;
        _offeredSeats = _offeredSeats.clamp(1, added.passengerCapacity);
      });
      _clearSubmitError();
    }
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(_now);
    final initial = _departureDate != null && !_departureDate!.isBefore(today)
        ? _departureDate!
        : today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );

    if (picked == null || !mounted) return;
    _clearSubmitError();
    setState(() => _departureDate = DateUtils.dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final initial = _departureTime ?? TimeOfDay.fromDateTime(_now.add(const Duration(hours: 1)));
    final picked = await showTimePicker(context: context, initialTime: initial);

    if (picked == null || !mounted) return;
    _clearSubmitError();
    setState(() => _departureTime = picked);
  }

  void _resetForm(List<Vehicle> vehicles) {
    _departureController.clear();
    _arrivalController.clear();
    final selected = _resolveSelectedVehicle(vehicles);
    setState(() {
      _departure = null;
      _arrival = null;
      _departureDate = null;
      _departureTime = null;
      _offeredSeats = 1;
      _selectedVehicleId = selected?.vehicleId;
      _hasSubmitted = false;
    });
    _formKey.currentState?.reset();
  }

  Future<void> _submit(Vehicle selectedVehicle) async {
    if (!_hasSubmitted) {
      setState(() => _hasSubmitted = true);
    }

    final formValid = _formKey.currentState?.validate() ?? false;
    final dateTimeError = _validateDateTime();
    if (!formValid || dateTimeError != null) {
      _scrollToTop();
      return;
    }

    final created = await context.read<TripProvider>().createTrip(
      vehicleId: selectedVehicle.vehicleId,
      departureAddress: _departure!.label,
      departureLat: _departure!.lat,
      departureLng: _departure!.lng,
      arrivalAddress: _arrival!.label,
      arrivalLat: _arrival!.lat,
      arrivalLng: _arrival!.lng,
      departureDatetime: _combinedDepartureDateTime!,
      offeredSeats: _offeredSeats.clamp(1, selectedVehicle.passengerCapacity),
    );

    if (!mounted) return;
    if (created == null) {
      _scrollToTop();
      return;
    }

    _resetForm(context.read<VehicleProvider>().vehicles);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TripDetailScreen(tripId: created.tripId, initialTrip: created),
      ),
    );
  }

  String? _firstFieldError(Map<String, dynamic>? fieldErrors, List<String> keys) {
    if (fieldErrors == null) return null;
    for (final key in keys) {
      final value = fieldErrors[key];
      if (value is String && value.trim().isNotEmpty) return value;
    }
    return null;
  }

  Widget _sectionTitle(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _fieldError(BuildContext context, String message) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s8, left: AppSpace.s12, right: AppSpace.s12),
      child: Text(
        message,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vehicleProvider = context.watch<VehicleProvider>();
    final tripProvider = context.watch<TripProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Publier un trajet')),
      body: _buildBody(context, vehicleProvider, tripProvider),
    );
  }

  Widget _buildBody(
    BuildContext context,
    VehicleProvider vehicleProvider,
    TripProvider tripProvider,
  ) {
    if (vehicleProvider.isLoading && !vehicleProvider.hasLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    if (vehicleProvider.errorMessage != null && !vehicleProvider.hasLoaded) {
      return AppErrorState(
        message: vehicleProvider.errorMessage!,
        onRetry: () => context.read<VehicleProvider>().loadVehicles(),
      );
    }

    if (!vehicleProvider.hasLoaded) {
      return const SizedBox.shrink();
    }

    if (vehicleProvider.vehicles.isEmpty) {
      return _NoVehicleState(onAddVehicle: _openAddVehicle);
    }

    final vehicles = vehicleProvider.vehicles;
    final selectedVehicle = _resolveSelectedVehicle(vehicles)!;
    final seats = _offeredSeats.clamp(1, selectedVehicle.passengerCapacity);
    final isSubmitting = tripProvider.isSubmitting;
    final fieldErrors = tripProvider.fieldErrors;
    final colors = Theme.of(context).colorScheme;

    final departureError = _firstFieldError(fieldErrors, const [
      'departureAddress',
      'departureLat',
      'departureLng',
    ]);
    final arrivalError = _firstFieldError(fieldErrors, const [
      'arrivalAddress',
      'arrivalLat',
      'arrivalLng',
    ]);
    final dateTimeError =
        _firstFieldError(fieldErrors, const ['departureDatetime']) ??
        (_hasSubmitted ? _validateDateTime() : null);
    final vehicleError = _firstFieldError(fieldErrors, const ['vehicleId']);
    final seatsError = _firstFieldError(fieldErrors, const ['offeredSeats']);

    return Form(
      key: _formKey,
      autovalidateMode: _hasSubmitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.all(AppSpace.s16),
        children: [
          if (tripProvider.submitErrorMessage != null) ...[
            AppErrorBanner(message: tripProvider.submitErrorMessage!),
            const SizedBox(height: AppSpace.s16),
          ],
          _sectionTitle(context, 'Itinéraire'),
          const SizedBox(height: AppSpace.s12),
          AddressAutocompleteField(
            controller: _departureController,
            selectedSuggestion: _departure,
            enabled: !isSubmitting,
            labelText: 'Adresse de départ',
            hintText: 'Ex. Place de la Mairie, Tournefeuille',
            prefixIcon: Icons.trip_origin,
            prefixIconColor: colors.primary,
            errorText: departureError,
            onSuggestionSelected: (suggestion) {
              _clearSubmitError();
              setState(() => _departure = suggestion);
              if (_hasSubmitted) _formKey.currentState?.validate();
            },
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return "L'adresse de départ est obligatoire.";
              }
              if (_departure == null) {
                return 'Sélectionnez une adresse de départ dans la liste.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpace.s12),
          AddressAutocompleteField(
            controller: _arrivalController,
            selectedSuggestion: _arrival,
            enabled: !isSubmitting,
            labelText: "Adresse d'arrivée",
            hintText: 'Ex. Gare Matabiau ou IUT Rangueil',
            prefixIcon: Icons.place_outlined,
            prefixIconColor: colors.secondary,
            errorText: arrivalError,
            textInputAction: TextInputAction.done,
            onSuggestionSelected: (suggestion) {
              _clearSubmitError();
              setState(() => _arrival = suggestion);
              if (_hasSubmitted) _formKey.currentState?.validate();
            },
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return "L'adresse d'arrivée est obligatoire.";
              }
              if (_arrival == null) {
                return "Sélectionnez une adresse d'arrivée dans la liste.";
              }
              if (_departure != null && _isSameLocation(_departure!, _arrival!)) {
                return "Le départ et l'arrivée doivent être distincts.";
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpace.s24),
          _sectionTitle(context, 'Départ'),
          const SizedBox(height: AppSpace.s12),
          Row(
            children: [
              Expanded(
                child: _PickerField(
                  label: 'Date',
                  value: _departureDate != null ? formatTripDate(_departureDate!) : null,
                  placeholder: 'Choisir une date',
                  icon: Icons.calendar_today_outlined,
                  hasError: dateTimeError != null,
                  onTap: isSubmitting ? null : _pickDate,
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: _PickerField(
                  label: 'Heure',
                  value: _departureTime != null ? formatTripTime(_departureTime!) : null,
                  placeholder: 'Choisir une heure',
                  icon: Icons.schedule_outlined,
                  hasError: dateTimeError != null,
                  onTap: isSubmitting ? null : _pickTime,
                ),
              ),
            ],
          ),
          if (dateTimeError != null) _fieldError(context, dateTimeError),
          const SizedBox(height: AppSpace.s24),
          Row(
            children: [
              Expanded(child: _sectionTitle(context, 'Véhicule et places')),
              TextButton.icon(
                onPressed: isSubmitting ? null : _openAddVehicle,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Ajouter'),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          InputDecorator(
            decoration: InputDecoration(
              labelText: 'Véhicule',
              prefixIcon: const Icon(Icons.directions_car_outlined),
              errorText: vehicleError,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s12,
                vertical: AppSpace.s4,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                value: selectedVehicle.vehicleId,
                onChanged: isSubmitting
                    ? null
                    : (vehicleId) {
                        if (vehicleId == null) return;
                        final next = vehicles.firstWhere((v) => v.vehicleId == vehicleId);
                        _clearSubmitError();
                        setState(() {
                          _selectedVehicleId = next.vehicleId;
                          _offeredSeats = _offeredSeats.clamp(1, next.passengerCapacity);
                        });
                      },
                items: [
                  for (final vehicle in vehicles)
                    DropdownMenuItem<int>(
                      value: vehicle.vehicleId,
                      child: Text(
                        '${vehicle.displayName} (${vehicle.passengerCapacity} ${vehicle.passengerCapacity == 1 ? 'place' : 'places'})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          _SeatsStepper(
            seats: seats,
            maxSeats: selectedVehicle.passengerCapacity,
            enabled: !isSubmitting,
            hasError: seatsError != null,
            onChanged: (nextSeats) {
              _clearSubmitError();
              setState(() => _offeredSeats = nextSeats);
            },
          ),
          if (seatsError != null) _fieldError(context, seatsError),
          // Encart d'estimation de distance et frais (POST /trips/estimate — US 6.2).
          const SizedBox(height: AppSpace.s24),
          FilledButton(
            onPressed: isSubmitting ? null : () => _submit(selectedVehicle),
            child: isSubmitting
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: colors.onPrimary),
                  )
                : const Text('Publier le trajet'),
          ),
          const SizedBox(height: AppSpace.s16),
        ],
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  final String label;
  final String? value;
  final String placeholder;
  final IconData icon;
  final bool hasError;
  final VoidCallback? onTap;

  const _PickerField({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.icon,
    required this.hasError,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 18),
          enabledBorder: hasError
              ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: BorderSide(color: colors.error),
                )
              : null,
        ),
        child: Text(
          value ?? placeholder,
          overflow: TextOverflow.ellipsis,
          style: value != null
              ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)
              : theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface.withValues(alpha: 0.6),
                ),
        ),
      ),
    );
  }
}

class _SeatsStepper extends StatelessWidget {
  final int seats;
  final int maxSeats;
  final bool enabled;
  final bool hasError;
  final ValueChanged<int> onChanged;

  const _SeatsStepper({
    required this.seats,
    required this.maxSeats,
    required this.enabled,
    required this.hasError,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: hasError ? colors.error : colors.outline),
      ),
      child: Row(
        children: [
          Icon(Icons.event_seat_outlined, size: 20, color: muted),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Places proposées',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                ),
                Text(
                  'Max. $maxSeats ${maxSeats == 1 ? 'place' : 'places'}',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            tooltip: 'Diminuer le nombre de places',
            onPressed: enabled && seats > 1 ? () => onChanged(seats - 1) : null,
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$seats',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Augmenter le nombre de places',
            onPressed: enabled && seats < maxSeats ? () => onChanged(seats + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _NoVehicleState extends StatelessWidget {
  final VoidCallback onAddVehicle;

  const _NoVehicleState({required this.onAddVehicle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.s16),
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.directions_car_outlined,
                size: 36,
                color: colors.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: AppSpace.s16),
            Text(
              'Aucun véhicule enregistré',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.s8),
            Text(
              'Ajoutez d’abord un véhicule pour pouvoir publier un trajet en covoiturage.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface.withValues(alpha: 0.65),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.s24),
            FilledButton.icon(
              onPressed: onAddVehicle,
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un véhicule'),
            ),
          ],
        ),
      ),
    );
  }
}
