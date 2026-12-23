import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:partener_app/constants.dart';
import 'package:partener_app/managers/controller/manager_employee_details_controller.dart';
import 'package:partener_app/marketer/controller/marketer_dashboard_controller.dart';
import 'package:partener_app/services/routing_service.dart';
import 'package:url_launcher/url_launcher.dart';

class EmployeeSelectedDaySection extends StatelessWidget {
  final ManagerEmployeeDetailsController controller;
  final MarketerDashboardController marketerController;

  const EmployeeSelectedDaySection({
    super.key,
    required this.controller,
    required this.marketerController,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (marketerController.specificDayDetails.isEmpty) {
        return const Center(
          child: Text("No tracking records found for this day."),
        );
      }

      final dayData = marketerController.specificDayDetails;
      final workSession = dayData['work_session'];
      final travelMeter = dayData['travel_meter'] ?? 0;
      final locations = dayData['locations'] as List<dynamic>? ?? [];
      final visits = dayData['visits'] as List<dynamic>? ?? [];

      final List<LatLng> routePoints = [];

      // Sort locations chronologically
      final sortedLocations = List<dynamic>.from(locations);
      sortedLocations.sort((a, b) {
        final aTime =
            a['recorded_at']?.toString() ?? a['created_at']?.toString() ?? '';
        final bTime =
            b['recorded_at']?.toString() ?? b['created_at']?.toString() ?? '';
        return aTime.compareTo(bTime);
      });

      for (var loc in sortedLocations) {
        final locStr = loc['location'] as String?;
        if (locStr != null) {
          final accuracyVal = loc['accuracy'];
          final accuracy = double.tryParse(accuracyVal?.toString() ?? '') ?? 0.0;
          if (accuracy > 100) continue;
          final parts = locStr.split(',');
          if (parts.length == 2) {
            final lat = double.tryParse(parts[0].trim());
            final lon = double.tryParse(parts[1].trim());
            if (lat != null && lon != null) {
              routePoints.add(LatLng(lat, lon));
            }
          }
        }
      }

      final LatLng mapCenter = routePoints.isNotEmpty
          ? routePoints.last
          : const LatLng(20.5937, 78.9629);

      // Sort visits ascending
      final sortedVisits = List<dynamic>.from(visits);
      sortedVisits.sort((a, b) {
        final aTime = a['created_at'] != null
            ? DateTime.parse(a['created_at'])
            : DateTime.now();
        final bTime = b['created_at'] != null
            ? DateTime.parse(b['created_at'])
            : DateTime.now();
        return aTime.compareTo(bTime);
      });

      final currentFilter = controller.selectedFilter.value;
      final filteredVisits = sortedVisits.where((v) {
        if (currentFilter == 'ALL') return true;
        return v['type'] == currentFilter;
      }).toList();

      // Parse session times (fall back to earliest recorded location when work_session is null)
      String loginTime = 'N/A';
      String logoutTime = 'N/A';
      final rawStartTime =
          (workSession != null ? workSession['start_time'] : null) ??
          (sortedLocations.isNotEmpty
              ? (sortedLocations.first['recorded_at'] ??
                  sortedLocations.first['created_at'])
              : null);
      if (rawStartTime != null && rawStartTime.toString().trim().isNotEmpty) {
        try {
          loginTime = DateFormat('hh:mm a')
              .format(DateTime.parse(rawStartTime.toString()).toLocal());
        } catch (_) {}
      }
      if (workSession != null && workSession['end_time'] != null) {
        try {
          logoutTime = DateFormat('hh:mm a')
              .format(DateTime.parse(workSession['end_time'].toString()).toLocal());
        } catch (_) {}
      }

      final startImages = workSession != null
          ? workSession['start_work_images'] as List<dynamic>? ?? []
          : [];
      final endImages = workSession != null
          ? workSession['end_work_images'] as List<dynamic>? ?? []
          : [];
      final startMeter =
          workSession != null ? workSession['start_work_meter'] ?? 'N/A' : 'N/A';
      final endMeter =
          workSession != null ? workSession['end_work_meter'] ?? 'N/A' : 'N/A';

      final selectedDate =
          marketerController.selectedSpecificDay.value ?? DateTime.now();
      final daySummary = marketerController.rangeDaysList.firstWhereOrNull(
        (d) =>
            DateFormat('yyyy-MM-dd').format(d['date'] as DateTime) ==
            DateFormat('yyyy-MM-dd').format(selectedDate),
      );
      final targetFarm = daySummary != null ? daySummary['target_farm'] ?? 0 : 0;
      final completedFarm =
          daySummary != null ? daySummary['completed_farm'] ?? 0 : 0;
      final targetStore =
          daySummary != null ? daySummary['target_store'] ?? 0 : 0;
      final completedStore =
          daySummary != null ? daySummary['completed_store'] ?? 0 : 0;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Stats
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStatPill("Distance", "$travelMeter km",
                      Icons.directions_walk_rounded, Colors.purple),
                  const SizedBox(width: 16),
                  _buildStatPill(
                      "Login Time", loginTime, Icons.login_rounded, Colors.green),
                  const SizedBox(width: 16),
                  _buildStatPill(
                      "Login KM", "$startMeter km", Icons.speed_rounded, Colors.teal),
                  const SizedBox(width: 16),
                  _buildStatPill(
                      "Logout Time", logoutTime, Icons.logout_rounded, Colors.red),
                  const SizedBox(width: 16),
                  _buildStatPill(
                      "Logout KM", "$endMeter km", Icons.flag_rounded, Colors.indigo),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Target Progress card
          _buildTargetProgressCard(
            completedFarm,
            targetFarm,
            completedStore,
            targetStore,
          ),
          const SizedBox(height: 16),

          // Route Map
          _buildRouteMap(
            context,
            dayData: dayData,
            routePoints: routePoints,
            mapCenter: mapCenter,
            visits: visits,
            sortedVisits: sortedVisits,
          ),
          const SizedBox(height: 16),

          // Odometer Photos Cards
          if (startImages.isNotEmpty || endImages.isNotEmpty) ...[
            _buildOdometerPhotos(context, startImages, endImages),
            const SizedBox(height: 16),
          ],

          // Route Stops
          if (sortedVisits.isNotEmpty) ...[
            _buildRouteStops(sortedVisits),
            const SizedBox(height: 16),
          ],

          // Marked Visits Title and Filter Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Marked Visits",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.black87,
                ),
              ),
              Row(
                children: [
                  _buildFilterChip("All", 'ALL', currentFilter),
                  const SizedBox(width: 4),
                  _buildFilterChip("Farm", 'FARM_VISIT', currentFilter),
                  const SizedBox(width: 4),
                  _buildFilterChip("Store", 'CUSTOMER_VISIT', currentFilter),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Visits timeline
          if (filteredVisits.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              alignment: Alignment.center,
              child: Text(
                "No visits recorded matching filter.",
                style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredVisits.length,
              itemBuilder: (context, index) =>
                  _buildVisitTile(filteredVisits[index]),
            ),
        ],
      );
    });
  }

  Widget _buildRouteMap(
    BuildContext context, {
    required Map<String, dynamic> dayData,
    required List<LatLng> routePoints,
    required LatLng mapCenter,
    required List<dynamic> visits,
    required List<dynamic> sortedVisits,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 250,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            FlutterMap(
              key: ValueKey('details-map-${routePoints.length}-${dayData['date']}'),
              options: MapOptions(
                initialCenter: mapCenter,
                initialZoom: routePoints.isNotEmpty ? 14.5 : 5.0,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.partener_app',
                ),
                if (routePoints.isNotEmpty)
                  RoadPolylineLayer(
                    rawPoints: routePoints,
                    color: Colors.blue.shade700,
                    strokeWidth: 4.5,
                  ),
                MarkerLayer(
                  markers: [
                    if (routePoints.isNotEmpty)
                      Marker(
                        point: routePoints.first,
                        width: 30,
                        height: 30,
                        child: GestureDetector(
                          onTap: () => RoutingService.launchGoogleMapsStop(
                            routePoints.first,
                            name: 'Start Location',
                          ),
                          child: const Icon(
                            Icons.trip_origin_rounded,
                            color: Colors.green,
                            size: 20,
                          ),
                        ),
                      ),
                    ...visits.map((v) {
                      final lat = double.tryParse(v['latitude']?.toString() ?? '');
                      final lon = double.tryParse(v['longitude']?.toString() ?? '');
                      if (lat == null || lon == null) {
                        return const Marker(
                          point: LatLng(0, 0),
                          child: SizedBox.shrink(),
                        );
                      }
                      final isFarm = v['type'] == 'FARM_VISIT';
                      return Marker(
                        point: LatLng(lat, lon),
                        width: 38,
                        height: 38,
                        child: GestureDetector(
                          onTap: () => _showVisitDetailsBottomSheet(context, v),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isFarm
                                  ? Colors.green.shade600
                                  : Colors.orange.shade600,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.15),
                                  blurRadius: 6,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(
                              isFarm
                                  ? Icons.agriculture_rounded
                                  : Icons.storefront_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
            if (routePoints.isNotEmpty)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.map_rounded, color: Colors.blue),
                    tooltip: "Open in Google Maps",
                    onPressed: () {
                      final visitStops = sortedVisits
                          .map((v) {
                            final lat =
                                double.tryParse(v['latitude']?.toString() ?? '');
                            final lon =
                                double.tryParse(v['longitude']?.toString() ?? '');
                            if (lat == null || lon == null) return null;
                            final payload =
                                v['payload'] as Map<String, dynamic>? ?? {};
                            final name =
                                payload['customer_name']?.toString() ?? '';
                            return {'lat': lat, 'lon': lon, 'name': name};
                          })
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      RoutingService.launchGoogleMapsWithStops(
                        routePoints,
                        visitStops,
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOdometerPhotos(
    BuildContext context,
    List<dynamic> startImages,
    List<dynamic> endImages,
  ) {
    final List<String> galleryPhotos = [
      for (var img in startImages) '${ApiRoutes.baseUri}${img['url']}',
      for (var img in endImages) '${ApiRoutes.baseUri}${img['url']}',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (startImages.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 8.0, top: 4.0),
            child: Text(
              "Login / Odometer Start Photos",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.black87,
              ),
            ),
          ),
          _buildPhotoRow(context, startImages, galleryPhotos, 0, "Login Photo"),
          const SizedBox(height: 12),
        ],
        if (endImages.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 8.0),
            child: Text(
              "Logout / Odometer End Photos",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.black87,
              ),
            ),
          ),
          _buildPhotoRow(
            context,
            endImages,
            galleryPhotos,
            startImages.length,
            "Logout Photo",
          ),
        ],
      ],
    );
  }

  Widget _buildPhotoRow(
    BuildContext context,
    List<dynamic> images,
    List<String> galleryPhotos,
    int offset,
    String labelPrefix,
  ) {
    return Row(
      children: List.generate(images.length, (idx) {
        final img = images[idx];
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: idx < images.length - 1 ? 8 : 0),
            child: GestureDetector(
              onTap: () =>
                  _showGalleryDialog(context, galleryPhotos, offset + idx),
              child: Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      child: Image.network(
                        '${ApiRoutes.baseUri}${img['url']}',
                        height: 100,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 100,
                          color: Colors.grey.shade100,
                          child: const Icon(
                            Icons.broken_image_rounded,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        "$labelPrefix ${idx + 1}",
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildRouteStops(List<dynamic> sortedVisits) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.blue.shade100),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.route_rounded, size: 14, color: Colors.blue.shade700),
                  const SizedBox(width: 6),
                  Text(
                    "Route Stops (${sortedVisits.length})",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.blue.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              "Tap to open in Maps",
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 72,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: sortedVisits.length,
            itemBuilder: (context, idx) {
              final v = sortedVisits[idx];
              final lat = double.tryParse(v['latitude']?.toString() ?? '');
              final lon = double.tryParse(v['longitude']?.toString() ?? '');
              final payload = v['payload'] as Map<String, dynamic>? ?? {};
              final name =
                  payload['customer_name']?.toString() ?? 'Stop ${idx + 1}';
              final isFarm = v['type'] == 'FARM_VISIT';
              final canOpen = lat != null && lon != null;

              return GestureDetector(
                onTap: canOpen
                    ? () => RoutingService.launchGoogleMapsStop(
                          LatLng(lat, lon),
                          name: name,
                        )
                    : null,
                child: Container(
                  width: 90,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isFarm
                          ? Colors.green.shade200
                          : Colors.orange.shade200,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        alignment: Alignment.topRight,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isFarm
                                  ? Colors.green.shade50
                                  : Colors.orange.shade50,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isFarm
                                  ? Icons.agriculture_rounded
                                  : Icons.storefront_rounded,
                              size: 16,
                              color: isFarm
                                  ? Colors.green.shade700
                                  : Colors.orange.shade700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${idx + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (canOpen)
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 10,
                          color: Colors.blue.shade400,
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildVisitTile(dynamic v) {
    final isFarm = v['type'] == 'FARM_VISIT';
    final time = v['created_at'] != null
        ? DateFormat('hh:mm a')
            .format(DateTime.parse(v['created_at']).toLocal())
        : 'N/A';
    final payload = v['payload'] as Map<String, dynamic>? ?? {};
    final name = payload['customer_name']?.toString() ?? 'Unknown Customer';
    final phone = payload['mobile_no']?.toString() ?? 'N/A';
    final crop = payload['crop_name']?.toString();

    return GestureDetector(
      onTap: () {
        final lat = double.tryParse(v['latitude']?.toString() ?? '');
        final lon = double.tryParse(v['longitude']?.toString() ?? '');
        if (lat != null && lon != null) {
          RoutingService.launchGoogleMapsStop(LatLng(lat, lon), name: name);
        }
      },
      child: Card(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isFarm ? Colors.green.shade50 : Colors.orange.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isFarm ? Icons.agriculture_rounded : Icons.storefront_rounded,
              color: isFarm ? Colors.green.shade700 : Colors.orange.shade700,
              size: 20,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              Icon(
                Icons.open_in_new_rounded,
                size: 13,
                color: Colors.blue.shade400,
              ),
            ],
          ),
          subtitle: Text(
            isFarm
                ? "Farm Visit • $crop\nPhone: $phone"
                : "Store Visit\nPhone: $phone",
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (phone != 'N/A' && phone.isNotEmpty) ...[
                IconButton(
                  icon: const Icon(Icons.phone_rounded,
                      color: Colors.green, size: 18),
                  onPressed: () => launchUrl(Uri.parse('tel:$phone')),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                IconButton(
                  icon: const Icon(Icons.chat_bubble_rounded,
                      color: Colors.blue, size: 18),
                  onPressed: () => launchUrl(Uri.parse('https://wa.me/$phone')),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
              ],
              const SizedBox(width: 4),
              Text(
                time,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatPill(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: Colors.black87,
          ),
        ),
        Text(
          title,
          style: TextStyle(
            color: Colors.grey.shade500,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, String value, String currentFilter) {
    final isSelected = currentFilter == value;
    return GestureDetector(
      onTap: () => controller.setFilter(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue.shade700 : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Colors.blue.shade700 : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey.shade700,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildTargetProgressCard(
    int compFarm,
    int totalFarm,
    int compStore,
    int totalStore,
  ) {
    return Container(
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
            "Today's Target Progress",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _buildProgressItem("Farm Visits", compFarm, totalFarm, Colors.green),
          const SizedBox(height: 12),
          _buildProgressItem(
              "Store/Shop Visits", compStore, totalStore, Colors.orange),
        ],
      ),
    );
  }

  Widget _buildProgressItem(
    String label,
    int completed,
    int total,
    Color color,
  ) {
    final double percent =
        total > 0 ? (completed / total).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
            Text(
              "$completed / $total",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percent,
            backgroundColor: color.withOpacity(0.1),
            color: color,
            minHeight: 8,
          ),
        ),
      ],
    );
  }

  void _showGalleryDialog(
    BuildContext context,
    List<String> imageUrls,
    int initialIndex,
  ) {
    final pageController = PageController(initialPage: initialIndex);
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            PageView.builder(
              controller: pageController,
              itemCount: imageUrls.length,
              itemBuilder: (context, index) {
                return InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.network(
                      imageUrls[index],
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Container(
                        padding: const EdgeInsets.all(20),
                        color: Colors.white,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.broken_image_rounded,
                                size: 48, color: Colors.red),
                            SizedBox(height: 8),
                            Text("Failed to load image"),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 40,
              right: 20,
              child: CircleAvatar(
                backgroundColor: Colors.white24,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            if (imageUrls.length > 1)
              Positioned(
                bottom: 40,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: ListenableBuilder(
                    listenable: pageController,
                    builder: (context, child) {
                      final currentPage = (pageController.hasClients
                              ? pageController.page?.round()
                              : initialIndex) ??
                          initialIndex;
                      return Text(
                        "${currentPage + 1} / ${imageUrls.length}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showVisitDetailsBottomSheet(
    BuildContext context,
    Map<String, dynamic> visit,
  ) {
    final isFarm = visit['type'] == 'FARM_VISIT';
    final payload = visit['payload'] as Map<String, dynamic>? ?? {};
    final name = payload['customer_name']?.toString() ?? 'Unknown Customer';
    final phone = payload['mobile_no']?.toString() ?? 'N/A';
    final crop = payload['crop_name']?.toString() ?? 'N/A';
    final remarks = visit['remarks']?.toString() ?? 'No remarks';
    final time = visit['created_at'] != null
        ? DateFormat('hh:mm a, d MMM yyyy')
            .format(DateTime.parse(visit['created_at']).toLocal())
        : 'N/A';

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isFarm
                          ? Colors.green.shade50
                          : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isFarm ? "Farm Visit" : "Store Visit",
                      style: TextStyle(
                        color: isFarm
                            ? Colors.green.shade700
                            : Colors.orange.shade700,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    time,
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Open location in Maps',
                    icon: Icon(
                      Icons.location_on_rounded,
                      color: Colors.green.shade700,
                      size: 26,
                    ),
                    onPressed: () async {
                      final latitude =
                          double.tryParse(visit['latitude']?.toString() ?? '');
                      final longitude =
                          double.tryParse(visit['longitude']?.toString() ?? '');

                      if (latitude != null && longitude != null) {
                        await RoutingService.launchGoogleMapsStop(
                          LatLng(latitude, longitude),
                          name: name,
                        );
                      } else {
                        Get.snackbar(
                          'Location unavailable',
                          'No valid location coordinates found for this visit.',
                        );
                      }
                    },
                  ),
                ],
              ),
              if (phone != 'N/A') ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      "Phone: $phone",
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      icon: const Icon(Icons.phone_rounded,
                          color: Colors.green, size: 20),
                      onPressed: () => launchUrl(Uri.parse('tel:$phone')),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chat_bubble_rounded,
                          color: Colors.blue, size: 20),
                      onPressed: () =>
                          launchUrl(Uri.parse('https://wa.me/$phone')),
                    ),
                  ],
                ),
              ],
              if (isFarm) ...[
                const SizedBox(height: 8),
                Text(
                  "Crop: $crop",
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              const Text(
                "Remarks",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                remarks,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }
}
