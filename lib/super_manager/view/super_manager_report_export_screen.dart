import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:partener_app/managers/repo/manager_api_service.dart';
import 'package:partener_app/models/user_model.dart';
import 'package:partener_app/super_manager/controller/super_manager_dashboard_controller.dart';
import 'package:partener_app/super_manager/service/super_manager_pdf_report_service.dart';

class SuperManagerReportExportScreen extends StatefulWidget {
  const SuperManagerReportExportScreen({super.key});

  @override
  State<SuperManagerReportExportScreen> createState() =>
      _SuperManagerReportExportScreenState();
}

class _SuperManagerReportExportScreenState
    extends State<SuperManagerReportExportScreen> {
  final ManagerApiService _managerApi = ManagerApiService();
  late final SuperManagerDashboardController _dashboardController;

  bool _allEmployees = true;
  bool _includeManagers = false;
  UserModel? _selectedUser;

  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now();

  bool _isGenerating = false;
  int _completedCount = 0;
  int _totalCount = 0;
  File? _lastGeneratedFile;
  String? _errorMessage;

  final DateFormat _displayDate = DateFormat('dd MMM yyyy');
  final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    _dashboardController = Get.isRegistered<SuperManagerDashboardController>()
        ? Get.find<SuperManagerDashboardController>()
        : Get.put(SuperManagerDashboardController());
  }

  List<({UserModel user, String role})> get _selectableUsers {
    final list = <({UserModel user, String role})>[];
    for (final emp in _dashboardController.employees) {
      list.add((user: emp, role: 'Marketer'));
    }
    for (final mgr in _dashboardController.managers) {
      list.add((user: mgr, role: 'Manager'));
    }
    return list;
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom ? _fromDate : _toDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.purple.shade700,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _fromDate = picked;
        if (_fromDate.isAfter(_toDate)) {
          _toDate = _fromDate;
        }
      } else {
        _toDate = picked;
        if (_toDate.isBefore(_fromDate)) {
          _fromDate = _toDate;
        }
      }
      _errorMessage = null;
    });
  }

  void _applyPreset(String preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      if (preset == 'TODAY') {
        _fromDate = today;
        _toDate = today;
      } else if (preset == 'LAST_7') {
        _fromDate = today.subtract(const Duration(days: 6));
        _toDate = today;
      } else if (preset == 'THIS_MONTH') {
        _fromDate = DateTime(now.year, now.month, 1);
        _toDate = today;
      }
      _errorMessage = null;
    });
  }

  Future<void> _exportPdf() async {
    if (_isGenerating) return;

    final targets = <({UserModel user, String role})>[];
    if (_allEmployees) {
      for (final e in _dashboardController.employees) {
        if (e.id != null) targets.add((user: e, role: 'Marketer'));
      }
      if (_includeManagers) {
        for (final m in _dashboardController.managers) {
          if (m.id != null) targets.add((user: m, role: 'Manager'));
        }
      }
    } else {
      if (_selectedUser == null || _selectedUser!.id == null) {
        setState(() {
          _errorMessage = 'Please select an employee first.';
        });
        return;
      }
      final isMgr = _dashboardController.managers
          .any((m) => m.id == _selectedUser!.id);
      targets.add((user: _selectedUser!, role: isMgr ? 'Manager' : 'Marketer'));
    }

    if (targets.isEmpty) {
      setState(() {
        _errorMessage = 'No employees found to export.';
      });
      return;
    }

    setState(() {
      _isGenerating = true;
      _completedCount = 0;
      _totalCount = targets.length;
      _errorMessage = null;
      _lastGeneratedFile = null;
    });

    try {
      final startStr = _apiDate.format(_fromDate);
      final endStr = _apiDate.format(_toDate);
      final rows = <EmployeeReportRow>[];

      // Fetch in batches of 4 to stay fast without overwhelming the API
      const batchSize = 4;
      for (int i = 0; i < targets.length; i += batchSize) {
        final batch = targets.skip(i).take(batchSize).toList();
        final batchResults = await Future.wait(
          batch.map((entry) async {
            final userId = entry.user.id!;
            final rangeData = await _managerApi.fetchEmployeeRangeSummary(
              employeeId: userId,
              startDate: startStr,
              endDate: endStr,
            );
            final statusData = _dashboardController.userStatuses[userId];
            final managerName = entry.role == 'Manager'
                ? '-'
                : (_dashboardController.employeeManagers[userId] ?? 'N/A');

            return EmployeeReportRow(
              user: entry.user,
              roleLabel: entry.role,
              managerName: managerName,
              statusData: statusData,
              rangeData: rangeData,
            );
          }),
        );
        rows.addAll(batchResults);
        if (mounted) {
          setState(() {
            _completedCount = rows.length;
          });
        }
      }

      final scopeTitle = _allEmployees
          ? (_includeManagers
              ? 'All Employees & Managers'
              : 'All Employees')
          : (_selectedUser!.name ?? 'Employee ${_selectedUser!.id}');

      final file = await SuperManagerPdfReportService.generateReportPdf(
        rows: rows,
        fromDate: _fromDate,
        toDate: _toDate,
        isAllEmployees: _allEmployees,
        scopeTitle: scopeTitle,
      );

      if (mounted) {
        setState(() {
          _lastGeneratedFile = file;
        });
      }

      await SuperManagerPdfReportService.openPdf(file);

      if (mounted) {
        Get.snackbar(
          'PDF Exported',
          'Report saved and opened successfully.',
          backgroundColor: Colors.green.shade600,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to generate PDF report: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
      }
    }
  }

  Future<void> _showEmployeePicker() async {
    final searchQuery = ''.obs;
    final all = _selectableUsers;

    final picked = await showModalBottomSheet<UserModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          minChildSize: 0.45,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF4F9F9),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Select Employee',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (val) => searchQuery.value = val,
                    decoration: InputDecoration(
                      hintText: 'Search by name, ID, phone...',
                      prefixIcon: const Icon(Icons.search, color: Colors.grey),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Obx(() {
                      final q = searchQuery.value.toLowerCase();
                      final filtered = all.where((entry) {
                        if (q.isEmpty) return true;
                        final u = entry.user;
                        return (u.name?.toLowerCase().contains(q) ?? false) ||
                            (u.mobileNo?.toLowerCase().contains(q) ?? false) ||
                            (u.id?.toString().contains(q) ?? false) ||
                            entry.role.toLowerCase().contains(q);
                      }).toList();

                      if (filtered.isEmpty) {
                        return const Center(
                          child: Text('No matching employees found.'),
                        );
                      }

                      return ListView.builder(
                        controller: scrollController,
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final entry = filtered[index];
                          final u = entry.user;
                          final isMgr = entry.role == 'Manager';
                          final isSelected = _selectedUser?.id == u.id;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: isSelected
                                  ? Border.all(
                                      color: Colors.purple.shade400,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: ListTile(
                              onTap: () => Navigator.pop(context, u),
                              leading: CircleAvatar(
                                backgroundColor: isMgr
                                    ? Colors.purple.shade50
                                    : Colors.blue.shade50,
                                child: Icon(
                                  Icons.person,
                                  color: isMgr
                                      ? Colors.purple.shade600
                                      : Colors.blue.shade600,
                                ),
                              ),
                              title: Text(
                                u.name ?? 'Unknown',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Text(
                                'ID: ${u.id ?? 'N/A'}  •  ${u.mobileNo ?? 'No Phone'}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isMgr
                                      ? Colors.purple.shade50
                                      : Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  entry.role,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isMgr
                                        ? Colors.purple.shade700
                                        : Colors.blue.shade700,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    }),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedUser = picked;
        _errorMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F9F9),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          'Export Report (PDF)',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          final empCount = _dashboardController.employees.length;
          final mgrCount = _dashboardController.managers.length;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Header Banner
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.purple.shade800, Colors.purple.shade500],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Employee Work Report',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Export status, login/logout times, distance & visit logs to PDF.',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.88),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Scope Card
              _sectionCard(
                title: '1. Select Report Scope',
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _scopeOption(
                            label: 'All Employees',
                            subtitle: '$empCount marketers',
                            icon: Icons.groups_rounded,
                            selected: _allEmployees,
                            onTap: () => setState(() {
                              _allEmployees = true;
                              _errorMessage = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _scopeOption(
                            label: 'Single Employee',
                            subtitle: 'Pick 1 person',
                            icon: Icons.person_search_rounded,
                            selected: !_allEmployees,
                            onTap: () => setState(() {
                              _allEmployees = false;
                              _errorMessage = null;
                            }),
                          ),
                        ),
                      ],
                    ),
                    if (_allEmployees) ...[
                      const SizedBox(height: 10),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: Colors.purple.shade700,
                        value: _includeManagers,
                        onChanged: (val) =>
                            setState(() => _includeManagers = val ?? false),
                        title: Text(
                          'Also include Managers ($mgrCount)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _showEmployeePicker,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.person_outline_rounded,
                                color: Colors.purple.shade700,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _selectedUser != null
                                      ? '${_selectedUser!.name ?? 'Unknown'} (ID: ${_selectedUser!.id ?? '-'})'
                                      : 'Tap to choose an employee...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: _selectedUser != null
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: _selectedUser != null
                                        ? Colors.black87
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Colors.grey.shade600,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Date Range Card
              _sectionCard(
                title: '2. Select Date Range',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _dateTile(
                            label: 'From Date',
                            value: _displayDate.format(_fromDate),
                            onTap: () => _pickDate(isFrom: true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _dateTile(
                            label: 'To Date',
                            value: _displayDate.format(_toDate),
                            onTap: () => _pickDate(isFrom: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _presetChip('Today', () => _applyPreset('TODAY')),
                        _presetChip(
                          'Last 7 Days',
                          () => _applyPreset('LAST_7'),
                        ),
                        _presetChip(
                          'This Month',
                          () => _applyPreset('THIS_MONTH'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Colors.red.shade800,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 22),

              // Export Button
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isGenerating ? null : _exportPdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple.shade700,
                    disabledBackgroundColor: Colors.purple.shade300,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 3,
                  ),
                  icon: _isGenerating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_rounded),
                  label: Text(
                    _isGenerating
                        ? 'Generating... ($_completedCount / $_totalCount)'
                        : 'Export Report as PDF',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              if (_lastGeneratedFile != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green.shade700),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Saved: ${_lastGeneratedFile!.path.split('/').last}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.green.shade900,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () => SuperManagerPdfReportService.openPdf(
                          _lastGeneratedFile!,
                        ),
                        child: const Text('Open'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }),
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _scopeOption({
    required String label,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? Colors.purple.shade50 : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? Colors.purple.shade600 : Colors.grey.shade300,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected ? Colors.purple.shade700 : Colors.grey.shade600,
              size: 24,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color:
                    selected ? Colors.purple.shade900 : Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateTile({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 15,
                  color: Colors.purple.shade700,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _presetChip(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.purple.shade800,
        ),
      ),
      backgroundColor: Colors.purple.shade50,
      side: BorderSide(color: Colors.purple.shade200),
      onPressed: onTap,
    );
  }
}
