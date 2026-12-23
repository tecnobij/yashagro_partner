import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:partener_app/managers/repo/manager_api_service.dart';
import 'package:partener_app/managers/widgets/employee_status_widgets.dart';
import 'package:partener_app/models/user_model.dart';

class SuperManagerEmployeeListController extends GetxController {
  final ManagerApiService _managerApi = ManagerApiService();

  var isLoading = false.obs;
  var errorMessage = ''.obs;
  var employees = <UserModel>[].obs;

  var userStatuses = <int, Map<String, dynamic>>{}.obs;
  var userRangeSummaries = <int, Map<String, dynamic>>{}.obs;

  final int managerId;

  SuperManagerEmployeeListController({required this.managerId});

  @override
  void onInit() {
    super.onInit();
    fetchEmployees();
  }

  Future<void> fetchEmployees() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final dataList = await _managerApi.getManagerEmployees(managerId);
      employees.value =
          dataList
              .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
              .toList();
      fetchAllWorkStatuses();
    } catch (e) {
      errorMessage.value = "Failed to load employees for this manager.";
      print(e);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchAllWorkStatuses() async {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // Merge reliable per-employee `status` from /api/manager/my-employees where available
    final myEmployees = await _managerApi.getMyEmployees();
    for (final item in myEmployees) {
      if (item is Map && item['id'] != null) {
        final id = item['id'] is int
            ? item['id'] as int
            : int.tryParse(item['id'].toString());
        if (id != null) {
          userStatuses[id] = {
            ...?userStatuses[id],
            if (item['status'] != null) 'status': item['status'],
            if (item['location'] != null) 'location': item['location'],
            if (item['location_date'] != null)
              'location_date': item['location_date'],
          };
        }
      }
    }

    final allIds = <int>{
      if (managerId > 0) managerId,
      ...employees.map((e) => e.id).whereType<int>(),
    };

    await Future.wait(
      allIds.map((userId) async {
        final rangeData = await _managerApi.fetchEmployeeRangeSummary(
          employeeId: userId,
          startDate: todayStr,
          endDate: todayStr,
        );
        if (rangeData != null) {
          userRangeSummaries[userId] = rangeData;
        }
      }),
    );
  }

  EmployeeWorkStatusInfo getWorkStatusInfo(int? userId) {
    if (userId == null) {
      return const EmployeeWorkStatusInfo(
        state: EmployeeWorkState.offline,
        loginTime: '--',
        logoutTime: '--',
      );
    }
    return EmployeeWorkStatusInfo.fromData(
      statusData: userStatuses[userId],
      rangeData: userRangeSummaries[userId],
    );
  }
}
