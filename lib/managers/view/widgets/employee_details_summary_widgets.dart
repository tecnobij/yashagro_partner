import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:partener_app/marketer/controller/marketer_dashboard_controller.dart';

class EmployeeActiveRangeDisplay extends StatelessWidget {
  final MarketerDashboardController marketerController;

  const EmployeeActiveRangeDisplay({
    super.key,
    required this.marketerController,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selectedRange = marketerController.selectedHistoryDateRange.value;
      if (selectedRange == null) return const SizedBox.shrink();

      final isSingleDay =
          selectedRange.start.year == selectedRange.end.year &&
          selectedRange.start.month == selectedRange.end.month &&
          selectedRange.start.day == selectedRange.end.day;

      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.today_rounded, size: 16, color: Colors.blue),
              const SizedBox(width: 8),
              Text(
                isSingleDay
                    ? DateFormat('yyyy-MM-dd').format(selectedRange.start)
                    : "${DateFormat('yyyy-MM-dd').format(selectedRange.start)}   to   ${DateFormat('yyyy-MM-dd').format(selectedRange.end)}",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class EmployeeHorizontalDaysTimeline extends StatelessWidget {
  final MarketerDashboardController marketerController;

  const EmployeeHorizontalDaysTimeline({
    super.key,
    required this.marketerController,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (marketerController.rangeDaysList.length <= 1) {
        return const SizedBox.shrink();
      }

      return SizedBox(
        height: 100,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: marketerController.rangeDaysList.length,
          itemBuilder: (context, index) {
            final dayData = marketerController.rangeDaysList[index];
            final date = dayData['date'] as DateTime;
            final isSelected =
                marketerController.selectedSpecificDay.value != null &&
                DateFormat('yyyy-MM-dd')
                        .format(marketerController.selectedSpecificDay.value!) ==
                    DateFormat('yyyy-MM-dd').format(date);

            final targetFarm = dayData['target_farm'] ?? 0;
            final targetStore = dayData['target_store'] ?? 0;
            final completedFarm = dayData['completed_farm'] ?? 0;
            final completedStore = dayData['completed_store'] ?? 0;
            final distance = dayData['travel_meter'] ?? 0;

            return GestureDetector(
              onTap: () => marketerController.selectSpecificDay(date),
              child: Container(
                width: 130,
                margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.blue.shade50 : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? Colors.blue.shade500
                        : Colors.grey.shade200,
                    width: isSelected ? 1.8 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEE, d MMM').format(date),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color:
                            isSelected ? Colors.blue.shade800 : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Dist: $distance km",
                      style:
                          const TextStyle(fontSize: 10, color: Colors.black54),
                    ),
                    Text(
                      "Farm: $completedFarm/$targetFarm",
                      style:
                          const TextStyle(fontSize: 9, color: Colors.black54),
                    ),
                    Text(
                      "Store: $completedStore/$targetStore",
                      style:
                          const TextStyle(fontSize: 9, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    });
  }
}

class EmployeeMultiDaySummaryCard extends StatelessWidget {
  final MarketerDashboardController marketerController;

  const EmployeeMultiDaySummaryCard({
    super.key,
    required this.marketerController,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selectedRange = marketerController.selectedHistoryDateRange.value;
      if (selectedRange == null) return const SizedBox.shrink();

      final isMultiDay =
          selectedRange.start.year != selectedRange.end.year ||
          selectedRange.start.month != selectedRange.end.month ||
          selectedRange.start.day != selectedRange.end.day;

      if (!isMultiDay) return const SizedBox.shrink();

      double totalDistance = 0.0;
      int totalMinutes = 0;
      for (var d in marketerController.rangeDaysList) {
        final distVal = d['travel_meter'];
        if (distVal != null) {
          totalDistance += double.tryParse(distVal.toString()) ?? 0.0;
        }
        final ws = d['work_session'];
        if (ws != null && ws['start_time'] != null) {
          totalMinutes +=
              int.tryParse(ws['working_minutes']?.toString() ?? '') ?? 0;
        }
      }

      final totalHours = totalMinutes ~/ 60;
      final remainingMinutes = totalMinutes % 60;
      final String workingTimeStr = totalHours > 0
          ? "${totalHours}h ${remainingMinutes}m"
          : "${remainingMinutes}m";

      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Travel & Distance Summary",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    Icon(
                      Icons.directions_walk_rounded,
                      color: Colors.blue.shade700,
                      size: 22,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${totalDistance.toStringAsFixed(1)} km",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.blue.shade900,
                      ),
                    ),
                    const Text(
                      "Total Distance",
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Container(height: 30, width: 1, color: Colors.grey.shade200),
                Column(
                  children: [
                    Icon(
                      Icons.timer_rounded,
                      color: Colors.blue.shade700,
                      size: 22,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      workingTimeStr,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.blue.shade900,
                      ),
                    ),
                    const Text(
                      "Total Working Time",
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              "Daily Breakdown",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 8),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: marketerController.rangeDaysList.length,
              separatorBuilder: (context, index) =>
                  Divider(color: Colors.grey.shade100, height: 1),
              itemBuilder: (context, index) {
                final dayData = marketerController.rangeDaysList[index];
                final date = dayData['date'] as DateTime;
                final dist = dayData['travel_meter'] ?? 0;
                final ws = dayData['work_session'];
                final hasSession = ws != null;
                final mins = hasSession
                    ? int.tryParse(ws['working_minutes']?.toString() ?? '') ?? 0
                    : 0;
                final hrs = mins ~/ 60;
                final remMins = mins % 60;
                final timeStr = hrs > 0 ? "${hrs}h ${remMins}m" : "${remMins}m";

                final isSelected =
                    marketerController.selectedSpecificDay.value != null &&
                    DateFormat('yyyy-MM-dd').format(
                          marketerController.selectedSpecificDay.value!,
                        ) ==
                        DateFormat('yyyy-MM-dd').format(date);

                Color dateColor =
                    isSelected ? Colors.blue.shade700 : Colors.black87;
                Color timeColor =
                    isSelected ? Colors.blue.shade700 : Colors.grey.shade600;
                if (!hasSession) {
                  dateColor =
                      isSelected ? Colors.red.shade700 : Colors.grey.shade500;
                  timeColor =
                      isSelected ? Colors.red.shade700 : Colors.red.shade300;
                }

                return InkWell(
                  onTap: () => marketerController.selectSpecificDay(date),
                  child: Container(
                    color: !hasSession && !isSelected
                        ? Colors.grey.shade50.withOpacity(0.5)
                        : Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                      vertical: 8.0,
                      horizontal: 8.0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 14,
                              color: !hasSession
                                  ? (isSelected
                                      ? Colors.red.shade700
                                      : Colors.grey)
                                  : (isSelected
                                      ? Colors.blue.shade700
                                      : Colors.grey),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              DateFormat('EEE, d MMM').format(date),
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: dateColor,
                                fontSize: 12,
                              ),
                            ),
                            if (!hasSession) ...[
                              const SizedBox(width: 6),
                              Text(
                                "(No Session)",
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? Colors.red.shade900
                                      : Colors.red.shade400,
                                ),
                              ),
                            ],
                          ],
                        ),
                        Row(
                          children: [
                            Text(
                              "$dist km",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: !hasSession
                                    ? Colors.grey.shade500
                                    : Colors.black87,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 1,
                              height: 10,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              timeStr,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                color: timeColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
    });
  }
}
