import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/location/address_suggestion.dart';
import 'package:trill_covoit/core/location/geocoding_service.dart';
import 'package:trill_covoit/core/theme/tokens.dart';

class AddressAutocompleteField extends StatefulWidget {
  final TextEditingController controller;
  final GeocodingService? geocodingService;
  final AddressSuggestion? selectedSuggestion;
  final ValueChanged<AddressSuggestion?> onSuggestionSelected;
  final String labelText;
  final String? hintText;
  final IconData? prefixIcon;
  final Color? prefixIconColor;
  final String? errorText;
  final String? Function(String?)? validator;
  final bool enabled;
  final TextInputAction textInputAction;

  const AddressAutocompleteField({
    super.key,
    required this.controller,
    this.geocodingService,
    required this.selectedSuggestion,
    required this.onSuggestionSelected,
    required this.labelText,
    this.hintText,
    this.prefixIcon,
    this.prefixIconColor,
    this.errorText,
    this.validator,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
  });

  @override
  State<AddressAutocompleteField> createState() => _AddressAutocompleteFieldState();
}

class _AddressAutocompleteFieldState extends State<AddressAutocompleteField> {
  static const Duration _debounceDuration = Duration(milliseconds: 350);
  static const int _minQueryLength = 3;

  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;
  int _requestSequence = 0;

  late bool _hasText;
  List<AddressSuggestion> _suggestions = const [];
  bool _isSearching = false;
  bool _hasSearched = false;
  String? _searchError;

  @override
  void initState() {
    super.initState();
    _hasText = widget.controller.text.isNotEmpty;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AddressAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _hasText = widget.controller.text.isNotEmpty;
      widget.controller.addListener(_onControllerChanged);
    }
    if ((!widget.enabled && oldWidget.enabled) ||
        widget.selectedSuggestion != oldWidget.selectedSuggestion) {
      _resetSearch(notify: false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    _focusNode.dispose();
    super.dispose();
  }

  GeocodingService get _geocodingService =>
      widget.geocodingService ?? context.read<GeocodingService>();

  void _onControllerChanged() {
    final hasText = widget.controller.text.isNotEmpty;
    if (!hasText &&
        (_suggestions.isNotEmpty || _searchError != null || _isSearching || _hasSearched)) {
      _hasText = false;
      _resetSearch();
      return;
    }
    if (hasText != _hasText) {
      setState(() => _hasText = hasText);
    }
  }

  void _resetSearch({bool notify = true}) {
    _debounce?.cancel();
    _requestSequence++;

    void clearState() {
      _suggestions = const [];
      _isSearching = false;
      _hasSearched = false;
      _searchError = null;
    }

    if (notify) {
      setState(clearState);
    } else {
      clearState();
    }
  }

  void _onChanged(String value) {
    final trimmed = value.trim();

    if (widget.selectedSuggestion != null) {
      if (trimmed == widget.selectedSuggestion!.label) {
        _resetSearch();
        return;
      }
      widget.onSuggestionSelected(null);
    }

    _debounce?.cancel();
    if (trimmed.length < _minQueryLength) {
      _resetSearch();
      return;
    }

    if (_searchError != null) {
      setState(() => _searchError = null);
    }

    _debounce = Timer(_debounceDuration, () => _runSearch(trimmed));
  }

  Future<void> _runSearch(String query) async {
    final requestId = ++_requestSequence;
    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final results = await _geocodingService.search(query);
      if (!mounted || requestId != _requestSequence) return;
      setState(() {
        _suggestions = results;
        _isSearching = false;
        _hasSearched = true;
        _searchError = null;
      });
    } on GeocodingException catch (e) {
      if (!mounted || requestId != _requestSequence) return;
      setState(() {
        _suggestions = const [];
        _isSearching = false;
        _hasSearched = false;
        _searchError = e.message;
      });
    } catch (_) {
      if (!mounted || requestId != _requestSequence) return;
      setState(() {
        _suggestions = const [];
        _isSearching = false;
        _hasSearched = false;
        _searchError = "Impossible de rechercher cette adresse.";
      });
    }
  }

  void _selectSuggestion(AddressSuggestion suggestion) {
    widget.controller.value = TextEditingValue(
      text: suggestion.label,
      selection: TextSelection.collapsed(offset: suggestion.label.length),
    );
    _resetSearch();
    widget.onSuggestionSelected(suggestion);
    _focusNode.unfocus();
  }

  void _clear() {
    widget.controller.clear();
    if (widget.selectedSuggestion != null) {
      widget.onSuggestionSelected(null);
    }
    _resetSearch();
  }

  Widget? _buildSuffixIcon(ColorScheme colors) {
    if (_isSearching) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.s12),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
        ),
      );
    }

    if (_hasText && widget.enabled) {
      return IconButton(
        icon: const Icon(Icons.close, size: 18),
        tooltip: 'Effacer',
        onPressed: _clear,
      );
    }

    return null;
  }

  bool get _shouldShowDropdown {
    if (!widget.enabled || widget.selectedSuggestion != null) return false;
    return _suggestions.isNotEmpty || _searchError != null || (_hasSearched && !_isSearching);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          focusNode: _focusNode,
          enabled: widget.enabled,
          onChanged: _onChanged,
          textInputAction: widget.textInputAction,
          maxLength: 255,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          decoration: InputDecoration(
            labelText: widget.labelText,
            hintText: widget.hintText,
            errorText: widget.errorText,
            prefixIcon: widget.prefixIcon != null
                ? Icon(widget.prefixIcon, color: widget.prefixIconColor)
                : null,
            suffixIcon: _buildSuffixIcon(colors),
          ),
          validator: widget.validator,
        ),
        if (_shouldShowDropdown) ...[
          const SizedBox(height: AppSpace.s4),
          _SuggestionsPanel(
            suggestions: _suggestions,
            searchError: _searchError,
            onSelect: _selectSuggestion,
          ),
        ],
      ],
    );
  }
}

class _SuggestionsPanel extends StatelessWidget {
  final List<AddressSuggestion> suggestions;
  final String? searchError;
  final ValueChanged<AddressSuggestion> onSelect;

  const _SuggestionsPanel({
    required this.suggestions,
    required this.searchError,
    required this.onSelect,
  });

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);

    if (searchError != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.s12),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 18, color: colors.error),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                searchError!,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
          ],
        ),
      );
    }

    if (suggestions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.s12),
        child: Text(
          'Aucune adresse trouvée.',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < suggestions.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          InkWell(
            onTap: () => onSelect(suggestions[i]),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.place_outlined, size: 18, color: colors.primary),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          suggestions[i].label,
                          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                        ),
                        if (suggestions[i].context != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            suggestions[i].context!,
                            style: theme.textTheme.bodySmall?.copyWith(color: muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: _buildContent(context),
    );
  }
}
