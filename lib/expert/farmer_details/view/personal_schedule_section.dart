import 'package:flutter/material.dart';
import 'package:partener_app/expert/farmer_details/model/personal_schedule_model.dart';

class PersonalScheduleSection extends StatefulWidget {
  final PersonalScheduleModel? schedule;
  final bool isLoading;

  const PersonalScheduleSection({
    super.key,
    required this.schedule,
    this.isLoading = false,
  });

  @override
  State<PersonalScheduleSection> createState() =>
      _PersonalScheduleSectionState();
}

class _PersonalScheduleSectionState extends State<PersonalScheduleSection> {
  String _searchQuery = '';
  bool _onlyUpcoming = false;

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    final sched = widget.schedule;
    if (sched == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text("No personal schedule available for this plot."),
        ),
      );
    }

    final currentDay = sched.currentDay;
    final bool isExpired =
        sched.expiryDate != null && sched.expiryDate!.isBefore(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top summary chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _infoChip(
              icon: Icons.today_rounded,
              label: "Current Day: Day $currentDay",
              color: Colors.green.shade700,
              bgColor: Colors.green.shade50,
            ),
            _infoChip(
              icon: Icons.list_alt_rounded,
              label: sched.isStageRequired
                  ? "Stages: ${sched.stages.length}"
                  : "Total Days: ${sched.activities.length}",
              color: Colors.blue.shade700,
              bgColor: Colors.blue.shade50,
            ),
            _infoChip(
              icon: sched.hasAccess
                  ? Icons.verified_rounded
                  : isExpired
                      ? Icons.error_outline_rounded
                      : Icons.hourglass_bottom_rounded,
              label: sched.hasAccess
                  ? "Paid Access"
                  : isExpired
                      ? "Expired"
                      : "Free Trial (${sched.freeDays}d)",
              color: sched.hasAccess
                  ? Colors.teal.shade700
                  : isExpired
                      ? Colors.red.shade700
                      : Colors.orange.shade800,
              bgColor: sched.hasAccess
                  ? Colors.teal.shade50
                  : isExpired
                      ? Colors.red.shade50
                      : Colors.orange.shade50,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Search & Filter controls
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
                decoration: InputDecoration(
                  hintText: "Search schedule...",
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF6F8F6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
            ),
            if (!sched.isStageRequired && sched.activities.isNotEmpty) ...[
              const SizedBox(width: 8),
              FilterChip(
                label: const Text(
                  "From Today",
                  style: TextStyle(fontSize: 12),
                ),
                selected: _onlyUpcoming,
                selectedColor: Colors.green.shade100,
                checkmarkColor: Colors.green.shade800,
                onSelected: (val) => setState(() => _onlyUpcoming = val),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        if (sched.isStageRequired && sched.stages.isNotEmpty)
          _buildStagesList(context, sched.stages)
        else if (sched.activities.isNotEmpty)
          _buildActivitiesList(context, sched)
        else
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text("No schedule activities found."),
            ),
          ),
      ],
    );
  }

  Widget _buildStagesList(
    BuildContext context,
    List<PersonalScheduleStage> stages,
  ) {
    final query = _searchQuery.toLowerCase();
    final filtered = stages.where((s) {
      if (query.isEmpty) return true;
      return s.stageName.toLowerCase().contains(query) ||
          s.activity.toLowerCase().contains(query) ||
          s.position.toLowerCase().contains(query);
    }).toList();

    if (filtered.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: Text("No matching stages found.")),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 420),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: filtered.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final stage = filtered[index];
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _showDetailDialog(
              context,
              title: stage.stageName,
              subtitle:
                  "Position: ${stage.position.isNotEmpty ? stage.position : 'Day ${stage.startIndex} - ${stage.endIndex}'}",
              activity: stage.activity,
            ),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FAF7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade100),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          stage.stageName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                          ),
                        ),
                      ),
                      if (stage.position.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            stage.position,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.green.shade900,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    stage.activity.isNotEmpty
                        ? stage.activity
                        : "No activity details",
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActivitiesList(
    BuildContext context,
    PersonalScheduleModel sched,
  ) {
    final currentDay = sched.currentDay;
    final query = _searchQuery.toLowerCase();

    final entries = <({int day, String activity})>[];
    for (int i = 0; i < sched.activities.length; i++) {
      final day = i - sched.daysCheck;
      final activity = sched.activities[i];
      if (_onlyUpcoming && day < currentDay) continue;
      if (query.isNotEmpty &&
          !activity.toLowerCase().contains(query) &&
          !'day $day'.contains(query)) {
        continue;
      }
      entries.add((day: day, activity: activity));
    }

    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: Text("No matching schedule days found.")),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 420),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final item = entries[index];
          final isToday = item.day == currentDay;
          final isPast = item.day < currentDay;

          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _showDetailDialog(
              context,
              title: "Day ${item.day}${isToday ? ' (Today)' : ''}",
              subtitle: sched.cropName.isNotEmpty
                  ? "Crop: ${sched.cropName}"
                  : null,
              activity: item.activity,
            ),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isToday
                    ? Colors.green.shade50
                    : isPast
                        ? Colors.grey.shade50
                        : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isToday
                      ? Colors.green.shade600
                      : Colors.grey.shade200,
                  width: isToday ? 1.5 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isToday
                          ? Colors.green.shade700
                          : isPast
                              ? Colors.grey.shade300
                              : Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Text(
                          "Day ${item.day}",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isToday
                                ? Colors.white
                                : isPast
                                    ? Colors.black54
                                    : Colors.blue.shade800,
                          ),
                        ),
                        if (isToday)
                          const Text(
                            "TODAY",
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.activity.trim().isNotEmpty
                          ? item.activity
                          : "No activity scheduled",
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: item.activity.trim().isNotEmpty
                            ? Colors.black87
                            : Colors.grey.shade500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showDetailDialog(
    BuildContext context, {
    required String title,
    String? subtitle,
    required String activity,
  }) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFFFAF9F6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: TextStyle(
            color: Colors.green.shade800,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subtitle != null && subtitle.isNotEmpty) ...[
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                activity.trim().isNotEmpty
                    ? activity
                    : "No activity scheduled for this day.",
                style: const TextStyle(fontSize: 14, color: Colors.black87),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
