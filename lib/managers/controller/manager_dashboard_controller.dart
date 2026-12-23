import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:partener_app/managers/repo/manager_api_service.dart';
import 'package:partener_app/models/user_model.dart';
import 'package:partener_app/services/shared_prefs.dart';
import 'package:partener_app/services/api_service.dart';

class ManagerDashboardController extends GetxController {
  final ManagerApiService _managerApi = ManagerApiService();
  final ApiService _apiService = ApiService();

  var isLoading = false.obs;
  var isActionLoading = false.obs;
  var employees = <UserModel>[].obs;
  var errorMessage = ''.obs;
  var managerProfile = Rxn<UserModel>();

  @override
  void onInit() {
    super.onInit();
    loadPreferences();
    fetchInitialData();
  }

  Future<void> loadPreferences() async {
    isMapView.value = await SharedPrefs.getMapViewPreference();
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      managerProfile.value = await _apiService.fetchUserProfile();
      await fetchMyEmployees();
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchMyEmployees() async {
    try {
      final dataList = await _managerApi.getMyEmployees();
      final List<UserModel> loaded = [];
      for (final item in dataList) {
        if (item is Map<String, dynamic>) {
          final user = UserModel.fromJson(item);
          loaded.add(user);
          if (user.id != null) {
            // Preserve live status/location/location_date returned directly by /api/manager/my-employees
            employeeStatuses[user.id!] = {
              ...?employeeStatuses[user.id!],
              if (item['status'] != null) 'status': item['status'],
              if (item['location'] != null) 'location': item['location'],
              if (item['location_date'] != null)
                'location_date': item['location_date'],
            };
            if (item['location'] != null) {
              _setEmployeeLocation(user.id!, item['location'].toString());
            }
          }
        }
      }
      employees.value = loaded;
    } catch (e) {
      errorMessage.value = "Failed to load employees.";
      print(e);
    }
    // Fetch today's range summary & dashboard details in the background
    fetchAllEmployeeLocations();
  }

  void _setEmployeeLocation(int empId, String locStr) {
    final parts = locStr.split(',');
    if (parts.length >= 2) {
      final lat = double.tryParse(parts[0].trim());
      final lng = double.tryParse(parts[1].trim());
      if (lat != null && lng != null) {
        employeeLocations[empId] = LatLng(lat, lng);
      }
    }
  }

  var isMapView = false.obs;
  var employeeLocations = <int, LatLng>{}.obs;
  var employeeStatuses = <int, Map<String, dynamic>>{}.obs;
  var employeeRangeSummaries = <int, Map<String, dynamic>>{}.obs;

  void toggleMapView(bool value) {
    isMapView.value = value;
    SharedPrefs.saveMapViewPreference(value);
    if (value && employeeLocations.isEmpty) {
      fetchAllEmployeeLocations();
    }
  }

  Future<void> fetchAllEmployeeLocations() async {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await Future.wait(
      employees.where((emp) => emp.id != null).map((emp) async {
        final empId = emp.id!;
        final rangeData = await _managerApi.fetchEmployeeRangeSummary(
          employeeId: empId,
          startDate: todayStr,
          endDate: todayStr,
        );

        if (rangeData != null) {
          employeeRangeSummaries[empId] = rangeData;
          // Use latest recorded location from today's range summary if available
          final locs = rangeData['locations'];
          if (locs is List && locs.isNotEmpty) {
            final last = locs.last;
            if (last is Map && last['location'] != null) {
              _setEmployeeLocation(empId, last['location'].toString());
            }
          }
        }
      }),
    );
  }

  var selectedEmployeeId = Rxn<int>();
  var selectedEmployeeRange = Rxn<Map<String, dynamic>>();
  var isRangeLoading = false.obs;

  Future<void> selectEmployeeOnMap(int employeeId) async {
    selectedEmployeeId.value = employeeId;
    selectedEmployeeRange.value = null;
    isRangeLoading.value = true;
    try {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final rangeData = await _managerApi.fetchEmployeeRangeSummary(
        employeeId: employeeId,
        startDate: todayStr,
        endDate: todayStr,
      );
      selectedEmployeeRange.value = rangeData;
    } catch (e) {
      print("Error fetching employee range summary: $e");
    } finally {
      isRangeLoading.value = false;
    }
  }
}
