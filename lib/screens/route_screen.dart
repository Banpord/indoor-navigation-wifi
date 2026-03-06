import 'dart:async';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:easy_localization/easy_localization.dart';
import '../helpers/navigation_helper.dart';
import '../services/api_service.dart';

class RouteScreen extends StatefulWidget {
  final List<dynamic> pathNodes;
  final int buildingId;
  final int? destinationFloorId;
  final bool isEmergency;

  const RouteScreen({
    super.key,
    required this.pathNodes,
    this.buildingId = 1,
    this.destinationFloorId,
    this.isEmergency = false,
  });

  @override
  State<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends State<RouteScreen>
    with TickerProviderStateMixin {
  final ApiService _apiService = ApiService();

  // Map Config
  final double _minScale = 0.5;
  final double _maxScale = 4.0;
  final double pixelsPerMeter = 20.0;

  // Controllers
  final TransformationController _mapController = TransformationController();
  double _currentScale = 1.0;
  late AnimationController _pulseController;

  // Data
  List<List<dynamic>> routeSegments = [];
  Map<int, String> floorImages = {};
  Map<int, Size> floorSizes = {};
  Map<int, String> floorNames = {};
  List<int> sortedFloorIds = [];

  // Places Data
  List<dynamic> _allPlaces = [];
  List<dynamic> _currentFloorPlaces = [];
  dynamic _destinationPlace;

  // UI State
  bool isLoadingMaps = true;
  int currentSegmentIndex = 0;
  bool isNavigating = false;
  bool isGoingUp = true;

  Timer? _scanTimer;
  Map<String, dynamic>? userLocation;
  double? _lastUserX;
  double? _lastUserY;

  List<RouteInstruction> instructionList = [];

  // ==========================================
  // 🧭 ส่วนตั้งค่าเข็มทิศ (Google Maps Style)
  // ==========================================

  // TODO: 1. นำค่าเซ็นเซอร์เข็มทิศในแอปของคุณมาอัปเดตใส่ตัวแปรนี้ (หน่วยเป็นเรเดียน)
  // ถ้าเซ็นเซอร์คุณเป็นองศา (0-360) ให้แปลงเป็นเรเดียนโดย: (degree * math.pi) / 180
  double _userCompassHeading = 0.0;

  // TODO: 2. นำค่าชดเชยองศาของแผนที่มาใส่ที่นี่
  // (เพราะแผนที่แต่ละชั้น ทิศเหนือในรูปอาจจะไม่ตรงกับทิศเหนือจริง)
  // เช่น ถ้าทิศเหนือในรูปชี้ไปทางขวา ต้องชดเชยประมาณ 90 องศา (math.pi / 2)
  double _mapRotationOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _mapController.addListener(() {
      setState(() {
        _currentScale = _mapController.value.getMaxScaleOnAxis();
      });
    });

    _fetchFloorInfo();

    Future.delayed(Duration.zero, () {
      _fetchAllPlaces();
    });
  }

  @override
  void dispose() {
    _stopNavigation();
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  String _getValidImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    return '${_apiService.baseUrl}/$cleanPath';
  }

  Future<void> _fetchAllPlaces() async {
    try {
      final places = await _apiService.getAllPlaces(
        buildingId: widget.buildingId,
        lang: context.locale.languageCode,
      );

      if (mounted) {
        setState(() {
          _allPlaces = places;
          _findDestinationPlace();
          _updateCurrentFloorPlaces();
        });
      }
    } catch (e) {
      print('❌ Error loading places: $e');
    }
  }

  void _findDestinationPlace() {
    if (widget.pathNodes.isEmpty || _allPlaces.isEmpty) return;

    var lastNode = widget.pathNodes.last;
    double endX = double.tryParse(lastNode['X'].toString()) ?? 0;
    double endY = double.tryParse(lastNode['Y'].toString()) ?? 0;
    int endFloor = _getFloorId(lastNode);

    try {
      var placesOnFloor =
          _allPlaces.where((p) {
            int pf = int.tryParse(p['Floor_ID'].toString()) ?? -1;
            return pf == endFloor;
          }).toList();

      if (placesOnFloor.isEmpty) return;

      dynamic closestPlace;
      double minDistance = 80.0;

      for (var p in placesOnFloor) {
        double px = double.tryParse(p['Logo_X'].toString()) ?? -999;
        double py = double.tryParse(p['Logo_Y'].toString()) ?? -999;

        double dist = math.sqrt(
          math.pow(px - endX, 2) + math.pow(py - endY, 2),
        );

        if (dist < minDistance) {
          minDistance = dist;
          closestPlace = p;
        }
      }

      if (closestPlace != null) {
        setState(() {
          _destinationPlace = closestPlace;
        });
      }
    } catch (e) {
      print("⚠️ Error finding destination: $e");
    }
  }

  void _updateCurrentFloorPlaces() {
    if (routeSegments.isEmpty) return;
    int currentFloorId = _getFloorId(routeSegments[currentSegmentIndex][0]);

    setState(() {
      _currentFloorPlaces =
          _allPlaces.where((p) {
            var rawX = p['Logo_X'] ?? p['logo_x'] ?? p['x'];
            var rawY = p['Logo_Y'] ?? p['logo_y'] ?? p['y'];
            var rawFloorId = p['Floor_ID'] ?? p['floor_id'] ?? p['floorId'];

            final x = double.tryParse(rawX.toString()) ?? 0;
            final y = double.tryParse(rawY.toString()) ?? 0;
            final fid = rawFloorId?.toString();

            bool match = x > 0 && y > 0 && fid == currentFloorId.toString();

            if (_destinationPlace != null &&
                p['Place_ID'] == _destinationPlace['Place_ID']) {
              return false;
            }

            return match;
          }).toList();
    });
  }

  void _processRoute() {
    if (widget.pathNodes.isEmpty) return;
    instructionList = NavigationHelper.generateInstructions(
      widget.pathNodes,
      pixelsPerMeter,
      floorNames,
    );
    List<dynamic> currentSegment = [widget.pathNodes[0]];
    for (int i = 1; i < widget.pathNodes.length; i++) {
      var prev = widget.pathNodes[i - 1];
      var curr = widget.pathNodes[i];
      int f1 = _getFloorId(prev);
      int f2 = _getFloorId(curr);
      if (f1 == f2) {
        currentSegment.add(curr);
      } else {
        routeSegments.add(List.from(currentSegment));
        currentSegment = [curr];
      }
    }
    if (currentSegment.isNotEmpty) routeSegments.add(currentSegment);

    if (_allPlaces.isNotEmpty) {
      _findDestinationPlace();
      _updateCurrentFloorPlaces();
    }
  }

  int _getFloorId(dynamic node) => node['Floor_ID'] ?? node['floorId'] ?? 1;

  Future<void> _fetchFloorInfo() async {
    try {
      final data = await _apiService.fetchFloors(widget.buildingId);
      if (mounted) {
        setState(() {
          Set<int> fIds = {};
          for (var floor in data) {
            int id = floor['Floor_ID'];
            fIds.add(id);
            double w = double.tryParse(floor['Map_Width'].toString()) ?? 1000;
            double h = double.tryParse(floor['Map_Height'].toString()) ?? 1000;
            floorSizes[id] = Size(w, h);
            floorNames[id] = floor['Floor_Name'] ?? "ชั้น $id";
            String rawPath = floor['Map_Image'] ?? '';
            if (rawPath.isNotEmpty) {
              if (!rawPath.startsWith('http')) {
                rawPath = rawPath
                    .replaceAll('public/', '')
                    .replaceAll('\\', '/');
                floorImages[id] = '${_apiService.baseUrl}/$rawPath';
              } else {
                floorImages[id] = rawPath;
              }
            }
          }
          sortedFloorIds = fIds.toList()..sort();
          isLoadingMaps = false;
          _processRoute();
        });
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _zoomToStartPoint(),
        );
      }
    } catch (e) {
      print('Error: $e');
      setState(() => isLoadingMaps = false);
    }
  }

  void _toggleNavigation() {
    if (isNavigating) {
      _stopNavigation();
    } else {
      _startNavigation();
    }
  }

  void _startNavigation() async {
    setState(() => isNavigating = true);
    final canScan = await WiFiScan.instance.canStartScan(askPermissions: true);
    if (canScan != CanStartScan.yes) {
      setState(() => isNavigating = false);
      return;
    }

    // ✅ แก้ความหน่วง: ลดเวลารอบการแสกนจาก 2 วิ เป็น 1.5 วิ
    _scanTimer = Timer.periodic(const Duration(milliseconds: 1500), (
      timer,
    ) async {
      await _performScanAndLocate();
    });
  }

  void _stopNavigation() {
    _scanTimer?.cancel();
    setState(() {
      isNavigating = false;
      userLocation = null;
      _lastUserX = null;
      _lastUserY = null;
    });
  }

  Future<void> _performScanAndLocate() async {
    await WiFiScan.instance.startScan();
    // ✅ แก้ความหน่วง: ลดระยะเวลาการรอแสกนจาก 1000ms เป็น 500ms
    await Future.delayed(const Duration(milliseconds: 500));
    final results = await WiFiScan.instance.getScannedResults();
    if (results.isNotEmpty) {
      final locationData = await _apiService.locateUser(results);
      if (locationData != null && locationData['found'] == true && mounted) {
        double targetX = double.parse(locationData['x'].toString());
        double targetY = double.parse(locationData['y'].toString());

        if (_lastUserX == null) {
          _lastUserX = targetX;
          _lastUserY = targetY;
        } else {
          // ✅ แก้ความหน่วง: ปรับ Smoothing ให้วิ่งตามจริงเร็วขึ้น (จาก 0.3 เป็น 0.8)
          // แปลว่าจุดจะขยับเข้าหาตำแหน่งใหม่ 80% ของระยะทางทันทีที่สแกนเจอ
          _lastUserX = _lastUserX! + (targetX - _lastUserX!) * 0.8;
          _lastUserY = _lastUserY! + (targetY - _lastUserY!) * 0.8;
        }

        setState(() {
          userLocation = {
            'x': _lastUserX,
            'y': _lastUserY,
            'floor_id': locationData['floor_id'],
          };
          int userFloor = locationData['floor_id'];
          int showingFloor = _getFloorId(routeSegments[currentSegmentIndex][0]);
          if (userFloor != showingFloor) {
            _changeFloorByTargetId(userFloor);
          }
        });
      }
    }
  }

  void _changeFloorByTargetId(int targetFloorId) {
    int newIndex = routeSegments.indexWhere(
      (seg) => _getFloorId(seg[0]) == targetFloorId,
    );
    int currentFloor = _getFloorId(routeSegments[currentSegmentIndex][0]);

    setState(() {
      isGoingUp = targetFloorId > currentFloor;
      if (newIndex != -1) {
        currentSegmentIndex = newIndex;
        _updateCurrentFloorPlaces();
      }
    });
  }

  void _goUpFloor() {
    int currentFloor = _getFloorId(routeSegments[currentSegmentIndex][0]);
    int currentIndexInSorted = sortedFloorIds.indexOf(currentFloor);
    if (currentIndexInSorted < sortedFloorIds.length - 1) {
      int nextFloor = sortedFloorIds[currentIndexInSorted + 1];
      _changeFloorByTargetId(nextFloor);
    }
  }

  void _goDownFloor() {
    int currentFloor = _getFloorId(routeSegments[currentSegmentIndex][0]);
    int currentIndexInSorted = sortedFloorIds.indexOf(currentFloor);
    if (currentIndexInSorted > 0) {
      int prevFloor = sortedFloorIds[currentIndexInSorted - 1];
      _changeFloorByTargetId(prevFloor);
    }
  }

  String _extractFloorNumber(String floorName) {
    final RegExp regex = RegExp(r'\d+');
    final Match? match = regex.firstMatch(floorName);
    return match != null ? match.group(0)! : floorName;
  }

  void _setZoom(double zoom) {
    final newScale = zoom.clamp(_minScale, _maxScale);
    final Size screenSize = MediaQuery.of(context).size;
    final double centerX = screenSize.width / 2;
    final double centerY = screenSize.height / 2;
    final Matrix4 currentMatrix = _mapController.value;
    final double currentScale = currentMatrix.getMaxScaleOnAxis();

    final double sceneCenterX =
        (centerX - currentMatrix.getTranslation().x) / currentScale;
    final double sceneCenterY =
        (centerY - currentMatrix.getTranslation().y) / currentScale;

    final double newTransX = centerX - (sceneCenterX * newScale);
    final double newTransY = centerY - (sceneCenterY * newScale);

    final Matrix4 newMatrix =
        Matrix4.identity()
          ..translate(newTransX, newTransY)
          ..scale(newScale);

    _mapController.value = newMatrix;
  }

  void _zoomToStartPoint() {
    if (routeSegments.isEmpty) return;
    List<dynamic> currentPath = routeSegments[currentSegmentIndex];
    if (currentPath.isEmpty) return;

    var startNode = currentPath.first;
    double targetX = double.parse(startNode['X'].toString());
    double targetY = double.parse(startNode['Y'].toString());

    final Size screenSize = MediaQuery.of(context).size;
    double targetScale = 1.5;

    final Matrix4 matrix =
        Matrix4.identity()
          ..translate(screenSize.width / 2, screenSize.height / 2)
          ..scale(targetScale)
          ..translate(-targetX, -targetY);

    _mapController.value = matrix;
  }

  // --- UI Components ---

  Widget _buildShopMarker(dynamic place) {
    const markerSize = 45.0;
    var rawX = place['Logo_X'] ?? place['logo_x'] ?? place['x'];
    var rawY = place['Logo_Y'] ?? place['logo_y'] ?? place['y'];
    final logoX = double.tryParse(rawX.toString()) ?? 0;
    final logoY = double.tryParse(rawY.toString()) ?? 0;

    if (logoX == 0 || logoY == 0) return const SizedBox.shrink();

    return Positioned(
      left: logoX - (markerSize / 2),
      top: logoY - (markerSize / 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: markerSize,
            height: markerSize,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                _getValidImageUrl(place['Logo']),
                fit: BoxFit.cover,
                errorBuilder:
                    (c, e, s) =>
                        const Icon(Icons.store, color: Colors.grey, size: 24),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 4),
              ],
            ),
            child: Text(
              place['Name_Place'] ?? '',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDestinationMarker(dynamic place) {
    const markerSize = 70.0;
    var rawX = place['Logo_X'] ?? place['logo_x'] ?? place['x'];
    var rawY = place['Logo_Y'] ?? place['logo_y'] ?? place['y'];
    final logoX = double.tryParse(rawX.toString()) ?? 0;
    final logoY = double.tryParse(rawY.toString()) ?? 0;

    return Positioned(
      left: logoX - (markerSize / 2),
      top: logoY - (markerSize / 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: markerSize,
            height: markerSize,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.red, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Image.network(
                _getValidImageUrl(place['Logo']),
                fit: BoxFit.cover,
                errorBuilder:
                    (c, e, s) =>
                        const Icon(Icons.store, color: Colors.grey, size: 30),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(15),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 4),
              ],
            ),
            child: Text(
              place['Name_Place'] ?? '',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGhostArrow({required bool isUp, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      onVerticalDragEnd: (details) {
        if (isUp && details.primaryVelocity! > 0) onTap();
        if (!isUp && details.primaryVelocity! < 0) onTap();
      },
      child: Container(
        width: 120,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: isUp ? Alignment.bottomCenter : Alignment.topCenter,
            end: isUp ? Alignment.topCenter : Alignment.bottomCenter,
            colors: [
              Colors.white.withOpacity(0.0),
              Colors.white.withOpacity(0.7),
            ],
          ),
          borderRadius: BorderRadius.vertical(
            top: isUp ? const Radius.circular(30) : Radius.zero,
            bottom: !isUp ? const Radius.circular(30) : Radius.zero,
          ),
        ),
        child: Icon(
          isUp
              ? Icons.keyboard_arrow_up_rounded
              : Icons.keyboard_arrow_down_rounded,
          size: 40,
          color: Colors.black.withOpacity(0.3),
        ),
      ),
    );
  }

  Widget _buildRightControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildMapControls(),
        const SizedBox(height: 16),
        _buildFloorStrip(),
      ],
    );
  }

  Widget _buildMapControls() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: _zoomToStartPoint,
            child: Container(
              padding: const EdgeInsets.all(8.0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey[100],
              ),
              child: const Icon(
                Icons.my_location,
                size: 20,
                color: Colors.blue,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, indent: 10, endIndent: 10),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _setZoom(_currentScale + 0.5),
            child: const Padding(
              padding: EdgeInsets.all(8.0),
              child: Icon(Icons.add, size: 20, color: Colors.black87),
            ),
          ),
          SizedBox(
            height: 120,
            child: RotatedBox(
              quarterTurns: 3,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 16,
                  ),
                  activeTrackColor:
                      widget.isEmergency ? Colors.red : Colors.blue,
                  inactiveTrackColor: Colors.grey[200],
                  thumbColor: widget.isEmergency ? Colors.red : Colors.blue,
                ),
                child: Slider(
                  value: _currentScale.clamp(_minScale, _maxScale),
                  min: _minScale,
                  max: _maxScale,
                  onChanged: (value) {
                    setState(() => _currentScale = value);
                    _setZoom(value);
                  },
                ),
              ),
            ),
          ),
          InkWell(
            onTap: () => _setZoom(_currentScale - 0.5),
            child: const Padding(
              padding: EdgeInsets.all(8.0),
              child: Icon(Icons.remove, size: 20, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloorStrip() {
    final currentFloorId = _getFloorId(routeSegments[currentSegmentIndex][0]);
    List<int> availableFloors =
        routeSegments.map((seg) => _getFloorId(seg[0])).toSet().toList()
          ..sort();
    if (!availableFloors.contains(currentFloorId)) {
      availableFloors.add(currentFloorId);
      availableFloors.sort();
    }

    String rawName = floorNames[currentFloorId] ?? "$currentFloorId";
    String displayFloor = _extractFloorNumber(rawName);

    return Container(
      width: 50,
      constraints: const BoxConstraints(maxHeight: 300),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children:
                    availableFloors.reversed.map((floorId) {
                      bool isSelected = floorId == currentFloorId;
                      String listNameRaw = floorNames[floorId] ?? "$floorId";
                      String listName = _extractFloorNumber(listNameRaw);

                      return InkWell(
                        onTap: () => _changeFloorByTargetId(floorId),
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color:
                                isSelected
                                    ? (widget.isEmergency
                                        ? Colors.red
                                        : Colors.blue)
                                    : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            listName,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(height: 1, width: 30, color: Colors.grey[300]),
          const SizedBox(height: 8),
          Text(
            "FL",
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey[600],
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            displayFloor,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: widget.isEmergency ? Colors.red : Colors.blue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionPanel() {
    return DraggableScrollableSheet(
      initialChildSize: 0.2,
      minChildSize: 0.1,
      maxChildSize: 0.5,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.only(top: 10, bottom: 5),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.only(top: 0),
                  itemCount: instructionList.length,
                  separatorBuilder:
                      (c, i) => const Divider(height: 1, indent: 60),
                  itemBuilder: (context, index) {
                    final inst = instructionList[index];
                    if (index == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                            child: Row(
                              children: [
                                Icon(
                                  widget.isEmergency
                                      ? Icons.warning
                                      : Icons.directions,
                                  color:
                                      widget.isEmergency
                                          ? Colors.red
                                          : Colors.blue,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  widget.isEmergency
                                      ? 'emergency_route'.tr()
                                      : 'directions'.tr(),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          _buildInstructionItem(inst),
                        ],
                      );
                    }
                    return _buildInstructionItem(inst);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInstructionItem(RouteInstruction inst) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
      leading: CircleAvatar(
        backgroundColor: widget.isEmergency ? Colors.red[50] : Colors.blue[50],
        radius: 16,
        child: Icon(
          inst.icon,
          color: widget.isEmergency ? Colors.red : Colors.blue,
          size: 18,
        ),
      ),
      title: Text(inst.text, style: const TextStyle(fontSize: 14)),
      trailing:
          inst.distance != null
              ? Text(
                inst.distance!,
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              )
              : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingMaps) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final currentPath = routeSegments[currentSegmentIndex];
    final int currentFloorId = _getFloorId(currentPath[0]);
    final String mapUrl = floorImages[currentFloorId] ?? '';
    final Size mapSize = floorSizes[currentFloorId] ?? const Size(1000, 1000);

    int currentIdx = sortedFloorIds.indexOf(currentFloorId);
    bool canGoUp = currentIdx != -1 && currentIdx < sortedFloorIds.length - 1;
    bool canGoDown = currentIdx != -1 && currentIdx > 0;

    bool? isNextFloorUp;
    if (currentSegmentIndex < routeSegments.length - 1) {
      int currentF = _getFloorId(routeSegments[currentSegmentIndex][0]);
      int nextF = _getFloorId(routeSegments[currentSegmentIndex + 1][0]);
      isNextFloorUp = nextF > currentF;
    }

    bool isLastSegment = currentSegmentIndex == routeSegments.length - 1;
    bool showDestMarker = false;

    if (_destinationPlace != null) {
      int destFloor =
          int.tryParse(_destinationPlace['Floor_ID'].toString()) ?? -1;
      if (destFloor == currentFloorId) {
        showDestMarker = true;
      }
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.black),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      body: Stack(
        children: [
          // 1. Map Layer
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: _mapController,
              minScale: _minScale,
              maxScale: _maxScale,
              boundaryMargin: const EdgeInsets.all(1000),
              constrained: false,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 600),
                layoutBuilder: (currentChild, previousChildren) {
                  return Stack(
                    alignment: Alignment.topLeft,
                    children: <Widget>[
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  );
                },
                transitionBuilder: (Widget child, Animation<double> animation) {
                  final offset =
                      isGoingUp ? const Offset(0, -1) : const Offset(0, 1);
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: offset,
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeInOut,
                      ),
                    ),
                    child: child,
                  );
                },
                child: SizedBox(
                  key: ValueKey<int>(currentFloorId),
                  width: mapSize.width,
                  height: mapSize.height,
                  child: Stack(
                    children: [
                      if (mapUrl.isNotEmpty)
                        Positioned.fill(
                          child: Image.network(
                            mapUrl,
                            fit: BoxFit.fill,
                            errorBuilder:
                                (_, __, ___) => const Center(
                                  child: Icon(Icons.broken_image),
                                ),
                          ),
                        ),

                      // ร้านค้าบนชั้นนี้
                      ..._currentFloorPlaces
                          .map((place) => _buildShopMarker(place))
                          .toList(),

                      // เส้นนำทาง
                      CustomPaint(
                        size: mapSize,
                        painter: RoutePainter(
                          pathNodes: currentPath,
                          originalWidth: mapSize.width,
                          originalHeight: mapSize.height,
                          lineColor:
                              widget.isEmergency
                                  ? Colors.red
                                  : const Color(0xFF4285F4),
                        ),
                      ),

                      // จุด Marker ต้นทาง/ปลายทาง
                      CustomPaint(
                        size: mapSize,
                        painter: SegmentMarkerPainter(
                          pathNodes: currentPath,
                          originalWidth: mapSize.width,
                          originalHeight: mapSize.height,
                          isRouteStart: currentSegmentIndex == 0,
                          isRouteEnd: isLastSegment && !showDestMarker,
                          isSegmentStart: true,
                          isSegmentEnd: !isLastSegment,
                          isNextFloorUp: isNextFloorUp,
                        ),
                      ),

                      if (showDestMarker)
                        _buildDestinationMarker(_destinationPlace),

                      // ✅ แสดงผู้ใช้แบบสไตล์ Google Maps (เมื่อกด Start Navigation)
                      if (isNavigating &&
                          userLocation != null &&
                          userLocation!['floor_id'] == currentFloorId)
                        AnimatedBuilder(
                          animation: _pulseController,
                          builder: (context, child) {
                            double ux =
                                double.tryParse(
                                  userLocation!['x'].toString(),
                                ) ??
                                0;
                            double uy =
                                double.tryParse(
                                  userLocation!['y'].toString(),
                                ) ??
                                0;

                            // รวมองศาเข็มทิศ + องศาชดเชยแผนที่
                            double finalHeading =
                                _userCompassHeading + _mapRotationOffset;

                            return Positioned(
                              left: ux - 40,
                              top: uy - 40,
                              child: Transform.rotate(
                                angle: finalHeading,
                                child: Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    // 1. วงกลมสว่างๆ แผ่ออก (Pulse Effect)
                                    Container(
                                      width: 80,
                                      height: 80,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.blueAccent.withOpacity(
                                          0.3 * (1 - _pulseController.value),
                                        ),
                                      ),
                                    ),

                                    // 2. ลำแสง/รูปสามเหลี่ยมบอกทิศ (ชี้ไปด้านบนเสมอ ก่อนโดนสั่งหมุน)
                                    Positioned(
                                      top: 15,
                                      child: CustomPaint(
                                        size: const Size(30, 30),
                                        painter: HeadingConePainter(
                                          color: Colors.blue.withOpacity(0.6),
                                        ),
                                      ),
                                    ),

                                    // 3. จุดกลมสีฟ้า ขอบขาว (ตำแหน่งเป๊ะๆ)
                                    Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.blue,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Colors.black38,
                                            blurRadius: 4,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 2. Ghost Arrows
          if (canGoUp)
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 80),
                child: _buildGhostArrow(isUp: true, onTap: _goUpFloor),
              ),
            ),

          if (canGoDown)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 230),
                child: _buildGhostArrow(isUp: false, onTap: _goDownFloor),
              ),
            ),

          // 3. UI Controls
          Positioned(right: 16, top: 100, child: _buildRightControls()),

          // 4. Navigation Button
          Positioned(
            right: 16,
            bottom: 230,
            child: FloatingActionButton.extended(
              heroTag: "nav_main",
              onPressed: _toggleNavigation,
              backgroundColor:
                  isNavigating
                      ? Colors.red
                      : (widget.isEmergency ? Colors.red : Colors.blue),
              icon: Icon(
                isNavigating ? Icons.stop : Icons.navigation,
                color: Colors.white,
              ),
              label: Text(
                isNavigating ? "Stop" : "Start",
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          // 5. Instruction Sheet
          _buildInstructionPanel(),
        ],
      ),
    );
  }
}

// ========== CustomPainters ==========

// ✅ Painter วาดลำแสงบอกทิศทาง (เหมือน Google Maps)
class HeadingConePainter extends CustomPainter {
  final Color color;

  HeadingConePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.fill;

    // วาดทรงกรวย (สามเหลี่ยม) ชี้ขึ้นด้านบน
    final path = Path();
    path.moveTo(size.width / 2, 0); // จุดยอดสามเหลี่ยม
    path.lineTo(0, size.height); // มุมซ้ายล่าง
    path.lineTo(size.width, size.height); // มุมขวาล่าง
    path.close();

    // สร้าง Shader ให้ไล่ระดับสีจางหายไปด้านบน (Gradient)
    paint.shader = ui.Gradient.linear(
      Offset(size.width / 2, size.height), // จากล่าง
      Offset(size.width / 2, 0), // ไปบน
      [color, color.withOpacity(0.0)],
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RoutePainter extends CustomPainter {
  final List<dynamic> pathNodes;
  final double originalWidth;
  final double originalHeight;
  final Color lineColor;

  RoutePainter({
    required this.pathNodes,
    required this.originalWidth,
    required this.originalHeight,
    this.lineColor = const Color(0xFF4285F4),
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (pathNodes.isEmpty) return;

    double scaleX = size.width / originalWidth;
    double scaleY = size.height / originalHeight;

    final paint =
        Paint()
          ..color = lineColor
          ..strokeWidth = 6
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;

    final arrowPaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;

    final path = Path();
    double startX = double.parse(pathNodes[0]['X'].toString()) * scaleX;
    double startY = double.parse(pathNodes[0]['Y'].toString()) * scaleY;
    path.moveTo(startX, startY);

    for (int i = 0; i < pathNodes.length - 1; i++) {
      var curr = pathNodes[i];
      var next = pathNodes[i + 1];

      double x1 = double.parse(curr['X'].toString()) * scaleX;
      double y1 = double.parse(curr['Y'].toString()) * scaleY;
      double x2 = double.parse(next['X'].toString()) * scaleX;
      double y2 = double.parse(next['Y'].toString()) * scaleY;

      path.lineTo(x2, y2);

      double dx = x2 - x1;
      double dy = y2 - y1;
      double distance = math.sqrt(dx * dx + dy * dy);

      if (distance > 30) {
        double midX = (x1 + x2) / 2;
        double midY = (y1 + y2) / 2;
        double angle = math.atan2(dy, dx);
        _drawSmallArrowHead(canvas, midX, midY, angle, arrowPaint);
      }
    }
    canvas.drawPath(path, paint);
  }

  void _drawSmallArrowHead(
    Canvas canvas,
    double x,
    double y,
    double angle,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    double arrowSize = 6.0;
    Path arrowPath = Path();
    arrowPath.moveTo(arrowSize, 0);
    arrowPath.lineTo(-arrowSize, arrowSize * 0.6);
    arrowPath.lineTo(-arrowSize, -arrowSize * 0.6);
    arrowPath.close();
    canvas.drawPath(arrowPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(oldDelegate) => true;
}

class SegmentMarkerPainter extends CustomPainter {
  final List<dynamic> pathNodes;
  final double originalWidth;
  final double originalHeight;
  final bool isRouteStart;
  final bool isRouteEnd;
  final bool isSegmentStart;
  final bool isSegmentEnd;
  final bool? isNextFloorUp;

  SegmentMarkerPainter({
    required this.pathNodes,
    required this.originalWidth,
    required this.originalHeight,
    required this.isRouteStart,
    required this.isRouteEnd,
    this.isSegmentStart = true,
    this.isSegmentEnd = true,
    this.isNextFloorUp,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (pathNodes.isEmpty) return;

    double sx = size.width / originalWidth;
    double sy = size.height / originalHeight;

    var startNode = pathNodes.first;
    var endNode = pathNodes.last;

    if (isRouteStart) {
      _drawStartTarget(canvas, startNode, sx, sy);
    } else if (isSegmentStart) {
      if (pathNodes.length > 1) {
        var secondNode = pathNodes[1];
        double x1 = double.parse(startNode['X'].toString()) * sx;
        double y1 = double.parse(startNode['Y'].toString()) * sy;
        double x2 = double.parse(secondNode['X'].toString()) * sx;
        double y2 = double.parse(secondNode['Y'].toString()) * sy;
        double angle = math.atan2(y2 - y1, x2 - x1);

        _drawDirectionalArrow(canvas, x1, y1, angle);
      } else {
        _drawSmallTarget(canvas, startNode, sx, sy);
      }
    }

    if (isRouteEnd) {
      _drawPin(canvas, endNode, sx, sy, color: Colors.red);
    } else if (isSegmentEnd) {
      _drawConnectionPoint(
        canvas,
        endNode,
        sx,
        sy,
        isUp: isNextFloorUp ?? true,
      );
    }
  }

  void _drawStartTarget(Canvas canvas, dynamic node, double sx, double sy) {
    Offset pos = Offset(
      double.parse(node['X'].toString()) * sx,
      double.parse(node['Y'].toString()) * sy,
    );
    Paint fillPaint = Paint()..color = Colors.blue;
    canvas.drawCircle(pos, 10, fillPaint);
    Paint whiteRing =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;
    canvas.drawCircle(pos, 14, whiteRing);
    Paint outerRing =
        Paint()
          ..color = Colors.blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;
    canvas.drawCircle(pos, 22, outerRing);
    Paint crossHair =
        Paint()
          ..color = Colors.blue
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(pos.dx, pos.dy - 32),
      Offset(pos.dx, pos.dy - 22),
      crossHair,
    );
    canvas.drawLine(
      Offset(pos.dx, pos.dy + 22),
      Offset(pos.dx, pos.dy + 32),
      crossHair,
    );
    canvas.drawLine(
      Offset(pos.dx - 32, pos.dy),
      Offset(pos.dx - 22, pos.dy),
      crossHair,
    );
    canvas.drawLine(
      Offset(pos.dx + 22, pos.dy),
      Offset(pos.dx + 32, pos.dy),
      crossHair,
    );
  }

  void _drawDirectionalArrow(Canvas canvas, double x, double y, double angle) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);

    Paint circlePaint =
        Paint()..color = const ui.Color.fromARGB(255, 231, 112, 21);
    canvas.drawCircle(Offset.zero, 18, circlePaint);

    Paint borderPaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
    canvas.drawCircle(Offset.zero, 18, borderPaint);

    Paint arrowPaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;
    Path path = Path();
    path.moveTo(8, 0);
    path.lineTo(-6, 7);
    path.lineTo(-6, -7);
    path.close();

    canvas.drawPath(path, arrowPaint);
    canvas.restore();
  }

  void _drawPin(
    Canvas canvas,
    dynamic node,
    double sx,
    double sy, {
    required Color color,
  }) {
    Offset pos = Offset(
      double.parse(node['X'].toString()) * sx,
      double.parse(node['Y'].toString()) * sy,
    );
    IconData icon = Icons.location_on;
    TextPainter tp = TextPainter(textDirection: ui.TextDirection.ltr);
    tp.text = TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontSize: 78,
        fontFamily: icon.fontFamily,
        color: color,
        shadows: const [
          Shadow(blurRadius: 4, color: Colors.black38, offset: Offset(2, 2)),
        ],
      ),
    );
    tp.layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height + 8));
  }

  void _drawSmallTarget(Canvas canvas, dynamic node, double sx, double sy) {
    Offset pos = Offset(
      double.parse(node['X'].toString()) * sx,
      double.parse(node['Y'].toString()) * sy,
    );
    Paint fillPaint = Paint()..color = Colors.blue;
    canvas.drawCircle(pos, 6, fillPaint);
    canvas.drawCircle(pos, 4, Paint()..color = Colors.white);
  }

  void _drawConnectionPoint(
    Canvas canvas,
    dynamic node,
    double sx,
    double sy, {
    required bool isUp,
  }) {
    Offset pos = Offset(
      double.parse(node['X'].toString()) * sx,
      double.parse(node['Y'].toString()) * sy,
    );
    Color bgColor = Colors.orange;

    canvas.drawCircle(pos, 20, Paint()..color = bgColor);
    canvas.drawCircle(
      pos,
      21,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    IconData icon = isUp ? Icons.arrow_upward : Icons.arrow_downward;

    TextPainter tp = TextPainter(textDirection: ui.TextDirection.ltr);
    tp.text = TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontSize: 25,
        fontFamily: icon.fontFamily,
        color: Colors.white,
        fontWeight: FontWeight.bold,
      ),
    );
    tp.layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(oldDelegate) => true;
}
