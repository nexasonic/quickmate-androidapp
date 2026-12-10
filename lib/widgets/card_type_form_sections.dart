import 'package:flutter/material.dart';
import '../core/app_language.dart';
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
        availabilityCtrl = TextEditingController(
          text: availability ?? AppLanguage.trCode('default_availability_weekdays'),
        ),
        expertiseLevel = expertiseLevel ?? 'mid',
        rateType = rateType ?? 'hourly',
        rateMinCtrl = TextEditingController(text: _numStr(rateMin)),
        rateMaxCtrl = TextEditingController(text: _numStr(rateMax)),
        portfolioUrlCtrl = TextEditingController(text: portfolioUrl ?? ''),
        businessTypeCtrl = TextEditingController(text: businessType ?? ''),
        industryCtrl = TextEditingController(text: industry ?? ''),
        workingDaysCtrl = TextEditingController(
          text: workingDays ?? AppLanguage.trCode('working_days_default'),
        ),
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
            _lbl(context, context.tr('location_req_upper')),
            GestureDetector(
              onTap: () {
                refreshModal(() {
                  draft.locationCtrl.text = PresenceService.currentPlaceName;
                  draft.latitude = PresenceService.currentLatitude;
                  draft.longitude = PresenceService.currentLongitude;
                });
              },
              child: Text(
                context.tr('use_current_gps'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: accent),
              ),
            ),
          ],
        ),
        _input(context, draft.locationCtrl, context.tr('location_city_hint'), accent),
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
        _lbl(context, context.tr('validity_days_upper')),
        DropdownButtonFormField<int>(
          initialValue: _safeValidity(draft.expiryDays),
          dropdownColor: AppTheme.surface(context),
          decoration: _dec(context, accent),
          items: options
              .map(
                (d) => DropdownMenuItem(
                  value: d,
                  child: Text(
                    d == 30
                        ? context.tr('days_max_30')
                        : context.trParams('days_count', {'count': '$d'}),
                  ),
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
                  _lbl(context, context.tr('from_day_upper')),
                  DropdownButtonFormField<String>(
                    initialValue: safeFromDay,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: _weekDays
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(AppLanguage.translateDayName(d), style: const TextStyle(fontSize: 12)),
                          ),
                        )
                        .toList(),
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
                  _lbl(context, context.tr('to_day_upper')),
                  DropdownButtonFormField<String>(
                    initialValue: safeToDay,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: _weekDays
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(AppLanguage.translateDayName(d), style: const TextStyle(fontSize: 12)),
                          ),
                        )
                        .toList(),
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
                  _lbl(context, context.tr('from_time_upper')),
                  _input(context, draft.availableFromTimeCtrl, '09:00', accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, context.tr('to_time_upper')),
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
                  _lbl(context, context.tr('price_type_upper')),
                  DropdownButtonFormField<String>(
                    initialValue: safePriceType,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: [
                      DropdownMenuItem(value: 'Negotiable', child: Text(context.tr('negotiable'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'Fixed Price', child: Text(context.tr('fixed_price'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'Per Hour', child: Text(context.tr('not_fixed_hourly'), style: const TextStyle(fontSize: 12))),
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
                  _lbl(context, context.tr('price_unit_upper')),
                  DropdownButtonFormField<String>(
                    initialValue: priceUnits.contains(draft.servicePriceUnit) ? draft.servicePriceUnit : priceUnits.first,
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: priceUnits
                        .map(
                          (u) => DropdownMenuItem(
                            value: u,
                            child: Text(AppLanguage.translateServiceUnit(u), style: const TextStyle(fontSize: 12)),
                          ),
                        )
                        .toList(),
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
          _lbl(context, context.tr('price_amount_inr_upper')),
          _input(context, priceController, context.tr('hint_500'), accent, keyboardType: TextInputType.number),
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
        _lbl(context, context.tr('transport_usage_type_upper')),
        Row(
          children: [
            Expanded(
              child: _toggleTile(
                context,
                title: context.tr('passenger_vehicle'),
                subtitle: context.tr('passenger_vehicle_sub'),
                selected: !isCargo,
                accent: accent,
                onTap: () => refreshModal(() => draft.transportType = 'passenger'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _toggleTile(
                context,
                title: context.tr('cargo_goods'),
                subtitle: context.tr('cargo_goods_sub'),
                selected: isCargo,
                accent: const Color(0xFFD97706),
                onTap: () => refreshModal(() => draft.transportType = 'cargo'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!isCargo) ...[
          _lbl(context, context.tr('passenger_capacity_upper')),
          _input(context, draft.passengerCapacityCtrl, context.tr('passenger_capacity_hint'), accent, keyboardType: TextInputType.number),
        ] else ...[
          _lbl(context, context.tr('cargo_capacity_upper')),
          _input(context, draft.cargoSizeCtrl, context.tr('cargo_capacity_hint'), accent),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, context.tr('vehicle_make_upper')),
                  _input(context, draft.vehicleMakeCtrl, context.tr('vehicle_make_hint'), accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, context.tr('vehicle_model_upper')),
                  _input(context, draft.vehicleModelCtrl, context.tr('vehicle_model_hint'), accent),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('use_live_gps_location'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          subtitle: Text(context.tr('show_realtime_location_sub'), style: const TextStyle(fontSize: 11)),
          value: draft.useLiveLocation,
          activeThumbColor: accent,
          onChanged: (v) => refreshModal(() => draft.useLiveLocation = v),
        ),
        if (!draft.useLiveLocation) _buildLocationBlock(context, accent),
        _buildValidityDaysField(context, accent),
        _lbl(context, context.tr('pricing_format_upper')),
        DropdownButtonFormField<String>(
          initialValue: _pickSafe(
            draft.transportPriceType,
            const ['per_km', 'per_hour', 'per_day', 'fixed_trip', 'negotiable'],
            'per_km',
          ),
          dropdownColor: AppTheme.surface(context),
          decoration: _dec(context, accent),
          items: [
            DropdownMenuItem(value: 'per_km', child: Text(context.tr('fmt_per_km'))),
            DropdownMenuItem(value: 'per_hour', child: Text(context.tr('fmt_per_hour'))),
            DropdownMenuItem(value: 'per_day', child: Text(context.tr('fmt_per_day'))),
            DropdownMenuItem(value: 'fixed_trip', child: Text(context.tr('fmt_fixed_trip'))),
            DropdownMenuItem(value: 'negotiable', child: Text(context.tr('negotiable'))),
          ],
          onChanged: (v) {
            if (v != null) refreshModal(() => draft.transportPriceType = v);
          },
        ),
        if (draft.transportPriceType != 'negotiable') ...[
          const SizedBox(height: 12),
          _lbl(context, context.tr('price_inr_req_upper')),
          _input(context, priceController, context.tr('hint_24'), accent, keyboardType: TextInputType.number),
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
                  _lbl(context, context.tr('job_type_req_upper')),
                  DropdownButtonFormField<String>(
                    initialValue: _pickSafe(
                      draft.jobType,
                      const ['full_time', 'part_time', 'contract', 'freelance', 'internship'],
                      'full_time',
                    ),
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: [
                      DropdownMenuItem(value: 'full_time', child: Text(context.tr('full_time'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'part_time', child: Text(context.tr('part_time'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'contract', child: Text(context.tr('contract_label'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'freelance', child: Text(context.tr('freelance_label'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'internship', child: Text(context.tr('internship_label'), style: const TextStyle(fontSize: 12))),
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
                  _lbl(context, context.tr('vacancies_upper')),
                  _input(context, draft.vacanciesCtrl, context.tr('hint_2'), accent, keyboardType: TextInputType.number),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _lbl(context, context.tr('salary_type_req_upper')),
        DropdownButtonFormField<String>(
          initialValue: _pickSafe(
            draft.salaryType,
            const ['negotiable', 'fixed', 'range'],
            'negotiable',
          ),
          dropdownColor: AppTheme.surface(context),
          decoration: _dec(context, accent),
          items: [
            DropdownMenuItem(value: 'negotiable', child: Text(context.tr('negotiable'))),
            DropdownMenuItem(value: 'fixed', child: Text(context.tr('fixed_salary'))),
            DropdownMenuItem(value: 'range', child: Text(context.tr('salary_range'))),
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
                    _lbl(
                      context,
                      draft.salaryType == 'range'
                          ? context.tr('salary_min_inr_upper')
                          : context.tr('salary_inr_upper'),
                    ),
                    _input(context, draft.salaryMinCtrl, context.tr('hint_25000'), accent, keyboardType: TextInputType.number),
                  ],
                ),
              ),
              if (draft.salaryType == 'range') ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _lbl(context, context.tr('salary_max_inr_upper')),
                      _input(context, draft.salaryMaxCtrl, context.tr('hint_50000'), accent, keyboardType: TextInputType.number),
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
                  _lbl(context, context.tr('experience_upper')),
                  _input(context, draft.experienceReqCtrl, context.tr('exp_req_hint'), accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, context.tr('education_upper')),
                  _input(context, draft.educationReqCtrl, context.tr('edu_req_hint'), accent),
                ],
              ),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('remote_work_friendly'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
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
                  _lbl(context, context.tr('expertise_level_req_upper')),
                  DropdownButtonFormField<String>(
                    initialValue: _pickSafe(
                      draft.expertiseLevel,
                      const ['junior', 'mid', 'senior', 'expert'],
                      'mid',
                    ),
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: [
                      DropdownMenuItem(value: 'junior', child: Text(context.tr('junior_range'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'mid', child: Text(context.tr('mid_range'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'senior', child: Text(context.tr('senior_range'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'expert', child: Text(context.tr('expert_range'), style: const TextStyle(fontSize: 12))),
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
                  _lbl(context, context.tr('rate_type_req_upper')),
                  DropdownButtonFormField<String>(
                    initialValue: _pickSafe(
                      draft.rateType,
                      const ['hourly', 'fixed', 'negotiable'],
                      'hourly',
                    ),
                    dropdownColor: AppTheme.surface(context),
                    decoration: _dec(context, accent),
                    items: [
                      DropdownMenuItem(value: 'hourly', child: Text(context.tr('hourly'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'fixed', child: Text(context.tr('fixed_project'), style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(value: 'negotiable', child: Text(context.tr('negotiable'), style: const TextStyle(fontSize: 12))),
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
                    _lbl(context, context.tr('rate_min_inr_upper')),
                    _input(context, draft.rateMinCtrl, context.tr('hint_800'), accent, keyboardType: TextInputType.number),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _lbl(context, context.tr('rate_max_inr_upper')),
                    _input(context, draft.rateMaxCtrl, context.tr('hint_2000'), accent, keyboardType: TextInputType.number),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        _lbl(context, context.tr('availability_upper')),
        _input(context, draft.availabilityCtrl, context.tr('availability_hint'), accent),
        const SizedBox(height: 12),
        _lbl(context, context.tr('portfolio_url_upper')),
        _input(context, draft.portfolioUrlCtrl, 'https://yourportfolio.dev', accent),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('remote_friendly'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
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
                  _lbl(context, context.tr('business_type_upper')),
                  _input(context, draft.businessTypeCtrl, context.tr('business_type_hint'), accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, context.tr('industry_upper')),
                  _input(context, draft.industryCtrl, context.tr('industry_hint'), accent),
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
                  _lbl(context, context.tr('working_days_upper')),
                  _input(context, draft.workingDaysCtrl, context.tr('working_days_default'), accent),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lbl(context, context.tr('working_hours_upper')),
                  _input(context, draft.workingHoursCtrl, context.tr('working_hours_default'), accent),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _lbl(context, context.tr('business_email_upper')),
        _input(context, draft.emailCtrl, context.tr('business_email_hint'), accent, keyboardType: TextInputType.emailAddress),
        const SizedBox(height: 12),
        _lbl(context, context.tr('social_links_optional_upper')),
        _input(context, draft.instagramCtrl, context.tr('instagram_url'), accent),
        const SizedBox(height: 8),
        _input(context, draft.facebookCtrl, context.tr('facebook_url'), accent),
        const SizedBox(height: 8),
        _input(context, draft.linkedinCtrl, context.tr('linkedin_url'), accent),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_outlined, size: 18, color: Color(0xFFD97706)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('business_storefront_duration_note'),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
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
