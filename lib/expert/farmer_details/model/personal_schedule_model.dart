class PersonalScheduleStage {
  final int id;
  final String stageName;
  final int startIndex;
  final int endIndex;
  final String activity;
  final String position;

  PersonalScheduleStage({
    required this.id,
    required this.stageName,
    required this.startIndex,
    required this.endIndex,
    required this.activity,
    required this.position,
  });

  factory PersonalScheduleStage.fromJson(Map<String, dynamic> json) {
    return PersonalScheduleStage(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      stageName: json['stage_name']?.toString() ?? 'Stage',
      startIndex: int.tryParse(json['start_index']?.toString() ?? '0') ?? 0,
      endIndex: int.tryParse(json['end_index']?.toString() ?? '0') ?? 0,
      activity: json['activity']?.toString() ?? '',
      position: json['position']?.toString() ?? '',
    );
  }
}

class PersonalScheduleModel {
  final bool hasAccess;
  final DateTime? displayDate;
  final int daysCheck;
  final List<String> activities;
  final bool isStageRequired;
  final List<PersonalScheduleStage> stages;
  final DateTime? expiryDate;
  final int freeDays;
  final int extraDays;
  final String cropName;

  PersonalScheduleModel({
    required this.hasAccess,
    this.displayDate,
    required this.daysCheck,
    required this.activities,
    required this.isStageRequired,
    required this.stages,
    this.expiryDate,
    this.freeDays = 0,
    this.extraDays = 0,
    this.cropName = '',
  });

  int get currentDay {
    if (displayDate == null) return 0;
    final adjusted = displayDate!.subtract(Duration(days: daysCheck));
    return DateTime.now().difference(adjusted).inDays - daysCheck;
  }

  factory PersonalScheduleModel.fromJson(Map<String, dynamic> json) {
    final plot = json['plot'] is Map<String, dynamic>
        ? json['plot'] as Map<String, dynamic>
        : <String, dynamic>{};
    final sched = json['schedule'] is Map<String, dynamic>
        ? json['schedule'] as Map<String, dynamic>
        : <String, dynamic>{};
    final cropDetails = json['cropDetails'] is Map<String, dynamic>
        ? json['cropDetails'] as Map<String, dynamic>
        : <String, dynamic>{};

    DateTime? displayDate;
    if (plot['planting_date'] != null) {
      displayDate = DateTime.tryParse(plot['planting_date'].toString());
    } else if (plot['prunning_date'] != null) {
      displayDate = DateTime.tryParse(plot['prunning_date'].toString());
    } else if (plot['start_date'] != null) {
      displayDate = DateTime.tryParse(plot['start_date'].toString());
    }

    final bool isStageRequired = cropDetails['is_stage_required'] == true;
    final List<PersonalScheduleStage> stages = isStageRequired
        ? (json['stages'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map((e) => PersonalScheduleStage.fromJson(e))
            .toList()
        : [];

    final List<String> activities = sched['activity'] is List
        ? (sched['activity'] as List).map((e) => e?.toString() ?? '').toList()
        : <String>[];

    return PersonalScheduleModel(
      hasAccess: plot['has_access'] == true,
      displayDate: displayDate,
      daysCheck: int.tryParse(sched['dayscheck']?.toString() ?? '0') ?? 0,
      activities: activities,
      isStageRequired: isStageRequired,
      stages: stages,
      expiryDate: plot['expiry_date'] != null
          ? DateTime.tryParse(plot['expiry_date'].toString())
          : null,
      freeDays: int.tryParse(cropDetails['free_days']?.toString() ?? '0') ?? 0,
      extraDays: int.tryParse(cropDetails['extra_days']?.toString() ?? '0') ?? 0,
      cropName: cropDetails['crop_name']?.toString() ?? '',
    );
  }
}
