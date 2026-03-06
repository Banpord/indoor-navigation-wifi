import 'dart:async';
import 'dart:math' as math; // ✅ เพิ่ม import math เพื่อใช้คำนวณซูม
import 'package:flutter/material.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/api_service.dart';

class WifiScannerScreen extends StatefulWidget {
  const WifiScannerScreen({super.key});

  @override
  State<WifiScannerScreen> createState() => _WifiScannerScreenState();
}

class _WifiScannerScreenState extends State<WifiScannerScreen> {
  final ApiService _apiService = ApiService();
  final TransformationController _transformationController =
      TransformationController();

  List<dynamic> buildings = [];
  List<dynamic> floors = [];
  int? selectedBuildingId;
  int? selectedFloorId;

  String? mapImageUrl;
  double mapWidth = 1000;
  double mapHeight = 1000;

  List<dynamic> floorNodes = [];
  dynamic selectedNode;

  bool isScanning = false;
  int scanCount = 0;
  int totalScans = 5;
  String statusMessage = "กรุณาเลือกตึกและชั้น";

  final List<Map<String, dynamic>> _collectedFingerprints = [];

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _loadBuildings();
  }

  @override
  void dispose() {
    _transformationController.dispose(); // ✅ เพิ่ม dispose
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    await Permission.location.request();
  }

  // ✅ Helper ดึงค่าพิกัดให้ชัวร์
  double _getCoord(dynamic node, String axis) {
    if (node == null) return 0.0;
    String k = axis.toLowerCase();
    var val =
        node[axis.toUpperCase()] ??
        node[axis.toLowerCase()] ??
        node['map_$k'] ??
        node['Map_$k'];
    return double.tryParse(val.toString()) ?? 0.0;
  }

  Future<void> _loadBuildings() async {
    try {
      final list = await _apiService.fetchBuildings();
      if (mounted) {
        setState(() {
          buildings = list;
          if (buildings.isNotEmpty) {
            selectedBuildingId = buildings[0]['Building_ID'];
            _loadFloors(selectedBuildingId!);
          }
        });
      }
    } catch (e) {
      print("Error: $e");
    }
  }

  Future<void> _loadFloors(int buildingId) async {
    try {
      final list = await _apiService.fetchFloors(buildingId);
      if (mounted) {
        setState(() {
          floors = list;
          if (floors.isNotEmpty) {
            _selectFloor(floors[0]);
          } else {
            selectedFloorId = null;
            mapImageUrl = null;
          }
        });
      }
    } catch (e) {
      print("Error: $e");
    }
  }

  void _selectFloor(dynamic floor) {
    setState(() {
      selectedFloorId = floor['Floor_ID'];
      mapWidth = double.tryParse(floor['Map_Width'].toString()) ?? 1000;
      mapHeight = double.tryParse(floor['Map_Height'].toString()) ?? 1000;

      String rawPath = floor['Map_Image'] ?? '';
      if (rawPath.isNotEmpty) {
        if (!rawPath.startsWith('http')) {
          rawPath = rawPath.replaceAll('public/', '').replaceAll('\\', '/');
          mapImageUrl = '${_apiService.baseUrl}/$rawPath';
        } else {
          mapImageUrl = rawPath;
        }
      } else {
        mapImageUrl = null;
      }

      selectedNode = null;
      floorNodes = [];
      _collectedFingerprints.clear();
      statusMessage = "กำลังโหลดจุด Node...";
    });

    _fetchNodesForFloor(selectedFloorId!);

    // 🔥 สั่งให้จัดแผนที่ไปตรงกลาง (รอให้ UI สร้างเสร็จแป๊บนึงค่อยทำ)
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerMap());
  }

  // 🔥 ฟังก์ชันจัดแผนที่ให้อยู่กึ่งกลางหน้าจอ (แก้ปัญหา 0,0)
  void _centerMap() {
    if (mapWidth == 0 || mapHeight == 0) return;

    final Size screenSize = MediaQuery.of(context).size;
    final double screenWidth = screenSize.width;
    final double screenHeight = screenSize.height - 200; // หักลบพื้นที่ Header

    // คำนวณ Scale ให้ภาพพอดีจอ (ไม่ล้น)
    double scaleX = screenWidth / mapWidth;
    double scaleY = screenHeight / mapHeight;
    double targetScale = math.min(scaleX, scaleY) * 0.9;

    targetScale = targetScale.clamp(0.1, 1.0);

    // คำนวณตำแหน่งกลาง
    double transX = (screenWidth - (mapWidth * targetScale)) / 2;
    double transY = (screenHeight - (mapHeight * targetScale)) / 2;

    final Matrix4 matrix =
        Matrix4.identity()
          ..translate(transX, transY)
          ..scale(targetScale);

    _transformationController.value = matrix;
  }

  Future<void> _fetchNodesForFloor(int floorId) async {
    try {
      final allNodes = await _apiService.fetchRouters(
        floorId: floorId,
      ); // ใช้แบบระบุ FloorId เลยจะดีกว่า
      if (mounted) {
        setState(() {
          floorNodes = allNodes;
          statusMessage = "แตะที่จุดสีฟ้า (Node) เพื่อเริ่มสแกน";
        });
      }
    } catch (e) {
      if (mounted) setState(() => statusMessage = "โหลด Node ไม่สำเร็จ: $e");
    }
  }

  void _handleMapTap(TapUpDetails details) {
    if (isScanning || floorNodes.isEmpty) return;

    // ต้องแปลงพิกัด Tap กลับไปเป็นพิกัดจริงบนรูปภาพ (Inverse Matrix)
    final Matrix4 matrix = _transformationController.value;
    final double scale = matrix.getMaxScaleOnAxis();
    final double transX = matrix.getTranslation().x;
    final double transY = matrix.getTranslation().y;

    // คำนวณพิกัดจริงบนรูป
    double realX = (details.localPosition.dx - transX) / scale;
    double realY = (details.localPosition.dy - transY) / scale;

    dynamic closestNode;
    double minDistance = double.infinity;

    for (var node in floorNodes) {
      double nx = _getCoord(node, 'x'); // ใช้ Helper
      double ny = _getCoord(node, 'y');

      double distance = math.sqrt(
        math.pow(nx - realX, 2) + math.pow(ny - realY, 2),
      );

      if (distance < 50 && distance < minDistance) {
        // ระยะกด 50px
        minDistance = distance;
        closestNode = node;
      }
    }

    if (closestNode != null) {
      setState(() {
        selectedNode = closestNode;
        statusMessage =
            "เลือก: ${closestNode['Router_Name'] ?? 'No Name'}\nกดปุ่มเริ่มสแกน";
        _collectedFingerprints.clear();
        scanCount = 0;
      });
    } else {
      setState(() {
        selectedNode = null;
        statusMessage = "กรุณาจิ้มให้โดนจุดสีฟ้า";
      });
    }
  }

  Future<void> _startStaticScan() async {
    if (selectedNode == null) return;

    setState(() {
      isScanning = true;
      scanCount = 0;
      _collectedFingerprints.clear();
      statusMessage = "กำลังสแกน... กรุณาหมุนตัวช้าๆ";
    });

    for (int i = 1; i <= totalScans; i++) {
      if (!mounted) break;
      bool success = await _performSingleScan();
      if (success) {
        if (mounted) setState(() => scanCount = i);
      }
      await Future.delayed(const Duration(milliseconds: 1500));
    }

    _finishScan();
  }

  Future<bool> _performSingleScan() async {
    final canScan = await WiFiScan.instance.canStartScan(askPermissions: false);
    if (canScan != CanStartScan.yes) return false;

    await WiFiScan.instance.startScan();
    await Future.delayed(const Duration(seconds: 1));
    final results = await WiFiScan.instance.getScannedResults();

    if (results.isNotEmpty) {
      final cleanList =
          results
              .where((ap) => ap.level > -85)
              .map((ap) => {'mac': ap.bssid, 'rssi': ap.level})
              .toList();

      if (cleanList.isNotEmpty) {
        _collectedFingerprints.add({
          'map_x': selectedNode['X'],
          'map_y': selectedNode['Y'],
          'node_id': selectedNode['Router_id'],
          'fingerprints': cleanList,
        });
        return true;
      }
    }
    return false;
  }

  Future<void> _finishScan() async {
    setState(() {
      isScanning = false;
      statusMessage = "กำลังบันทึกข้อมูล...";
    });

    if (_collectedFingerprints.isNotEmpty) {
      try {
        // <--- เริ่ม try ตรงนี้
        bool success = await _apiService.saveSurveyPath(
          selectedFloorId!,
          _collectedFingerprints,
        );

        if (!mounted) return;

        if (success) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('✅ บันทึกสำเร็จ!')));
          setState(() {
            selectedNode = null;
            _collectedFingerprints.clear();
            scanCount = 0;
            statusMessage = "เลือกจุดต่อไปได้เลย";
          });
        } else {
          setState(() => statusMessage = "❌ บันทึกไม่สำเร็จ");
        }
      } catch (e) {
        // <--- ต้องมี } ปิด try ก่อน catch
        print("Save Error: $e");
        if (mounted) {
          setState(() => statusMessage = "❌ Error: $e");
        }
      }
    } else {
      setState(() => statusMessage = "❌ ไม่พบสัญญาณ WiFi");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Admin: เลือก Node เก็บค่า"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // ส่วนเลือกตึก/ชั้น
          Container(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    decoration: const InputDecoration(
                      labelText: "ตึก",
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 10),
                    ),
                    value: selectedBuildingId,
                    isExpanded: true,
                    items:
                        buildings
                            .map<DropdownMenuItem<int>>(
                              (b) => DropdownMenuItem(
                                value: b['Building_ID'],
                                child: Text(
                                  b['Building_Name'],
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => selectedBuildingId = val);
                        _loadFloors(val);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    decoration: const InputDecoration(
                      labelText: "ชั้น",
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 10),
                    ),
                    value: selectedFloorId,
                    isExpanded: true,
                    items:
                        floors
                            .map<DropdownMenuItem<int>>(
                              (f) => DropdownMenuItem(
                                value: f['Floor_ID'],
                                child: Text(
                                  f['Floor_Name'],
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                    onChanged: (val) {
                      if (val != null)
                        _selectFloor(
                          floors.firstWhere((f) => f['Floor_ID'] == val),
                        );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Status Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            color: isScanning ? Colors.orange.shade100 : Colors.blue.shade50,
            child: Text(
              statusMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isScanning ? Colors.deepOrange : Colors.blue.shade900,
              ),
            ),
          ),

          // Map Area
          Expanded(
            child:
                mapImageUrl == null
                    ? const Center(child: Text("เลือกชั้นเพื่อโหลดแผนที่"))
                    : GestureDetector(
                      onTapUp:
                          _handleMapTap, // ✅ ใช้ onTapUp ของ GestureDetector โดยตรง (แก้ Logic คำนวณพิกัดกด)
                      child: InteractiveViewer(
                        transformationController: _transformationController,
                        minScale: 0.1,
                        maxScale: 5.0,
                        boundaryMargin: const EdgeInsets.all(200),
                        constrained: false,
                        child: SizedBox(
                          width: mapWidth,
                          height: mapHeight,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: Image.network(
                                  mapImageUrl!,
                                  fit: BoxFit.fill,
                                  errorBuilder:
                                      (c, e, s) =>
                                          const Icon(Icons.broken_image),
                                ),
                              ),
                              CustomPaint(
                                size: Size(mapWidth, mapHeight),
                                painter: NodesPainter(
                                  nodes: floorNodes,
                                  selectedNode: selectedNode,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
          ),

          // Button
          if (mapImageUrl != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 5,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed:
                      (selectedNode == null || isScanning)
                          ? null
                          : _startStaticScan,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                  icon:
                      isScanning
                          ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                          : const Icon(Icons.wifi_find, color: Colors.white),
                  label: Text(
                    isScanning
                        ? "กำลังสแกน ($scanCount/$totalScans)"
                        : "เริ่มสแกนที่จุดนี้",
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// --- Painter ---
class NodesPainter extends CustomPainter {
  final List<dynamic> nodes;
  final dynamic selectedNode;
  NodesPainter({required this.nodes, this.selectedNode});

  double _getCoord(dynamic node, String axis) {
    if (node == null) return 0.0;
    String k = axis.toLowerCase();
    var val =
        node[axis.toUpperCase()] ??
        node[axis.toLowerCase()] ??
        node['map_$k'] ??
        node['Map_$k'];
    return double.tryParse(val.toString()) ?? 0.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paintNormal =
        Paint()
          ..color = Colors.blue.withOpacity(0.6)
          ..style = PaintingStyle.fill;
    final paintSelected =
        Paint()
          ..color = Colors.red
          ..style = PaintingStyle.fill;
    final paintBorder =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;

    for (var node in nodes) {
      double x = _getCoord(node, 'x');
      double y = _getCoord(node, 'y');

      if (x == 0 && y == 0) continue;

      bool isSelected =
          (selectedNode != null &&
              node['Router_id'] == selectedNode['Router_id']);

      canvas.drawCircle(
        Offset(x, y),
        isSelected ? 12 : 8,
        isSelected ? paintSelected : paintNormal,
      );
      canvas.drawCircle(Offset(x, y), isSelected ? 12 : 8, paintBorder);
    }
  }

  @override
  bool shouldRepaint(covariant NodesPainter oldDelegate) => true;
}
