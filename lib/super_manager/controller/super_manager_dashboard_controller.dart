import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:partener_app/managers/repo/manager_api_service.dart';
import 'package:partener_app/managers/widgets/employee_status_widgets.dart';
import 'package:partener_app/models/user_model.dart';
import 'package:partener_app/super_manager/repo/super_manager_api_service.dart';

class SuperManagerDashboardController extends GetxController {
  final SuperManagerApiService _apiService = SuperManagerApiService();
  final ManagerApiService _managerApi = ManagerApiService();

  var isLoading = false.obs;
  var errorMessage = ''.obs;
  var managers = <UserModel>[].obs;
  var employees = <UserModel>[].obs;

  // Search & Navigation tab states
  var currentTab = 0.obs; // 0 = Managers, 1 = Employees
  var searchQuery = ''.obs;

  // Cache for employee manager names
  var employeeManagers = <int, String>{}.obs;

  // Live status & today's work session summaries (for both employees & managers)
  var userStatuses = <int, Map<String, dynamic>>{}.obs;
  var userRangeSummaries = <int, Map<String, dynamic>>{}.obs;

  @override
  void onInit() {
    super.onInit();
    fetchAllData();
  }

  Future<void> fetchAllData() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      await Future.wait([
        fetchAllManagers(),
        fetchAllEmployees(),
      ]);
      // Load live online/offline/logout statuses & login/logout times in background
      fetchAllWorkStatuses();
    } catch (e) {
      errorMessage.value = "Failed to load dashboard data.";
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchAllWorkStatuses() async {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // Fetch /api/manager/my-employees too since it returns reliable per-employee `status`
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

    final allUserIds = <int>{
      ...employees.map((e) => e.id).whereType<int>(),
      ...managers.map((m) => m.id).whereType<int>(),
    };

    await Future.wait(
      allUserIds.map((userId) async {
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

  int get onlineEmployeesCount => employees
      .where((e) => getWorkStatusInfo(e.id).state == EmployeeWorkState.online)
      .length;

  int get logoutEmployeesCount => employees
      .where((e) => getWorkStatusInfo(e.id).state == EmployeeWorkState.logout)
      .length;

  int get offlineEmployeesCount => employees
      .where((e) => getWorkStatusInfo(e.id).state == EmployeeWorkState.offline)
      .length;

  Future<void> fetchAllManagers() async {
    try {
      final dataList = await _apiService.getAllManagers();
      managers.value = dataList
          .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      print("Error loading managers: $e");
    }
  }

  Future<void> fetchAllEmployees() async {
    try {
      final dataList = await _apiService.getAllEmployees();
      employees.value = dataList
          .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
          .toList();

      // Pre-load manager info for each employee
      for (var emp in employees) {
        if (emp.id != null) {
          fetchEmployeeManagerName(emp.id!);
        }
      }
    } catch (e) {
      print("Error loading employees: $e");
    }
  }

  Future<void> fetchEmployeeManagerName(int employeeId) async {
    if (employeeManagers.containsKey(employeeId)) return;
    try {
      final mgr = await _apiService.getEmployeeManager(employeeId);
      if (mgr != null && mgr['name'] != null) {
        employeeManagers[employeeId] = mgr['name'].toString();
      } else {
        employeeManagers[employeeId] = "No Manager";
      }
    } catch (e) {
      employeeManagers[employeeId] = "No Manager";
    }
  }

  List<UserModel> get filteredManagers {
    if (searchQuery.isEmpty) return managers;
    final query = searchQuery.value.toLowerCase();
    return managers.where((m) {
      final name = m.name?.toLowerCase() ?? '';
      final phone = m.mobileNo?.toLowerCase() ?? '';
      final email = m.email?.toLowerCase() ?? '';
      final idStr = m.id?.toString() ?? '';
      return name.contains(query) || phone.contains(query) || email.contains(query) || idStr.contains(query);
    }).toList();
  }

  List<UserModel> get filteredEmployees {
    if (searchQuery.isEmpty) return employees;
    final query = searchQuery.value.toLowerCase();
    return employees.where((e) {
      final name = e.name?.toLowerCase() ?? '';
      final phone = e.mobileNo?.toLowerCase() ?? '';
      final idStr = e.id?.toString() ?? '';
      final managerName = (employeeManagers[e.id] ?? '').toLowerCase();
      return name.contains(query) || phone.contains(query) || idStr.contains(query) || managerName.contains(query);
    }).toList();
  }

  Future<bool> reassignEmployeeManager(int employeeId, int managerId) async {
    isLoading.value = true;
    try {
      final success = await _apiService.assignManager(employeeId: employeeId, managerId: managerId);
      if (success) {
        // Clear cache and fetch again to update list
        employeeManagers.remove(employeeId);
        await fetchEmployeeManagerName(employeeId);
        Get.snackbar("Success", "Manager reassigned successfully", snackPosition: SnackPosition.BOTTOM);
        return true;
      } else {
        Get.snackbar("Error", "Failed to reassign manager", snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      Get.snackbar("Error", "An unexpected error occurred", snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
    return false;
  }
}
