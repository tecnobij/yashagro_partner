import 'dart:io';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:partener_app/managers/widgets/employee_status_widgets.dart';
import 'package:partener_app/models/user_model.dart';

class EmployeeReportRow {
  final UserModel user;
  final String roleLabel;
  final String managerName;
  final Map<String, dynamic>? statusData;
  final Map<String, dynamic>? rangeData;

  const EmployeeReportRow({
    required this.user,
    required this.roleLabel,
    required this.managerName,
    this.statusData,
    this.rangeData,
  });

  EmployeeWorkStatusInfo get statusInfo => EmployeeWorkStatusInfo.fromData(
        statusData: statusData,
        rangeData: rangeData,
      );

  List<Map<String, dynamic>> get visits {
    final raw = rangeData?['visits'] ?? rangeData?['emp_visits'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  int get farmVisitCount =>
      visits.where((v) => v['type'] == 'FARM_VISIT').length;

  int get storeVisitCount =>
      visits.where((v) => v['type'] == 'CUSTOMER_VISIT').length;

  double get travelMeter {
    final raw = rangeData?['travel_meter'];
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }

  String get startMeter {
    final ws = rangeData?['work_session'];
    if (ws is Map && ws['start_work_meter'] != null) {
      return ws['start_work_meter'].toString();
    }
    return 'N/A';
  }

  String get endMeter {
    final ws = rangeData?['work_session'];
    if (ws is Map && ws['end_work_meter'] != null) {
      return ws['end_work_meter'].toString();
    }
    return 'N/A';
  }

  int get locationPointCount {
    final locs = rangeData?['locations'];
    return locs is List ? locs.length : 0;
  }
}

class SuperManagerPdfReportService {
  static final DateFormat _displayDate = DateFormat('dd MMM yyyy');
  static final DateFormat _fileDate = DateFormat('yyyy-MM-dd');
  static final DateFormat _generatedFmt = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _visitTimeFmt = DateFormat('dd MMM, hh:mm a');

  static String _formatDistance(double km) {
    if (km == km.roundToDouble()) return '${km.toInt()} km';
    return '${km.toStringAsFixed(1)} km';
  }

  static String _formatVisitTime(dynamic raw) {
    if (raw == null) return 'N/A';
    try {
      return _visitTimeFmt.format(DateTime.parse(raw.toString()).toLocal());
    } catch (_) {
      return 'N/A';
    }
  }

  static String _sanitizeFilePart(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  static Future<File> generateReportPdf({
    required List<EmployeeReportRow> rows,
    required DateTime fromDate,
    required DateTime toDate,
    required bool isAllEmployees,
    required String scopeTitle,
  }) async {
    final pdf = pw.Document();

    final fromStr = _displayDate.format(fromDate);
    final toStr = _displayDate.format(toDate);
    final dateRangeText =
        fromStr == toStr ? fromStr : '$fromStr  to  $toStr';

    final double totalDistance =
        rows.fold(0.0, (sum, r) => sum + r.travelMeter);
    final int totalFarmVisits =
        rows.fold(0, (sum, r) => sum + r.farmVisitCount);
    final int totalStoreVisits =
        rows.fold(0, (sum, r) => sum + r.storeVisitCount);
    final int onlineCount = rows
        .where((r) => r.statusInfo.state == EmployeeWorkState.online)
        .length;
    final int logoutCount = rows
        .where((r) => r.statusInfo.state == EmployeeWorkState.logout)
        .length;

    final primaryPurple = PdfColor.fromHex('#6A1B9A');
    final lightPurple = PdfColor.fromHex('#F3E5F5');
    final borderGrey = PdfColor.fromHex('#E0E0E0');
    final darkText = PdfColor.fromHex('#212121');
    final mutedText = PdfColor.fromHex('#616161');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 12),
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: primaryPurple,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Yash Team - Employee Work Report',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Scope: $scopeTitle   |   Period: $dateRangeText',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Super Manager Export',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Generated: ${_generatedFmt.format(DateTime.now())}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 8.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8.5, color: mutedText),
          ),
        ),
        build: (context) {
          final widgets = <pw.Widget>[
            // KPI Summary Cards
            pw.Row(
              children: [
                _buildKpiBox(
                  'Employees',
                  '${rows.length}',
                  lightPurple,
                  primaryPurple,
                ),
                pw.SizedBox(width: 8),
                _buildKpiBox(
                  'Total Distance',
                  _formatDistance(totalDistance),
                  PdfColor.fromHex('#E3F2FD'),
                  PdfColor.fromHex('#1565C0'),
                ),
                pw.SizedBox(width: 8),
                _buildKpiBox(
                  'Farm Visits',
                  '$totalFarmVisits',
                  PdfColor.fromHex('#E8F5E9'),
                  PdfColor.fromHex('#2E7D32'),
                ),
                pw.SizedBox(width: 8),
                _buildKpiBox(
                  'Store Visits',
                  '$totalStoreVisits',
                  PdfColor.fromHex('#FFF3E0'),
                  PdfColor.fromHex('#E65100'),
                ),
                pw.SizedBox(width: 8),
                _buildKpiBox(
                  'Online / Logout',
                  '$onlineCount / $logoutCount',
                  PdfColor.fromHex('#F5F5F5'),
                  darkText,
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Overview Table
            pw.Text(
              isAllEmployees
                  ? 'All Employees Summary'
                  : 'Employee Work Summary',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkText,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderGrey, width: 0.6),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
              ),
              headerDecoration: pw.BoxDecoration(color: primaryPurple),
              cellStyle: pw.TextStyle(fontSize: 8.2, color: darkText),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              oddRowDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#FAFAFA'),
              ),
              headers: [
                'ID',
                'Name',
                'Mobile',
                'Manager',
                'Status',
                'In Time',
                'Out Time',
                'Distance',
                'Farm Visits',
                'Store Visits',
              ],
              columnWidths: {
                0: const pw.FixedColumnWidth(40),
                1: const pw.FlexColumnWidth(2.1),
                2: const pw.FlexColumnWidth(1.4),
                3: const pw.FlexColumnWidth(1.7),
                4: const pw.FlexColumnWidth(1.0),
                5: const pw.FlexColumnWidth(1.1),
                6: const pw.FlexColumnWidth(1.1),
                7: const pw.FlexColumnWidth(1.0),
                8: const pw.FlexColumnWidth(0.95),
                9: const pw.FlexColumnWidth(0.95),
              },
              data: rows.map((r) {
                final info = r.statusInfo;
                return [
                  '${r.user.id ?? '-'}',
                  (r.user.name ?? 'Unknown').trim(),
                  r.user.mobileNo ?? 'N/A',
                  r.managerName,
                  info.label,
                  info.loginTime,
                  info.logoutTime,
                  _formatDistance(r.travelMeter),
                  '${r.farmVisitCount}',
                  '${r.storeVisitCount}',
                ];
              }).toList(),
            ),
          ];

          // Detailed Visit Logs for employees who have visits (or single employee)
          final detailRows = isAllEmployees
              ? rows.where((r) => r.visits.isNotEmpty).toList()
              : rows;

          for (final r in detailRows) {
            widgets.add(pw.SizedBox(height: 16));
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: pw.BoxDecoration(
                  color: lightPurple,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '${(r.user.name ?? 'Unknown').trim()} (ID: ${r.user.id ?? '-'})  •  ${r.roleLabel}',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: primaryPurple,
                      ),
                    ),
                    pw.Text(
                      'Start Meter: ${r.startMeter}  |  End Meter: ${r.endMeter}  |  GPS Points: ${r.locationPointCount}',
                      style: pw.TextStyle(fontSize: 8.5, color: mutedText),
                    ),
                  ],
                ),
              ),
            );
            widgets.add(pw.SizedBox(height: 6));

            if (r.visits.isEmpty) {
              widgets.add(
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: pw.Text(
                    'No farm or store visits recorded in this date range.',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      color: mutedText,
                      fontStyle: pw.FontStyle.italic,
                    ),
                  ),
                ),
              );
            } else {
              widgets.add(
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder.all(color: borderGrey, width: 0.5),
                  headerStyle: pw.TextStyle(
                    color: darkText,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 8.2,
                  ),
                  headerDecoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#EEEEEE'),
                  ),
                  cellStyle: pw.TextStyle(fontSize: 8.0, color: darkText),
                  cellPadding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  headers: [
                    'Date & Time',
                    'Type',
                    'Customer / Farm',
                    'Mobile',
                    'Crop',
                    'Remarks',
                  ],
                  columnWidths: {
                    0: const pw.FlexColumnWidth(1.4),
                    1: const pw.FlexColumnWidth(1.1),
                    2: const pw.FlexColumnWidth(1.8),
                    3: const pw.FlexColumnWidth(1.3),
                    4: const pw.FlexColumnWidth(1.1),
                    5: const pw.FlexColumnWidth(2.4),
                  },
                  data: r.visits.map((v) {
                    final payload = v['payload'] is Map
                        ? Map<String, dynamic>.from(v['payload'] as Map)
                        : <String, dynamic>{};
                    final typeStr = v['type'] == 'FARM_VISIT'
                        ? 'Farm Visit'
                        : v['type'] == 'CUSTOMER_VISIT'
                            ? 'Store Visit'
                            : (v['type']?.toString() ?? 'Visit');
                    return [
                      _formatVisitTime(v['created_at']),
                      typeStr,
                      payload['customer_name']?.toString() ?? 'N/A',
                      payload['mobile_no']?.toString() ?? 'N/A',
                      payload['crop_name']?.toString() ?? '-',
                      v['remarks']?.toString() ?? '-',
                    ];
                  }).toList(),
                ),
              );
            }
          }

          return widgets;
        },
      ),
    );

    final dir = await getTemporaryDirectory();
    final safeScope = _sanitizeFilePart(scopeTitle);
    final fileName =
        'yash_team_report_${safeScope.isEmpty ? 'all' : safeScope}_${_fileDate.format(fromDate)}_to_${_fileDate.format(toDate)}.pdf';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  static Future<OpenResult> openPdf(File file) {
    return OpenFile.open(file.path);
  }

  static pw.Widget _buildKpiBox(
    String label,
    String value,
    PdfColor bg,
    PdfColor accent,
  ) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: pw.BoxDecoration(
          color: bg,
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                color: accent,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              label,
              style: pw.TextStyle(
                color: PdfColor.fromHex('#424242'),
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
