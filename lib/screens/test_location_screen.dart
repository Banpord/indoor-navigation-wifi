import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/api_service.dart';

class TestLocationScreen extends StatefulWidget {
  const TestLocationScreen({super.key});

  @override
  State<TestLocationScreen> createState() => _TestLocationScreenState();
}

class _TestLocationScreenState extends State<TestLocationScreen> {
  final ApiService _apiService = ApiService();

  // ตัวแปรเก็บข้อมูล
  List<dynamic> buildings = [];
  List<dynamic> places = [];

  // ตัวแปรที่ถูกเลือก
  int? selectedBuildingId;
  dynamic selectedActualNode;

  bool isLoadingData = true;
  bool isTesting = false;

  // เก็บประวัติการทดสอบ
  List<Map<String, dynamic>> testHistory = [];

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    setState(() => isLoadingData = true);
    try {
      final b = await _apiService.fetchBuildings();
      if (mounted) {
        setState(() {
          buildings = b;
          if (buildings.isNotEmpty) {
            selectedBuildingId = buildings[0]['Building_ID'];
            _fetchPlacesForBuilding(selectedBuildingId!);
          } else {
            isLoadingData = false;
          }
        });
      }
    } catch (e) {
      debugPrint("❌ Init Error: $e");
      if (mounted) setState(() => isLoadingData = false);
    }
  }

  Future<void> _fetchPlacesForBuilding(int buildingId) async {
    setState(() {
      isLoadingData = true;
      selectedActualNode = null;
    });

    try {
      final p = await _apiService.getAllPlaces(buildingId: buildingId);
      final routers = await _apiService.fetchRouters(floorId: null);

      List<dynamic> mergedPlaces =
          routers
              .where(
                (item) =>
                    (item['Building_ID'] ?? item['buildingId']) == buildingId,
              )
              .map((router) {
                var matchingPlace = p.firstWhere(
                  (place) => place['Router_id'] == router['Router_id'],
                  orElse: () => null,
                );
                if (matchingPlace != null) {
                  return {
                    ...router,
                    'Name_Place': matchingPlace['Name_Place'],
                    'Floor_ID': matchingPlace['Floor_ID'] ?? router['Floor_ID'],
                  };
                }
                return router;
              })
              .toList();

      if (mounted) {
        setState(() {
          places = mergedPlaces;
          isLoadingData = false;
        });
      }
    } catch (e) {
      debugPrint("❌ Fetch Error: $e");
      if (mounted) setState(() => isLoadingData = false);
    }
  }

  dynamic _findNearestNode(double userX, double userY, int floorId) {
    dynamic nearest;
    double minDistance = double.infinity;

    for (var place in places) {
      if ((place['Floor_ID'] ?? 0) == floorId) {
        double nodeX = double.tryParse(place['X'].toString()) ?? 0;
        double nodeY = double.tryParse(place['Y'].toString()) ?? 0;
        double distance = math.sqrt(
          math.pow(nodeX - userX, 2) + math.pow(nodeY - userY, 2),
        );

        if (distance < minDistance) {
          minDistance = distance;
          nearest = place;
        }
      }
    }
    return nearest;
  }

  Future<void> _runTest() async {
    if (selectedActualNode == null) {
      _showSnack("กรุณาเลือกตำแหน่งที่คุณยืนอยู่จริงก่อนครับ");
      return;
    }

    setState(() => isTesting = true);

    var status = await Permission.location.request();
    if (!status.isGranted) {
      _showSnack("กรุณาเปิดสิทธิ์ GPS");
      setState(() => isTesting = false);
      return;
    }

    Map<String, List<int>> rssiCollector = {};

    // สแกน 3 รอบ
    for (int i = 0; i < 3; i++) {
      await WiFiScan.instance.startScan();
      // 🔴 เพิ่มการหน่วงเวลา 2 วิ
      await Future.delayed(const Duration(seconds: 2));
      final results = await WiFiScan.instance.getScannedResults();
      for (var ap in results) {
        if (ap.level > -95) {
          if (!rssiCollector.containsKey(ap.bssid)) {
            rssiCollector[ap.bssid] = [];
          }
          rssiCollector[ap.bssid]!.add(ap.level);
        }
      }
    }

    String actualName =
        selectedActualNode['Name_Place'] ??
        selectedActualNode['Router_Name'] ??
        'ไม่ทราบจุด';

    if (rssiCollector.isEmpty) {
      setState(() {
        testHistory.insert(0, {
          'actual': actualName,
          'predicted': 'ไม่พบสัญญาณ Wi-Fi',
          'status': 'not_found',
          'time': DateTime.now(),
          'raw_data': '[]', // 🌟 เพิ่มข้อมูลดิบเก็บไว้ตอน Export
        });
        isTesting = false;
      });
      return;
    }

    List<dynamic> averagedResults = [];

    // 🌟 ฟิลเตอร์กรองคลื่นขยะ (Lock Signal)
    for (var entry in rssiCollector.entries) {
      if (entry.value.length >= 2) {
        double avg = entry.value.reduce((a, b) => a + b) / entry.value.length;
        averagedResults.add({
          'bssid': entry.key,
          'level': avg.round(),
          'rssi': avg.round(),
        });
      }
    }

    // เรียงลำดับจากสัญญาณที่แรงที่สุด
    averagedResults.sort(
      (a, b) => (b['rssi'] as int).compareTo(a['rssi'] as int),
    );

    if (averagedResults.length > 30) {
      averagedResults = averagedResults.sublist(0, 30);
    }

    // 🌟 แปลงข้อมูล Wi-Fi เป็น String เก็บไว้เตรียม Export
    String rawDataString = jsonEncode(averagedResults);

    debugPrint("📡 ส่งคลื่นจำนวน ${averagedResults.length} ตัว ไปให้ API");

    try {
      final userLocation = await _apiService.locateUser(averagedResults);

      if (userLocation != null && userLocation['found'] == true) {
        int fId = userLocation['floor_id'];
        double uX = double.parse(userLocation['x'].toString());
        double uY = double.parse(userLocation['y'].toString());

        dynamic predictedNode = _findNearestNode(uX, uY, fId);

        if (predictedNode != null) {
          bool isMatch =
              predictedNode['Router_id'] == selectedActualNode['Router_id'];
          setState(() {
            testHistory.insert(0, {
              'actual': actualName,
              'predicted':
                  predictedNode['Name_Place'] ?? predictedNode['Router_Name'],
              'status': isMatch ? 'correct' : 'wrong',
              'time': DateTime.now(),
              'raw_data': rawDataString, // 🌟
            });
          });
        } else {
          setState(() {
            testHistory.insert(0, {
              'actual': actualName,
              'predicted': 'ระบุโหนดไม่ได้',
              'status': 'not_found',
              'time': DateTime.now(),
              'raw_data': rawDataString, // 🌟
            });
          });
        }
      } else {
        setState(() {
          testHistory.insert(0, {
            'actual': actualName,
            'predicted': 'ไม่พบข้อมูลในระบบ',
            'status': 'not_found',
            'time': DateTime.now(),
            'raw_data': rawDataString, // 🌟
          });
        });
      }
    } catch (e) {
      setState(() {
        testHistory.insert(0, {
          'actual': actualName,
          'predicted': 'ข้อผิดพลาดระบบ',
          'status': 'not_found',
          'time': DateTime.now(),
          'raw_data': rawDataString, // 🌟
        });
      });
    } finally {
      setState(() => isTesting = false);
    }
  }

  // 📥 ฟังก์ชันส่งออกตารางเป็นไฟล์ CSV
  Future<void> _exportToCSV() async {
    if (testHistory.isEmpty) {
      _showSnack("ยังไม่มีข้อมูลสำหรับส่งออกครับ");
      return;
    }

    try {
      // สร้างเนื้อหาไฟล์ CSV
      List<String> rows = [];

      // หัวตาราง (Header)
      rows.add(
        "Time,Ground Truth (Actual),Predicted (App),Status,Raw Wi-Fi Data",
      );

      for (var log in testHistory) {
        String time =
            "${log['time'].hour}:${log['time'].minute.toString().padLeft(2, '0')}";
        // ใช้ replaceAll(',', ' ') เพื่อป้องกันจุลภาคในชื่อสถานที่ทำไฟล์ CSV พัง
        String actual = log['actual'].toString().replaceAll(',', ' ');
        String predicted = log['predicted'].toString().replaceAll(',', ' ');
        String status = log['status'];
        // เปลี่ยนลูกน้ำใน JSON เป็นเซมิโคลอน เพื่อไม่ให้ตารางพัง
        String rawData = log['raw_data'].toString().replaceAll(',', ';');

        rows.add("$time,$actual,$predicted,$status,$rawData");
      }

      String csvData = rows.join('\n');

      // สร้างไฟล์ชั่วคราวเพื่อรอแชร์
      final directory = await getTemporaryDirectory();
      final path = "${directory.path}/test_results.csv";
      final file = File(path);

      // ใส่ BOM เพื่อให้ Excel เปิดอ่านภาษาไทยได้ไม่เพี้ยน
      await file.writeAsBytes([0xEF, 0xBB, 0xBF, ...utf8.encode(csvData)]);

      // เรียกหน้าต่าง Share ของมือถือ
      await Share.shareXFiles([XFile(path)], text: 'ส่งออกผลทดสอบระบบ Wi-Fi');
    } catch (e) {
      debugPrint("Export Error: $e");
      _showSnack("เกิดข้อผิดพลาดในการสร้างไฟล์ CSV");
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    int totalTests = testHistory.length;
    int correctTests =
        testHistory.where((t) => t['status'] == 'correct').length;
    int wrongTests = testHistory.where((t) => t['status'] == 'wrong').length;
    int notFoundTests =
        testHistory.where((t) => t['status'] == 'not_found').length;

    double accuracy = totalTests == 0 ? 0 : (correctTests / totalTests) * 100;

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("โหมดทดสอบความแม่นยำ"),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          // 📥 เพิ่มปุ่ม Export บน AppBar มุมขวา
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: 'ส่งออกผลการทดสอบ (CSV)',
            onPressed: testHistory.isEmpty ? null : _exportToCSV,
          ),
        ],
      ),
      body:
          isLoadingData
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildStat(
                                  "ทดสอบรวม",
                                  "$totalTests",
                                  Colors.black,
                                ),
                                _buildStat(
                                  "แม่นยำ",
                                  "${accuracy.toStringAsFixed(1)}%",
                                  accuracy > 70 ? Colors.green : Colors.orange,
                                ),
                              ],
                            ),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildSmallStat(
                                  "ตรงเป๊ะ",
                                  "$correctTests",
                                  Colors.green,
                                ),
                                _buildSmallStat(
                                  "คลาดเคลื่อน",
                                  "$wrongTests",
                                  Colors.red,
                                ),
                                _buildSmallStat(
                                  "หาไม่เจอ",
                                  "$notFoundTests",
                                  Colors.grey,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "1. เลือกอาคารที่ต้องการทดสอบ:",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          isExpanded: true,
                          value: selectedBuildingId,
                          hint: const Text("โหลดอาคาร..."),
                          items:
                              buildings.map((b) {
                                return DropdownMenuItem<int>(
                                  value: b['Building_ID'],
                                  child: Text(
                                    b['Building_Name'] ??
                                        'อาคาร ${b['Building_ID']}',
                                  ),
                                );
                              }).toList(),
                          onChanged: (val) {
                            if (val != null && val != selectedBuildingId) {
                              setState(() => selectedBuildingId = val);
                              _fetchPlacesForBuilding(val);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "2. จุดที่คุณยืนอยู่จริง (Ground Truth):",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<dynamic>(
                          isExpanded: true,
                          hint: const Text("เลือกสถานที่..."),
                          value: selectedActualNode,
                          items:
                              places
                                  .where(
                                    (p) =>
                                        p['Name_Place'] != null ||
                                        p['Router_Name'] != null,
                                  )
                                  .map((p) {
                                    String name =
                                        p['Name_Place'] ?? p['Router_Name'];
                                    String floor =
                                        p['Floor_ID'] != null
                                            ? "(ชั้น ${p['Floor_ID']})"
                                            : "";
                                    return DropdownMenuItem(
                                      value: p,
                                      child: Text("$name $floor"),
                                    );
                                  })
                                  .toList(),
                          onChanged:
                              (val) => setState(() => selectedActualNode = val),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: isTesting ? null : _runTest,
                        icon:
                            isTesting
                                ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                                : const Icon(Icons.wifi_tethering),
                        label: Text(
                          isTesting
                              ? "กำลังสแกนและคำนวณ..."
                              : "เริ่มทดสอบตำแหน่ง",
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "ประวัติการทดสอบ (ปัดลงเพื่อดูเพิ่มเติม):",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Expanded(
                      child:
                          testHistory.isEmpty
                              ? const Center(
                                child: Text(
                                  "ยังไม่มีข้อมูลทดสอบ",
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                              : ListView.builder(
                                itemCount: testHistory.length,
                                itemBuilder: (context, index) {
                                  var log = testHistory[index];

                                  IconData statusIcon;
                                  Color statusColor;

                                  if (log['status'] == 'correct') {
                                    statusIcon = Icons.check_circle;
                                    statusColor = Colors.green;
                                  } else if (log['status'] == 'wrong') {
                                    statusIcon = Icons.cancel;
                                    statusColor = Colors.red;
                                  } else {
                                    statusIcon = Icons.help_outline;
                                    statusColor = Colors.grey;
                                  }

                                  return Card(
                                    child: ListTile(
                                      leading: Icon(
                                        statusIcon,
                                        color: statusColor,
                                        size: 40,
                                      ),
                                      title: Text("จริง: ${log['actual']}"),
                                      subtitle: Text(
                                        "แอปประมวลผล: ${log['predicted']}",
                                        style: TextStyle(
                                          color:
                                              log['status'] == 'not_found'
                                                  ? Colors.grey[700]
                                                  : Colors.black87,
                                          fontWeight:
                                              log['status'] == 'not_found'
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                        ),
                                      ),
                                      trailing: Text(
                                        "${log['time'].hour}:${log['time'].minute.toString().padLeft(2, '0')} น.",
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  );
                                },
                              ),
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _buildStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildSmallStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
