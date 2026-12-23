import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:partener_app/managers/controller/manager_employee_details_controller.dart';
import 'package:partener_app/managers/view/widgets/employee_details_summary_widgets.dart';
import 'package:partener_app/managers/view/widgets/employee_selected_day_section.dart';
import 'package:partener_app/marketer/controller/marketer_dashboard_controller.dart';
import 'package:partener_app/models/user_model.dart';

class ManagerEmployeeDetailsScreen extends StatelessWidget {
  final UserModel employee;

  const ManagerEmployeeDetailsScreen({super.key, required this.employee});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(
      ManagerEmployeeDetailsController(),
      tag: employee.id.toString(),
    );
    if (employee.id != null &&
        controller.dashboardData.value == null &&
        !controller.isLoading.value) {
      controller.fetchEmployeeData(employee.id!);
    }

    final marketerController = Get.put(
      MarketerDashboardController(employeeIdOverride: employee.id),
      tag: 'details_emp_${employee.id}',
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF4F9F9),
      appBar: AppBar(
        title: Text(employee.name ?? 'Employee Details'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.phone_rounded, color: Colors.white),
            onPressed: () {
              if (employee.mobileNo != null) {
                launchUrl(Uri.parse('tel:${employee.mobileNo}'));
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.chat_bubble_rounded, color: Colors.white),
            onPressed: () {
              if (employee.mobileNo != null) {
                launchUrl(Uri.parse('https://wa.me/${employee.mobileNo}'));
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.date_range_rounded, color: Colors.white),
            onPressed: () async {
              final pickedRange = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                initialDateRange:
                    marketerController.selectedHistoryDateRange.value,
                builder: (context, child) {
                  return Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: ColorScheme.light(
                        primary: Colors.blue.shade700,
                        onPrimary: Colors.white,
                        surface: Colors.white,
                        onSurface: Colors.black87,
                      ),
                    ),
                    child: child!,
                  );
                },
              );
              if (pickedRange != null) {
                marketerController.fetchHistoryForRange(pickedRange);
              }
            },
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value ||
            marketerController.isHistoryLoading.value) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.blue),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            if (employee.id != null) {
              await controller.fetchEmployeeData(employee.id!);
              final currentRange =
                  marketerController.selectedHistoryDateRange.value;
              if (currentRange != null) {
                await marketerController.fetchHistoryForRange(currentRange);
              }
            }
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              EmployeeActiveRangeDisplay(
                marketerController: marketerController,
              ),
              const SizedBox(height: 12),
              EmployeeMultiDaySummaryCard(
                marketerController: marketerController,
              ),
              EmployeeHorizontalDaysTimeline(
                marketerController: marketerController,
              ),
              const SizedBox(height: 16),
              EmployeeSelectedDaySection(
                controller: controller,
                marketerController: marketerController,
              ),
              const SizedBox(height: 80),
            ],
          ),
        );
      }),
    );
  }
}
