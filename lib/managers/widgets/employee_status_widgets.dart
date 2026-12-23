import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum EmployeeWorkState { online, logout, offline }

class EmployeeWorkStatusInfo {
  final EmployeeWorkState state;
  final String loginTime;
  final String logoutTime;

  const EmployeeWorkStatusInfo({
    required this.state,
    required this.loginTime,
    required this.logoutTime,
  });

  String get label {
    switch (state) {
      case EmployeeWorkState.online:
        return 'Online';
      case EmployeeWorkState.logout:
        return 'Logout';
      case EmployeeWorkState.offline:
        return 'Offline';
    }
  }

  Color get dotColor {
    switch (state) {
      case EmployeeWorkState.online:
        return Colors.green;
      case EmployeeWorkState.logout:
        return Colors.orange;
      case EmployeeWorkState.offline:
        return Colors.red;
    }
  }

  Color get bgColor {
    switch (state) {
      case EmployeeWorkState.online:
        return Colors.green.shade50;
      case EmployeeWorkState.logout:
        return Colors.orange.shade50;
      case EmployeeWorkState.offline:
        return Colors.red.shade50;
    }
  }

  Color get textColor {
    switch (state) {
      case EmployeeWorkState.online:
        return Colors.green.shade800;
      case EmployeeWorkState.logout:
        return Colors.orange.shade900;
      case EmployeeWorkState.offline:
        return Colors.red.shade800;
    }
  }

  static String _formatTime(dynamic rawTime) {
    if (rawTime == null) return '--';
    final str = rawTime.toString().trim();
    if (str.isEmpty) return '--';
    try {
      return DateFormat('hh:mm a').format(DateTime.parse(str).toLocal());
    } catch (_) {
      return '--';
    }
  }

  factory EmployeeWorkStatusInfo.fromData({
    Map<String, dynamic>? statusData,
    Map<String, dynamic>? rangeData,
  }) {
    final liveSession =
        statusData != null && statusData['work_session'] is Map
            ? Map<String, dynamic>.from(statusData['work_session'] as Map)
            : null;
    final rangeSession =
        rangeData != null && rangeData['work_session'] is Map
            ? Map<String, dynamic>.from(rangeData['work_session'] as Map)
            : null;

    // Extract earliest & latest location recorded_at from today's range summary
    // (fallback when backend returns work_session: null even though locations are recorded)
    final locations =
        rangeData != null && rangeData['locations'] is List
            ? rangeData['locations'] as List
            : const [];
    dynamic firstLocTime;
    dynamic lastLocTime;
    if (locations.isNotEmpty) {
      final times = locations
          .whereType<Map>()
          .map((e) => e['recorded_at']?.toString())
          .where((t) => t != null && t.isNotEmpty)
          .cast<String>()
          .toList()
        ..sort();
      if (times.isNotEmpty) {
        firstLocTime = times.first;
        lastLocTime = times.last;
      }
    }

    // Prefer today's range session for start/end times, fall back to live session or today's GPS times
    final rawStartTime =
        rangeSession?['start_time'] ?? liveSession?['start_time'] ?? firstLocTime;
    final rawEndTime = rangeSession?['end_time'] ?? liveSession?['end_time'];

    final loginTime = _formatTime(rawStartTime);
    final logoutTime = _formatTime(rawEndTime);

    // `status` comes from /api/manager/my-employees (the reliable per-employee status: "ACTIVE" / "COMPLETED")
    final myEmpStatus = statusData?['status']?.toString().toUpperCase() ?? '';
    final liveSessionStatus =
        liveSession?['status']?.toString().toUpperCase() ?? '';
    final rangeSessionStatus =
        rangeSession?['status']?.toString().toUpperCase() ?? '';
    final currentStatus =
        statusData?['current_status']?.toString().toUpperCase() ?? '';

    final bool hasTodayLocations = locations.isNotEmpty;

    final bool isOnline =
        myEmpStatus == 'ACTIVE' ||
        myEmpStatus == 'WORKING' ||
        rangeSessionStatus == 'ACTIVE' ||
        liveSessionStatus == 'ACTIVE' ||
        (myEmpStatus.isEmpty &&
            rangeSession == null &&
            hasTodayLocations) ||
        (myEmpStatus.isEmpty && currentStatus == 'WORKING');

    final bool isLoggedOut =
        !isOnline &&
        (myEmpStatus == 'COMPLETED' ||
            myEmpStatus == 'ENDED' ||
            myEmpStatus == 'LOGGED_OUT' ||
            (rawEndTime != null && rawEndTime.toString().trim().isNotEmpty) ||
            rangeSessionStatus == 'COMPLETED' ||
            rangeSessionStatus == 'ENDED' ||
            rangeSessionStatus == 'LOGGED_OUT' ||
            liveSessionStatus == 'COMPLETED' ||
            liveSessionStatus == 'ENDED' ||
            liveSessionStatus == 'LOGGED_OUT' ||
            (myEmpStatus.isEmpty &&
                (currentStatus == 'COMPLETED' || currentStatus == 'LOGOUT')));

    // Check if location_date is today for fallback logout time
    String finalLogoutTime = logoutTime;
    if (isLoggedOut && finalLogoutTime == '--') {
      final fallbackOut = lastLocTime ?? statusData?['location_date'];
      final formatted = _formatTime(fallbackOut);
      if (formatted != '--' && _isToday(fallbackOut)) {
        finalLogoutTime = formatted;
      }
    }

    final state =
        isOnline
            ? EmployeeWorkState.online
            : isLoggedOut
            ? EmployeeWorkState.logout
            : EmployeeWorkState.offline;

    return EmployeeWorkStatusInfo(
      state: state,
      loginTime: loginTime,
      logoutTime: finalLogoutTime,
    );
  }

  static bool _isToday(dynamic rawTime) {
    if (rawTime == null) return false;
    try {
      final dt = DateTime.parse(rawTime.toString()).toLocal();
      final now = DateTime.now();
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    } catch (_) {
      return false;
    }
  }
}

class EmployeeStatusBadge extends StatelessWidget {
  final EmployeeWorkStatusInfo info;

  const EmployeeStatusBadge({super.key, required this.info});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: info.bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: info.dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            info.label,
            style: TextStyle(
              color: info.textColor,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class EmployeeLoginLogoutRow extends StatelessWidget {
  final EmployeeWorkStatusInfo info;

  const EmployeeLoginLogoutRow({super.key, required this.info});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        _timeChip(
          icon: Icons.login_rounded,
          label: 'In',
          time: info.loginTime,
          color: Colors.green.shade700,
          bgColor: Colors.green.shade50,
        ),
        _timeChip(
          icon: Icons.logout_rounded,
          label: 'Out',
          time: info.logoutTime,
          color: Colors.orange.shade800,
          bgColor: Colors.orange.shade50,
        ),
      ],
    );
  }

  Widget _timeChip({
    required IconData icon,
    required String label,
    required String time,
    required Color color,
    required Color bgColor,
  }) {
    final hasTime = time != '--';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: hasTime ? bgColor : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 11,
            color: hasTime ? color : Colors.grey.shade500,
          ),
          const SizedBox(width: 3),
          Text(
            '$label: $time',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: hasTime ? color : Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}
