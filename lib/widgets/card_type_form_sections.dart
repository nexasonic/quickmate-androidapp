import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/card_type.dart';
import '../services/presence_service.dart';

/// Shared holder for multi-type form controllers & selections inside MyCards modal.
class MultiTypeCardDraft {
  final TextEditingController locationCtrl;
  double? latitude;
  double? longitude;

  // Live Work extra optional fields
  final TextEditingController workTypeCtrl;
  final TextEditingController experienceYearsCtrl;
  bool isUrgent;

  // Service fields
  String availableFromDay;
  String availableToDay;
  final TextEditingController availableFromTimeCtrl;
  final TextEditingController availableToTimeCtrl;
  String servicePriceUnit;
  int expiryDays;

  // Transport fields
  String transportType; // passenger | cargo
  final TextEditingController vehicleMakeCtrl;
  final TextEditingController vehicleModelCtrl;
  final TextEditingController passengerCapacityCtrl;
  final TextEditingController cargoSizeCtrl;
  bool useLiveLocation;
  String transportPriceType;

  // Job fields
  String jobType;
  String salaryType;
  final TextEditingController salaryMinCtrl;
  final TextEditingController salaryMaxCtrl;
  final TextEditingController vacanciesCtrl;
  final TextEditingController experienceReqCtrl;
  final TextEditingController educationReqCtrl;
  bool isRemote;

  // Freelancer fields
  final TextEditingController availabilityCtrl;
  String expertiseLevel;
  String rateType;
  final TextEditingController rateMinCtrl;
  final TextEditingController rateMaxCtrl;
  final TextEditingController portfolioUrlCtrl;

  // Business fields
  final TextEditingController businessTypeCtrl;
  final TextEditingController industryCtrl;
  final TextEditingController workingDaysCtrl;
  final TextEditingController workingHoursCtrl;
  final TextEditingController emailCtrl;
  final TextEditingController facebookCtrl;
  final TextEditingController instagramCtrl;
  final TextEditingController linkedinCtrl;

  MultiTypeCardDraft({
    String? location,
    this.latitude,
    this.longitude,
    String? workType,
    int? experienceYears,
    this.isUrgent = false,
    String? availableFromDay,
    String? availableToDay,
    String? availableFromTime,
    String? availableToTime,
    String? servicePriceUnit,
    int? expiryDays,
    String? transportType,
    String? vehicleMake,
    String? vehicleModel,
    int? passengerCapacity,
    String? cargoSize,
    this.useLiveLocation = false,
    String? transportPriceType,
    String? jobType,
    String? salaryType,
    double? salaryMin,
    double? salaryMax,
    int? vacancies,
    String? experienceRequired,
    String? educationRequired,
    this.isRemote = false,
    String? availability,
    String? expertiseLevel,
    String? rateType,
    double? rateMin,
    double? rateMax,
    String? portfolioUrl,
    String? businessType,
    String? industry,
    String? workingDays,
    String? workingHoursText,
    String? email,
    String? facebook,
    String? instagram,
    String? linkedin,
  })  : locationCtrl = TextEditingController(text: location ?? PresenceService.currentPlaceName),
        workTypeCtrl = TextEditingController(text: workType ?? ''),
        experienceYearsCtrl = TextEditingController(
          text: experienceYears != null && experienceYears > 0 ? '$experienceYears' : '',
        ),
        availableFromDay = availableFromDay ?? 'Monday',
        availableToDay = availableToDay ?? 'Saturday',
        availableFromTimeCtrl = TextEditingController(text: availableFromTime ?? '09:00'),
        availableToTimeCtrl = TextEditingController(text: availableToTime ?? '18:00'),
        servicePriceUnit = servicePriceUnit ?? 'per visit',
        expiryDays = (expiryDays != null && expiryDays > 0) ? expiryDays.clamp(1, 30) : 30,
        transportType = transportType ?? 'passenger',
        vehicleMakeCtrl = TextEditingController(text: vehicleMake ?? ''),
        vehicleModelCtrl = TextEditingController(text: vehicleModel ?? ''),
        passengerCapacityCtrl = TextEditingController(
          text: passengerCapacity != null ? '$passengerCapacity' : '4',
        ),
        cargoSizeCtrl = TextEditingController(text: cargoSize ?? ''),
        transportPriceType = transportPriceType ?? 'per_km',
        jobType = jobType ?? 'full_time',
        salaryType = salaryType ?? 'negotiable',
        salaryMinCtrl = TextEditingController(text: _numStr(salaryMin)),
        salaryMaxCtrl = TextEditingController(text: _numStr(salaryMax)),
        vacanciesCtrl = TextEditingController(text: vacancies != null ? '$vacancies' : '1'),
        experienceReqCtrl = TextEditingController(text: experienceRequired ?? ''),
        educationReqCtrl = TextEditingController(text: educationRequired ?? ''),
        availabilityCtrl = TextEditingController(text: availability ?? 'Full-time Weekdays'),
        expertiseLevel = expertiseLevel ?? 'mid',
        rateType = rateType ?? 'hourly',
        rateMinCtrl = TextEditingController(text: _numStr(rateMin)),
        rateMaxCtrl = TextEditingController(text: _numStr(rateMax)),
        portfolioUrlCtrl = TextEditingController(text: portfolioUrl ?? ''),
        businessTypeCtrl = TextEditingController(text: businessType ?? ''),
        industryCtrl = TextEditingController(text: industry ?? ''),
        workingDaysCtrl = TextEditingController(text: workingDays ?? 'Mon - Sat'),
        workingHoursCtrl = TextEditingController(text: workingHoursText ?? '9:00 AM - 8:00 PM'),
        emailCtrl = TextEditingController(text: email ?? ''),
        facebookCtrl = TextEditingController(text: facebook ?? ''),
        instagramCtrl = TextEditingController(text: instagram ?? ''),
        linkedinCtrl = TextEditingController(text: linkedin ?? '');

  static String _numStr(double? v) =>
      v == null ? '' : (v % 1 == 0 ? v.toInt().toString() : v.toString());

  void dispose() {
    locationCtrl.dispose();
    workTypeCtrl.dispose();
    experienceYearsCtrl.dispose();
    availableFromTimeCtrl.dispose();
    availableToTimeCtrl.dispose();
    vehicleMakeCtrl.dispose();
    vehicleModelCtrl.dispose();
    passengerCapacityCtrl.dispose();
    cargoSizeCtrl.dispose();
    salaryMinCtrl.dispose();
    salaryMaxCtrl.dispose();
    vacanciesCtrl.dispose();
    experienceReqCtrl.dispose();
    educationReqCtrl.dispose();
    availabilityCtrl.dispose();
    rateMinCtrl.dispose();
    rateMaxCtrl.dispose();
    portfolioUrlCtrl.dispose();
    businessTypeCtrl.dispose();
    industryCtrl.dispose();
    workingDaysCtrl.dispose();
    workingHoursCtrl.dispose();
    emailCtrl.dispose();
    facebookCtrl.dispose();
    instagramCtrl.dispose();
    linkedinCtrl.dispose();
  }
}

/// Renders the type-specific form controls for Service, Transport, Job,
/// Freelancer, or Business cards inside the Create/Edit modal.
class CardTypeSpecificFormFields extends StatelessWidget {
  final CardType cardType;
  final MultiTypeCardDraft draft;
  final TextEditingController priceController;
  final String? servicePriceType;
  final void Function(String?) onServicePriceTypeChanged;
  final void Function(VoidCallback) refreshModal;

  const CardTypeSpecificFormFields({
    super.key,
    required this.cardType,
    required this.draft,
    required this.priceController,
    required this.servicePriceType,
    required this.onServicePriceTypeChanged,
    required this.refreshModal,
  });

  static const List<String> _weekDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final accent = cardType.accentColor;
    return switch (cardType) {
      CardType.liveWork => const SizedBox.shrink(),
      CardType.service => _buildServiceFields(context, accent),
      CardType.transport => _buildTransportFields(context, accent),
      CardType.job => _buildJobFields(context, accent),
      CardType.freelancer => _buildFreelancerFields(context, accent),
      CardType.business => _buildBusinessFields(context, accent),
    };
  }

  Widget _buildLocationBlock(BuildContext context, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _lbl(context, 'LOCATION *'),
            GestureDetector(
              onTap: () {
                refreshModal(() {
                  draft.locationCtrl.text = PresenceService.currentPlaceName;
                  draft.latitude = PresenceService.currentLatitude;
                  draft.longitude = PresenceService.currentLongitude;
                });
              },
              child: Text(
                'Use Current GPS',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: accent),
              ),
            ),
          ],
        ),
        _input(context, draft.locationCtrl, 'e.g. Kochi, Kerala', accent),
        const SizedBox(height: 12),
      ],
    );
  }

  static String _pickSafe(String? raw, List<String> allowed, String fallback) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final lower = raw.trim().toLowerCase();
    for (final opt in allowed) {
      if (opt.toLowerCase() == lower) return opt;
    }
    return fallback;
  }

  static int _safeValidity(int raw) => raw.clamp(1, 30);

  Widget _buildValidityDaysField(BuildContext context, Color accent) {
    final options = <int>{7, 15, 30, _safeValidity(draft.expiryDays)}.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _lbl(context, 'VALIDITY (DAYS, 1–30) *'),
        DropdownButtonFormField<int>(
          initialValue: _safeValidity(draft.expiryDays),
          dropdownColor: AppTheme.surface(context),
          decoration: _dec(context, accent),
          items: options
              .map(
                (d) => DropdownMenuItem(
                  value: d,
                  child: Text(d == 30 ? '30 Days (Max)' : '$d Days'),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) refreshModal(() => draft.expiryDays = v);
          },
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildServiceFields(BuildContext context, Color accent) {
    final priceUnits = ['per hour', 'per day', 'per job', 'per visit', 'per sq ft', 'per session'];
    final safeFromDay = _pickSafe(draft.availableFromDay, _weekDays, 'Monday');
    final safeToDay = _pickSafe(draft.availableToDay, _weekDays, 'Saturday');
    final safePriceType = _pickSafe(
      servicePriceType,
      const ['Negotiable', 'Fixed Price', 'Per Hour'],
      'Negotiable',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLocationBlock(context, accent),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'FROM DAY *'),
                  DropdownButtonFormField<String>(
                    initialValue: safeFromDay,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: _weekDays.map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 12)))).toList(),
                    onChanged: (v) {
                      if (v != null) refreshModal(() => draft.availableFromDay = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'TO DAY *'),
                  DropdownButtonFormField<String>(
                    initialValue: safeToDay,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: _weekDays.map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 12)))).toList(),
                    onChanged: (v) {
                      if (v != null) refreshModal(() => draft.availableToDay = v);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'FROM TIME *'),
                  _input(context, draft.availableFromTimeCtrl, '09:00', accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'TO TIME *'),
                  _input(context, draft.availableToTimeCtrl, '18:00', accent),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildValidityDaysField(context, accent),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'PRICE TYPE *'),
                  DropdownButtonFormField<String>(
                    initialValue: safePriceType,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: const [
                      DropdownMenuItem(value: 'Negotiable', child: Text('Negotiable', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'Fixed Price', child: Text('Fixed Price', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'Per Hour', child: Text('Not Fixed (Hourly)', style: TextStyle(fontSize: 12))),
                    ],
                    onChanged: onServicePriceTypeChanged,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'PRICE UNIT'),
                  DropdownButtonFormField<String>(
                    initialValue: priceUnits.contains(draft.servicePriceUnit) ? draft.servicePriceUnit : priceUnits.first,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: priceUnits.map((u) => DropdownMenuItem(value: u, child: Text(u, style: const TextStyle(fontSize: 12)))).toList(),
                    onChanged: (v) {
                      if (v != null) refreshModal(() => draft.servicePriceUnit = v);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        if (servicePriceType != null && servicePriceType != 'Negotiable') ...[
          const SizedBox(height: 12),
          _lbl(context, 'PRICE / AMOUNT (INR)'),
          _input(context, priceController, 'e.g. 500', accent, keyboardType: TextInputType.number),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildTransportFields(BuildContext context, Color accent) {
    final isCargo = draft.transportType == 'cargo';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _lbl(context, 'TRANSPORT USAGE TYPE *'),
        Row(
          children: [
            Expanded(
              child: _toggleTile(
                context,
                title: 'Passenger Vehicle',
                subtitle: 'Auto, Taxi, Bus',
                selected: !isCargo,
                accent: accent,
                onTap: () => refreshModal(() => draft.transportType = 'passenger'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _toggleTile(
                context,
                title: 'Cargo / Goods',
                subtitle: 'Pickup, Mini Lorry',
                selected: isCargo,
                accent: const Color(0xFFD97706),
                onTap: () => refreshModal(() => draft.transportType = 'cargo'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!isCargo) ...[
          _lbl(context, 'PASSENGER CAPACITY (SEATS 1–120) *'),
          _input(context, draft.passengerCapacityCtrl, 'e.g. 4, 7, 17', accent, keyboardType: TextInputType.number),
        ] else ...[
          _lbl(context, 'GOODS / CARGO LOAD CAPACITY *'),
          _input(context, draft.cargoSizeCtrl, 'e.g. 1.5 Ton · 8ft Open Body', accent),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'VEHICLE MAKE *'),
                  _input(context, draft.vehicleMakeCtrl, 'e.g. Toyota, Tata', accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'VEHICLE MODEL *'),
                  _input(context, draft.vehicleModelCtrl, 'e.g. Innova, Ace', accent),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Use Live GPS Location', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          subtitle: const Text('Show real-time location automatically', style: TextStyle(fontSize: 11)),
          value: draft.useLiveLocation,
          activeThumbColor: accent,
          onChanged: (v) => refreshModal(() => draft.useLiveLocation = v),
        ),
        if (!draft.useLiveLocation) _buildLocationBlock(context, accent),
        _buildValidityDaysField(context, accent),
        _lbl(context, 'PRICING FORMAT *'),
        DropdownButtonFormField<String>(
          initialValue: _pickSafe(
            draft.transportPriceType,
            const ['per_km', 'per_hour', 'per_day', 'fixed_trip', 'negotiable'],
            'per_km',
          ),
          dropdownColor: AppTheme.surface(context),
          decoration: _dec(context, accent),
          items: const [
            DropdownMenuItem(value: 'per_km', child: Text('Per km')),
            DropdownMenuItem(value: 'per_hour', child: Text('Per hour')),
            DropdownMenuItem(value: 'per_day', child: Text('Per day')),
            DropdownMenuItem(value: 'fixed_trip', child: Text('Fixed trip')),
            DropdownMenuItem(value: 'negotiable', child: Text('Negotiable')),
          ],
          onChanged: (v) {
            if (v != null) refreshModal(() => draft.transportPriceType = v);
          },
        ),
        if (draft.transportPriceType != 'negotiable') ...[
          const SizedBox(height: 12),
          _lbl(context, 'PRICE (INR) *'),
          _input(context, priceController, 'e.g. 24', accent, keyboardType: TextInputType.number),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildJobFields(BuildContext context, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLocationBlock(context, accent),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'JOB TYPE *'),
                  DropdownButtonFormField<String>(
                    initialValue: _pickSafe(
                      draft.jobType,
                      const ['full_time', 'part_time', 'contract', 'freelance', 'internship'],
                      'full_time',
                    ),
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: const [
                      DropdownMenuItem(value: 'full_time', child: Text('Full-Time', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'part_time', child: Text('Part-Time', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'contract', child: Text('Contract', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'freelance', child: Text('Freelance', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'internship', child: Text('Internship', style: TextStyle(fontSize: 12))),
                    ],
                    onChanged: (v) {
                      if (v != null) refreshModal(() => draft.jobType = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'VACANCIES'),
                  _input(context, draft.vacanciesCtrl, 'e.g. 2', accent, keyboardType: TextInputType.number),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _lbl(context, 'SALARY TYPE *'),
        DropdownButtonFormField<String>(
          initialValue: _pickSafe(
            draft.salaryType,
            const ['negotiable', 'fixed', 'range'],
            'negotiable',
          ),
          dropdownColor: AppTheme.surface(context),
          decoration: _dec(context, accent),
          items: const [
            DropdownMenuItem(value: 'negotiable', child: Text('Negotiable')),
            DropdownMenuItem(value: 'fixed', child: Text('Fixed Salary')),
            DropdownMenuItem(value: 'range', child: Text('Salary Range')),
          ],
          onChanged: (v) {
            if (v != null) refreshModal(() => draft.salaryType = v);
          },
        ),
        if (draft.salaryType != 'negotiable') ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _lbl(context, draft.salaryType == 'range' ? 'SALARY MIN (INR)' : 'SALARY (INR)'),
                    _input(context, draft.salaryMinCtrl, 'e.g. 25000', accent, keyboardType: TextInputType.number),
                  ],
                ),
              ),
              if (draft.salaryType == 'range') ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _lbl(context, 'SALARY MAX (INR)'),
                      _input(context, draft.salaryMaxCtrl, 'e.g. 50000', accent, keyboardType: TextInputType.number),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'EXPERIENCE'),
                  _input(context, draft.experienceReqCtrl, 'e.g. 2+ years', accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'EDUCATION'),
                  _input(context, draft.educationReqCtrl, 'e.g. B.Tech / Any', accent),
                ],
              ),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Remote Work Friendly', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          value: draft.isRemote,
          activeThumbColor: accent,
          onChanged: (v) => refreshModal(() => draft.isRemote = v),
        ),
        _buildValidityDaysField(context, accent),
      ],
    );
  }

  Widget _buildFreelancerFields(BuildContext context, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLocationBlock(context, accent),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'EXPERTISE LEVEL *'),
                  DropdownButtonFormField<String>(
                    initialValue: _pickSafe(
                      draft.expertiseLevel,
                      const ['junior', 'mid', 'senior', 'expert'],
                      'mid',
                    ),
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: const [
                      DropdownMenuItem(value: 'junior', child: Text('Junior (1-2 yrs)', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'mid', child: Text('Mid-Level (3-5 yrs)', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'senior', child: Text('Senior (5-8 yrs)', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'expert', child: Text('Expert (8+ yrs)', style: TextStyle(fontSize: 12))),
                    ],
                    onChanged: (v) {
                      if (v != null) refreshModal(() => draft.expertiseLevel = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'RATE TYPE *'),
                  DropdownButtonFormField<String>(
                    initialValue: _pickSafe(
                      draft.rateType,
                      const ['hourly', 'fixed', 'negotiable'],
                      'hourly',
                    ),
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: const [
                      DropdownMenuItem(value: 'hourly', child: Text('Hourly', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'fixed', child: Text('Fixed Project', style: TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'negotiable', child: Text('Negotiable', style: TextStyle(fontSize: 12))),
                    ],
                    onChanged: (v) {
                      if (v != null) refreshModal(() => draft.rateType = v);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        if (draft.rateType != 'negotiable') ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _lbl(context, 'RATE MIN (INR)'),
                    _input(context, draft.rateMinCtrl, 'e.g. 800', accent, keyboardType: TextInputType.number),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _lbl(context, 'RATE MAX (INR)'),
                    _input(context, draft.rateMaxCtrl, 'e.g. 2000', accent, keyboardType: TextInputType.number),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        _lbl(context, 'AVAILABILITY'),
        _input(context, draft.availabilityCtrl, 'e.g. Full-time Weekdays, Flexible', accent),
        const SizedBox(height: 12),
        _lbl(context, 'PORTFOLIO URL'),
        _input(context, draft.portfolioUrlCtrl, 'https://yourportfolio.dev', accent),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Remote Friendly', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          value: draft.isRemote,
          activeThumbColor: accent,
          onChanged: (v) => refreshModal(() => draft.isRemote = v),
        ),
        _buildValidityDaysField(context, accent),
      ],
    );
  }

  Widget _buildBusinessFields(BuildContext context, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLocationBlock(context, accent),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'BUSINESS TYPE'),
                  _input(context, draft.businessTypeCtrl, 'e.g. Retail, Cafe', accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'INDUSTRY'),
                  _input(context, draft.industryCtrl, 'e.g. Food & Beverage', accent),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'WORKING DAYS'),
                  _input(context, draft.workingDaysCtrl, 'Mon - Sat', accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, 'WORKING HOURS'),
                  _input(context, draft.workingHoursCtrl, '9:00 AM - 8:00 PM', accent),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _lbl(context, 'BUSINESS EMAIL'),
        _input(context, draft.emailCtrl, 'store@yourbusiness.com', accent, keyboardType: TextInputType.emailAddress),
        const SizedBox(height: 12),
        _lbl(context, 'SOCIAL LINKS (OPTIONAL)'),
        _input(context, draft.instagramCtrl, 'Instagram URL', accent),
        const SizedBox(height: 8),
        _input(context, draft.facebookCtrl, 'Facebook URL', accent),
        const SizedBox(height: 8),
        _input(context, draft.linkedinCtrl, 'LinkedIn URL', accent),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Row(
            children: [
              Icon(Icons.verified_outlined, size: 18, color: Color(0xFFD97706)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Business storefronts stay active for 1 year (365 days) and reset when updated.',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _toggleTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.12) : AppTheme.inputFill(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? accent : AppTheme.border(context), width: selected ? 1.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: selected ? accent : AppTheme.textPrimary(context))),
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(fontSize: 10, color: AppTheme.textSecondary(context))),
          ],
        ),
      ),
    );
  }

  Widget _lbl(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context), letterSpacing: 0.4),
      ),
    );
  }

  Widget _input(
    BuildContext context,
    TextEditingController ctrl,
    String hint,
    Color accent, {
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      style: TextStyle(fontSize: 13, color: AppTheme.textPrimary(context)),
      decoration: _dec(context, accent, hint: hint),
    );
  }

  InputDecoration _dec(BuildContext context, Color accent, {String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: AppTheme.textSecondary(context), fontSize: 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      filled: true,
      fillColor: AppTheme.inputFill(context),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppTheme.border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }
}
