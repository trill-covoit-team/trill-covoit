import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/location/address_autocomplete_field.dart';
import 'package:trill_covoit/core/location/address_suggestion.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/trips/trip.dart';
import 'package:trill_covoit/features/trips/trip_detail_screen.dart';
import 'package:trill_covoit/features/trips/trip_display_helpers.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';

class SearchTripsScreen extends StatefulWidget {
  final DateTime Function()? nowProvider;

  const SearchTripsScreen({super.key, this.nowProvider});

  @override
  State<SearchTripsScreen> createState() => _SearchTripsScreenState();
}

class _SearchTripsScreenState extends State<SearchTripsScreen> {
  static const List<int> _marginOptions = [15, 30, 60, 120];
  static const List<double?> _radiusOptions = [null, 1.0, 2.0, 5.0, 10.0, 20.0];
  static const int _maxMinSeats = 8;

  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _departureController = TextEditingController();
  final _arrivalController = TextEditingController();
  final _maxPriceController = TextEditingController();

  AddressSuggestion? _departure;
  AddressSuggestion? _arrival;
  DateTime? _date;
  TimeOfDay? _departureTime;
  int _timeMarginMinutes = 60;
  int _minSeats = 1;
  double? _radiusKm;
  bool _showFilters = false;
  bool _hasSubmitted = false;

  DateTime get _now => (widget.nowProvider ?? DateTime.now)();

  @override
  void dispose() {
    _scrollController.dispose();
    _departureController.dispose();
    _arrivalController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  void _clearSearchError() => context.read<TripProvider>().clearSearchError();

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: AppMotion.fast,
      curve: AppMotion.curve,
    );
  }

  double? _parseMaxPrice(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  String? _validateDate() {
    if (_date == null) {
      return 'La date du trajet est obligatoire.';
    }
    return null;
  }

  String? _validateMaxPrice(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    final parsed = _parseMaxPrice(trimmed);
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      return 'Entrez un prix maximal valide (supérieur ou égal à 0).';
    }
    return null;
  }

  int get _activeOptionalFiltersCount {
    var count = 0;
    if (_minSeats > 1) count++;
    if (_maxPriceController.text.trim().isNotEmpty) count++;
    if (_radiusKm != null) count++;
    return count;
  }

  bool get _hasAnyInput {
    return _departure != null ||
        _arrival != null ||
        _departureController.text.isNotEmpty ||
        _arrivalController.text.isNotEmpty ||
        _date != null ||
        _departureTime != null ||
        _minSeats > 1 ||
        _maxPriceController.text.isNotEmpty ||
        _radiusKm != null;
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(_now);
    final initial = _date != null && !_date!.isBefore(today) ? _date! : today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );

    if (picked == null || !mounted) return;
    _clearSearchError();
    setState(() => _date = DateUtils.dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final initial = _departureTime ?? const TimeOfDay(hour: 8, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);

    if (picked == null || !mounted) return;
    _clearSearchError();
    setState(() => _departureTime = picked);
  }

  void _clearTime() {
    _clearSearchError();
    setState(() {
      _departureTime = null;
      _timeMarginMinutes = 60;
    });
  }

  void _resetAll() {
    _departureController.clear();
    _arrivalController.clear();
    _maxPriceController.clear();
    setState(() {
      _departure = null;
      _arrival = null;
      _date = null;
      _departureTime = null;
      _timeMarginMinutes = 60;
      _minSeats = 1;
      _radiusKm = null;
      _hasSubmitted = false;
    });
    _formKey.currentState?.reset();
    context.read<TripProvider>().resetSearch();
  }

  Future<void> _submit() async {
    if (!_hasSubmitted) {
      setState(() => _hasSubmitted = true);
    }

    final formValid = _formKey.currentState?.validate() ?? false;
    final dateError = _validateDate();
    final maxPriceError = _validateMaxPrice(_maxPriceController.text);
    if (!formValid || dateError != null || maxPriceError != null) {
      if (maxPriceError != null && !_showFilters) {
        setState(() => _showFilters = true);
      }
      _scrollToTop();
      return;
    }

    FocusScope.of(context).unfocus();

    final ok = await context.read<TripProvider>().searchTrips(
      departureLat: _departure!.lat,
      departureLng: _departure!.lng,
      arrivalLat: _arrival!.lat,
      arrivalLng: _arrival!.lng,
      date: _date!,
      departureHour: _departureTime?.hour,
      departureMinute: _departureTime?.minute,
      timeMarginMinutes: _departureTime != null ? _timeMarginMinutes : null,
      radiusKm: _radiusKm,
      maxPrice: _parseMaxPrice(_maxPriceController.text),
      minSeats: _minSeats > 1 ? _minSeats : null,
    );

    if (!mounted) return;
    if (!ok) {
      _scrollToTop();
    }
  }

  String? _firstFieldError(Map<String, dynamic>? fieldErrors, List<String> keys) {
    if (fieldErrors == null) return null;
    for (final key in keys) {
      final value = fieldErrors[key];
      if (value is String && value.trim().isNotEmpty) return value;
    }
    return null;
  }

  String _formatMarginLabel(int minutes) {
    if (minutes < 60) return '±$minutes min';
    final hours = minutes ~/ 60;
    return '±$hours h';
  }

  String _formatRadiusLabel(double? km) {
    if (km == null) return 'Auto';
    return '${km.toStringAsFixed(0)} km';
  }

  @override
  Widget build(BuildContext context) {
    final tripProvider = context.watch<TripProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isSearching = tripProvider.isSearching;
    final fieldErrors = tripProvider.searchFieldErrors;

    final departureError = _firstFieldError(fieldErrors, const ['departureLat', 'departureLng']);
    final arrivalError = _firstFieldError(fieldErrors, const ['arrivalLat', 'arrivalLng']);
    final dateError =
        _firstFieldError(fieldErrors, const ['date']) ??
        (_hasSubmitted ? _validateDate() : null);
    final timeError = _firstFieldError(fieldErrors, const ['departureTime', 'timeMarginMinutes']);
    final maxPriceError = _firstFieldError(fieldErrors, const ['maxPrice']);
    final minSeatsError = _firstFieldError(fieldErrors, const ['minSeats']);
    final radiusError = _firstFieldError(fieldErrors, const ['radiusKm']);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rechercher un trajet'),
        actions: [
          if (_hasAnyInput || tripProvider.hasSearched)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Réinitialiser la recherche',
              onPressed: isSearching ? null : _resetAll,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: _hasSubmitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.all(AppSpace.s16),
          children: [
            if (tripProvider.searchErrorMessage != null) ...[
              AppErrorBanner(message: tripProvider.searchErrorMessage!),
              const SizedBox(height: AppSpace.s16),
            ],
            AddressAutocompleteField(
              controller: _departureController,
              selectedSuggestion: _departure,
              enabled: !isSearching,
              labelText: 'Départ',
              hintText: 'Ex. Place de la Mairie, Tournefeuille',
              prefixIcon: Icons.trip_origin,
              prefixIconColor: colors.primary,
              errorText: departureError,
              onSuggestionSelected: (suggestion) {
                _clearSearchError();
                setState(() => _departure = suggestion);
                if (_hasSubmitted) _formKey.currentState?.validate();
              },
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Le point de départ est obligatoire.';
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
              enabled: !isSearching,
              labelText: 'Arrivée',
              hintText: 'Ex. Gare Matabiau ou IUT Rangueil',
              prefixIcon: Icons.place_outlined,
              prefixIconColor: colors.secondary,
              errorText: arrivalError,
              textInputAction: TextInputAction.done,
              onSuggestionSelected: (suggestion) {
                _clearSearchError();
                setState(() => _arrival = suggestion);
                if (_hasSubmitted) _formKey.currentState?.validate();
              },
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return "Le point d'arrivée est obligatoire.";
                }
                if (_arrival == null) {
                  return "Sélectionnez une adresse d'arrivée dans la liste.";
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _SearchPickerField(
                    label: 'Date',
                    value: _date != null ? formatTripDate(_date!) : null,
                    placeholder: 'Sélectionner',
                    icon: Icons.calendar_today_outlined,
                    hasError: dateError != null,
                    onTap: isSearching ? null : _pickDate,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: _SearchPickerField(
                    label: 'Heure',
                    value: _departureTime != null ? formatTripTime(_departureTime!) : null,
                    placeholder: 'Optionnel',
                    icon: Icons.schedule_outlined,
                    hasError: timeError != null,
                    onTap: isSearching ? null : _pickTime,
                    onClear: _departureTime != null && !isSearching ? _clearTime : null,
                  ),
                ),
              ],
            ),
            if (dateError != null) _fieldErrorText(context, dateError),
            if (timeError != null) _fieldErrorText(context, timeError),
            if (_departureTime != null) ...[
              const SizedBox(height: AppSpace.s12),
              Text(
                'Marge horaire',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurface.withValues(alpha: 0.72),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Wrap(
                spacing: AppSpace.s8,
                runSpacing: AppSpace.s4,
                children: [
                  for (final margin in _marginOptions)
                    ChoiceChip(
                      label: Text(_formatMarginLabel(margin)),
                      selected: _timeMarginMinutes == margin,
                      onSelected: isSearching
                          ? null
                          : (selected) {
                              if (!selected) return;
                              _clearSearchError();
                              setState(() => _timeMarginMinutes = margin);
                            },
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpace.s12),
            _buildOptionalFiltersToggle(context),
            if (_showFilters) ...[
              const SizedBox(height: AppSpace.s12),
              _buildOptionalFiltersPanel(
                context,
                isSearching: isSearching,
                maxPriceError: maxPriceError,
                minSeatsError: minSeatsError,
                radiusError: radiusError,
              ),
            ],
            const SizedBox(height: AppSpace.s16),
            FilledButton.icon(
              key: const ValueKey('search-trips-submit'),
              onPressed: isSearching ? null : _submit,
              icon: isSearching
                  ? SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: colors.onPrimary),
                    )
                  : const Icon(Icons.search),
              label: const Text('Rechercher'),
            ),
            const SizedBox(height: AppSpace.s24),
            _buildResultsSection(context, tripProvider),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionalFiltersToggle(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final activeCount = _activeOptionalFiltersCount;

    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        key: const ValueKey('search-toggle-filters'),
        onPressed: () => setState(() => _showFilters = !_showFilters),
        icon: Icon(_showFilters ? Icons.expand_less : Icons.tune, size: 18),
        label: Text(
          activeCount > 0 ? 'Filtres optionnels ($activeCount)' : 'Filtres optionnels',
          style: theme.textTheme.labelLarge?.copyWith(color: colors.primary),
        ),
      ),
    );
  }

  Widget _buildOptionalFiltersPanel(
    BuildContext context, {
    required bool isSearching,
    required String? maxPriceError,
    required String? minSeatsError,
    required String? radiusError,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);

    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('search-max-price-field'),
            controller: _maxPriceController,
            enabled: !isSearching,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Prix maximal par passager (€)',
              hintText: 'Ex. 5,00',
              prefixIcon: const Icon(Icons.euro_outlined, size: 18),
              errorText: maxPriceError,
            ),
            onChanged: (_) {
              _clearSearchError();
              setState(() {});
            },
            validator: _validateMaxPrice,
          ),
          const SizedBox(height: AppSpace.s12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s4),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: minSeatsError != null ? colors.error : colors.outline),
            ),
            child: Row(
              children: [
                Icon(Icons.event_seat_outlined, size: 18, color: muted),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text(
                    'Places minimales',
                    style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  tooltip: 'Diminuer le nombre minimal de places',
                  onPressed: !isSearching && _minSeats > 1
                      ? () {
                          _clearSearchError();
                          setState(() => _minSeats--);
                        }
                      : null,
                ),
                SizedBox(
                  width: 24,
                  child: Text(
                    '$_minSeats',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: 'Augmenter le nombre minimal de places',
                  onPressed: !isSearching && _minSeats < _maxMinSeats
                      ? () {
                          _clearSearchError();
                          setState(() => _minSeats++);
                        }
                      : null,
                ),
              ],
            ),
          ),
          if (minSeatsError != null) _fieldErrorText(context, minSeatsError),
          const SizedBox(height: AppSpace.s12),
          Text(
            'Rayon autour du départ et de l’arrivée',
            style: theme.textTheme.labelMedium?.copyWith(color: muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s4,
            children: [
              for (final option in _radiusOptions)
                ChoiceChip(
                  label: Text(_formatRadiusLabel(option)),
                  selected: _radiusKm == option,
                  onSelected: isSearching
                      ? null
                      : (selected) {
                          if (!selected) return;
                          _clearSearchError();
                          setState(() => _radiusKm = option);
                        },
                ),
            ],
          ),
          if (radiusError != null) _fieldErrorText(context, radiusError),
        ],
      ),
    );
  }

  Widget _buildResultsSection(BuildContext context, TripProvider tripProvider) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (tripProvider.isSearching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpace.s32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (!tripProvider.hasSearched) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.route_outlined, size: 48, color: colors.onSurface.withValues(alpha: 0.35)),
            const SizedBox(height: AppSpace.s12),
            Text(
              'Indiquez votre départ, votre arrivée et une date pour trouver un covoiturage.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface.withValues(alpha: 0.65),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final results = tripProvider.searchResults;
    if (results.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_outlined, size: 52, color: colors.onSurface.withValues(alpha: 0.4)),
            const SizedBox(height: AppSpace.s12),
            Text(
              'Aucun trajet ne correspond à votre recherche',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.s8),
            Text(
              'Essayez d’ajuster la date, la marge horaire ou vos filtres.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface.withValues(alpha: 0.65),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final countLabel = results.length == 1
        ? '1 trajet trouvé'
        : '${results.length} trajets trouvés';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          countLabel,
          style: theme.textTheme.titleSmall?.copyWith(
            color: colors.onSurface.withValues(alpha: 0.72),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        for (final trip in results) ...[
          _SearchResultCard(
            trip: trip,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TripDetailScreen(tripId: trip.tripId, initialTrip: trip),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpace.s12),
        ],
      ],
    );
  }

  Widget _fieldErrorText(BuildContext context, String message) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s8, left: AppSpace.s12, right: AppSpace.s12),
      child: Text(
        message,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
      ),
    );
  }
}

class _SearchPickerField extends StatelessWidget {
  final String label;
  final String? value;
  final String placeholder;
  final IconData icon;
  final bool hasError;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  const _SearchPickerField({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.icon,
    required this.hasError,
    required this.onTap,
    this.onClear,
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
          prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s16),
          suffixIcon: onClear != null
              ? IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  tooltip: "Effacer l'heure",
                  onPressed: onClear,
                )
              : null,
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

class _SearchResultCard extends StatelessWidget {
  final Trip trip;
  final VoidCallback onTap;

  const _SearchResultCard({required this.trip, required this.onTap});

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
                      style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Text(
                    '${formatTripPrice(trip.pricePerSeat)} / place',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: colors.secondaryContainer,
                    child: Text(
                      trip.driver.initials,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      trip.driver.displayName,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Icon(Icons.event_seat_outlined, size: 16, color: muted),
                  const SizedBox(width: AppSpace.s4),
                  Text(
                    formatTripSeatsCompact(trip),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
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
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
