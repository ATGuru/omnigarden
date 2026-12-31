// ZIP → zone lookup uses the online table when it is available, then a local
// prefix map so setup still works offline.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/og_widgets.dart';
import '../../plants/zone_browse.dart';
import '../location_area.dart';
import '../providers/auth_provider.dart';
import '../zip_lookup.dart';

class ZipEntryScreen extends ConsumerStatefulWidget {
  const ZipEntryScreen({super.key});

  @override
  ConsumerState<ZipEntryScreen> createState() => _ZipEntryScreenState();
}

class _ZipEntryScreenState extends ConsumerState<ZipEntryScreen> {
  final _zipCtrl = TextEditingController();
  final _locationService = LocationAreaService();
  String? _detectedZone;
  String? _detectedLocation;
  String? _status;
  bool _saving = false;
  bool _lookingUp = false;
  bool _locating = false;
  bool _pickingZone = false;

  @override
  void dispose() {
    _zipCtrl.dispose();
    super.dispose();
  }

  Future<Map<String, String>?> _lookupZip(String zip) => lookupZip(zip);

  Future<void> _onZipChanged(String value) async {
    if (value.length == 5) {
      setState(() {
        _lookingUp = true;
        _status = null;
      });
      final data = await _lookupZip(value);
      if (!mounted) return;
      setState(() {
        _detectedZone = data?['zone'];
        _detectedLocation = data?['location'];
        _lookingUp = false;
        if (data == null) {
          _status =
              'That ZIP is not in the local list. Choose a zone below, or try another ZIP.';
          _pickingZone = true;
        }
      });
    } else {
      setState(() {
        _detectedZone = null;
        _detectedLocation = null;
        _lookingUp = false;
      });
    }
  }

  Future<void> _save({String? zip, String? zone, String? location}) async {
    final nextZone = zone ?? _detectedZone;
    final nextZip = zip ?? _zipCtrl.text.trim();
    if (nextZone == null || nextZone.isEmpty) return;

    setState(() => _saving = true);
    await ref.read(authStateNotifierProvider.notifier).saveZip(
          nextZip,
          nextZone,
          location: location ?? _detectedLocation,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _status = null;
    });
    final result = await _locationService.detectArea();
    if (!mounted) return;
    setState(() => _locating = false);

    if (result.hasArea) {
      if (result.zip != null) {
        _zipCtrl.text = result.zip!;
      }
      setState(() {
        _detectedZone = result.zone;
        _detectedLocation = result.location;
        _status = result.location == null
            ? 'Found ${result.zone}.'
            : 'Found ${result.location} (${result.zone}).';
      });
      return;
    }

    setState(() {
      _status = result.error ??
          'Location could not set your area. Enter your ZIP code or choose a zone.';
      _pickingZone = true;
      if (result.location != null) {
        _detectedLocation = result.location;
      }
    });
  }

  Future<void> _skip() async {
    await ref.read(authStateNotifierProvider.notifier).skipAreaSetup();
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final frostDates =
        _detectedZone != null ? AppConstants.frostDates[_detectedZone] : null;

    return Scaffold(
      backgroundColor: AppColors.soil,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        automaticallyImplyLeading: true,
        title: Text('Your area', style: AppTypography.displayM(color: AppColors.cream)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('📍', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 16),
                Text(
                  "Where's\nyour garden?",
                  style: AppTypography.displayL(),
                ),
                const SizedBox(height: 12),
                Text(
                  'Use your approximate location, enter a ZIP code, or choose a zone. Planting dates follow the area you set.',
                  style: AppTypography.bodyM(color: AppColors.warmGray),
                ),
                const SizedBox(height: 24),
                OGButton(
                  label: _locating ? 'Finding your area…' : 'Use my location',
                  onPressed: (_locating || _saving) ? null : _useMyLocation,
                  isLoading: _locating,
                ),
                const SizedBox(height: 8),
                Text(
                  'Location stays on this phone. It is used only to find your ZIP and zone.',
                  style: AppTypography.bodyS(color: AppColors.warmGray),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _zipCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 5,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (val) => _onZipChanged(val),
                  style: AppTypography.displayM(color: AppColors.cream)
                      .copyWith(letterSpacing: 8),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    hintText: '_ _ _ _ _',
                    hintStyle: AppTypography.displayM(color: AppColors.warmGray)
                        .copyWith(letterSpacing: 8),
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.borderDark),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.borderDark),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.terracotta,
                        width: 1.5,
                      ),
                    ),
                    filled: true,
                    fillColor: AppColors.surfaceDark,
                    contentPadding: const EdgeInsets.symmetric(vertical: 20),
                  ),
                ),
                const SizedBox(height: 16),
                if (_detectedZone != null)
                  _ZoneCard(
                    zone: _detectedZone!,
                    location: _detectedLocation ?? '',
                    lastFrost: frostDates?['last'] ?? '—',
                    firstFrost: frostDates?['first'] ?? '—',
                  ),
                if (_status != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _status!,
                    style: AppTypography.bodyS(color: AppColors.warmGray),
                  ),
                ],
                const SizedBox(height: 20),
                OGButton(
                  label: _lookingUp
                      ? 'Looking up ZIP...'
                      : _detectedZone != null
                          ? 'Use ${_detectedLocation ?? _detectedZone!} →'
                          : 'Enter a 5-digit ZIP',
                  onPressed: (_detectedZone != null && !_lookingUp && !_saving)
                      ? () => _save()
                      : null,
                  isLoading: _lookingUp || _saving,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() => _pickingZone = !_pickingZone),
                  child: Text(
                    _pickingZone ? 'Hide zone list' : 'Choose a zone',
                    textAlign: TextAlign.center,
                  ),
                ),
                if (_pickingZone) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Pick the USDA zone for your garden if you do not want to use a ZIP code.',
                    style: AppTypography.bodyS(color: AppColors.warmGray),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final zone in usdaZones)
                        ChoiceChip(
                          label: Text(zone),
                          selected: _detectedZone == zone,
                          onSelected: (_) {
                            setState(() {
                              _detectedZone = zone;
                              _detectedLocation = zone;
                              _status = null;
                            });
                          },
                        ),
                    ],
                  ),
                  if (_detectedZone != null) ...[
                    const SizedBox(height: 12),
                    OGButton(
                      label: 'Use $_detectedZone',
                      onPressed: _saving
                          ? null
                          : () => _save(
                                zip: _zipCtrl.text.trim(),
                                zone: _detectedZone,
                                location: _detectedLocation ?? _detectedZone,
                              ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _saving ? null : _skip,
                  child: Text(
                    'Skip for now — no area set',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyS(color: AppColors.warmGray),
                  ),
                ),
                Text(
                  'If you skip, the app will not guess a zone. Home and the calendar will ask you to set your area.',
                  style: AppTypography.bodyS(color: AppColors.warmGray),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoneCard extends StatelessWidget {
  const _ZoneCard({
    required this.zone,
    required this.location,
    required this.lastFrost,
    required this.firstFrost,
  });
  final String zone;
  final String location;
  final String lastFrost;
  final String firstFrost;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.fern.withOpacity(0.3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.leaf.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            location,
            style: AppTypography.displayM(color: AppColors.sprout),
          ),
          const SizedBox(height: 2),
          Text(
            zone,
            style: AppTypography.monoS(color: AppColors.warmGray)
                .copyWith(fontSize: 11),
          ),
          const SizedBox(height: 8),
          Text('Last frost: $lastFrost',
              style: AppTypography.monoS(color: AppColors.frost)),
          const SizedBox(height: 4),
          Text('First frost: $firstFrost',
              style: AppTypography.monoS(color: AppColors.warmGray)),
        ],
      ),
    );
  }
}
