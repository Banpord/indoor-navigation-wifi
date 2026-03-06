import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:easy_localization/easy_localization.dart';
import 'route_screen.dart';
import '../services/api_service.dart';

// ✅ Class ชื่อ UserScreen (ตรงกับที่ main.dart เรียก)
class UserScreen extends StatefulWidget {
  final int? targetNodeId;
  final int buildingId;

  const UserScreen({super.key, this.targetNodeId, this.buildingId = 1});

  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  final ApiService _apiService = ApiService();

  // Data Lists
  List<dynamic> buildings = [];
  List<dynamic> floors = [];
  List<dynamic> places = [];
  Map<int, String> placeLogos = {};

  // Selection
  int? selectedBuildingId;
  int? selectedFloorId;

  // Navigation
  dynamic startNode;
  dynamic endNode;

  // Flags
  bool isLoadingData = true;
  bool isCalculating = false;
  bool isLocating = false;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  // --- Helpers ---
  String _getValidImageUrl(String? path) {
    if (path == null || path.isEmpty || path == 'null') return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    return '${_apiService.baseUrl}/$cleanPath';
  }

  String _getFloorName(dynamic place) {
    if (place == null) return '-';
    if (place['Floor_Name_Localized'] != null) {
      return place['Floor_Name_Localized'].toString();
    }
    if (place['Floor_Name'] != null) return place['Floor_Name'].toString();
    if (place['Floor_ID'] != null) return 'ชั้น ${place['Floor_ID']}';
    return '-';
  }

  // --- Load Data ---
  Future<void> _initData() async {
    setState(() => isLoadingData = true);
    try {
      final b = await _apiService.fetchBuildings();
      if (mounted) {
        setState(() {
          buildings = b;
          if (buildings.isNotEmpty) {
            // เลือกตึกตาม buildingId ที่ส่งมา หรือตึกแรก
            if (buildings.any((x) => x['Building_ID'] == widget.buildingId)) {
              selectedBuildingId = widget.buildingId;
            } else {
              selectedBuildingId = buildings[0]['Building_ID'];
            }
            _fetchFloorsAndPlaces(selectedBuildingId!);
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

  Future<void> _fetchFloorsAndPlaces(int buildingId) async {
    try {
      final f = await _apiService.fetchFloors(buildingId);
      final p = await _apiService.getAllPlaces(
        buildingId: buildingId,
        lang: context.locale.languageCode,
      );
      final routers = await _apiService.fetchRouters(floorId: null);

      Map<int, String> tempLogoMap = {};
      for (var place in p) {
        if (place['Place_ID'] != null) {
          tempLogoMap[place['Place_ID']] = place['Logo'] ?? '';
        }
      }

      // Merge Router Data
      List<dynamic> mergedPlaces =
          routers
              .where((item) {
                return (item['Building_ID'] ?? item['buildingId']) ==
                    buildingId;
              })
              .map((router) {
                var matchingPlace = p.firstWhere(
                  (place) => place['Router_id'] == router['Router_id'],
                  orElse: () => null,
                );

                if (matchingPlace != null) {
                  return {
                    ...router,
                    'Name_Place': matchingPlace['Name_Place'],
                    'Floor_Name': matchingPlace['Floor_Name'],
                    'Floor_Name_Localized':
                        matchingPlace['Floor_Name_Localized'],
                    'Floor_ID': matchingPlace['Floor_ID'] ?? router['Floor_ID'],
                    'Place_ID': matchingPlace['Place_ID'],
                  };
                }
                return router;
              })
              .toList();

      if (mounted) {
        setState(() {
          floors = f;
          places = mergedPlaces;
          placeLogos = tempLogoMap;
          isLoadingData = false;

          // Auto select target if provided
          if (widget.targetNodeId != null && endNode == null) {
            var target = places.firstWhere(
              (p) => p['Router_id'] == widget.targetNodeId,
              orElse: () => null,
            );
            if (target != null) {
              endNode = target;
              if (target['Floor_ID'] != null) {
                selectedFloorId = target['Floor_ID'];
              }
            }
          }
        });
      }
    } catch (e) {
      debugPrint("❌ Fetch Error: $e");
      if (mounted) setState(() => isLoadingData = false);
    }
  }

  // --- System Check Dialog ---
  void _runSystemCheck() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            String statusLog = "กำลังทดสอบระบบ...\n";
            bool isTesting = true;

            void appendLog(String msg) {
              setDialogState(() => statusLog += "$msg\n");
            }

            void startTest() async {
              try {
                appendLog("🔹 1. ตรวจสอบ API...");
                final b = await _apiService.fetchBuildings();
                appendLog("   ✅ พบ ${b.length} ตึก");

                if (b.isNotEmpty) {
                  int bId = b[0]['Building_ID'];
                  appendLog("🔹 2. ตรวจสอบชั้น (ID: $bId)...");
                  final f = await _apiService.fetchFloors(bId);
                  appendLog("   ✅ พบ ${f.length} ชั้น");

                  appendLog("🔹 3. ตรวจสอบสถานที่...");
                  final p = await _apiService.getAllPlaces(buildingId: bId);
                  appendLog("   ✅ พบ ${p.length} สถานที่");
                }
                appendLog("\n🎉 ทดสอบเสร็จสิ้น!");
              } catch (e) {
                appendLog("\n❌ Error: $e");
              } finally {
                setDialogState(() => isTesting = false);
              }
            }

            if (statusLog == "กำลังทดสอบระบบ...\n") {
              Future.delayed(Duration.zero, startTest);
            }

            return AlertDialog(
              title: const Text("System Check"),
              content: Container(
                width: double.maxFinite,
                height: 250,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    statusLog,
                    style: const TextStyle(
                      color: Colors.greenAccent,
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              actions: [
                if (!isTesting)
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("ปิด"),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  // --- Logic Navigation ---
  void _swapLocations() {
    setState(() {
      var temp = startNode;
      startNode = endNode;
      endNode = temp;
    });
  }

  Future<void> _useCurrentLocation() async {
    setState(() => isLocating = true);

    var status = await Permission.location.request();
    if (!status.isGranted) {
      _showSnack('scan_wifi_hint'.tr());
      setState(() => isLocating = false);
      return;
    }

    final canScan = await WiFiScan.instance.canStartScan(askPermissions: true);
    if (canScan != CanStartScan.yes) {
      _showSnack('scan_error'.tr());
      setState(() => isLocating = false);
      return;
    }

    Map<String, List<int>> rssiCollector = {};
    for (int i = 0; i < 3; i++) {
      await WiFiScan.instance.startScan();
      await Future.delayed(const Duration(seconds: 1));
      final results = await WiFiScan.instance.getScannedResults();
      for (var ap in results) {
        if (ap.level > -90 && ap.ssid.isNotEmpty) {
          if (!rssiCollector.containsKey(ap.bssid)) {
            rssiCollector[ap.bssid] = [];
          }
          rssiCollector[ap.bssid]!.add(ap.level);
        }
      }
    }

    if (rssiCollector.isEmpty) {
      _showSnack('wifi_not_found'.tr());
      setState(() => isLocating = false);
      return;
    }

    List<dynamic> averagedResults =
        rssiCollector.entries.map((entry) {
          double avg = entry.value.reduce((a, b) => a + b) / entry.value.length;
          return {
            'bssid': entry.key,
            'level': avg.round(),
            'rssi': avg.round(),
          };
        }).toList();

    try {
      final userLocation = await _apiService.locateUser(averagedResults);

      if (userLocation != null && userLocation['found'] == true) {
        int fId = userLocation['floor_id'];
        double uX = double.parse(userLocation['x'].toString());
        double uY = double.parse(userLocation['y'].toString());

        dynamic nearestNode = _findNearestNode(uX, uY, fId);

        if (nearestNode != null) {
          setState(() {
            startNode = nearestNode;
            // ✅ เปลี่ยนมาดึง Name_Place เป็นหลัก
            String nearName = nearestNode['Name_Place'] ?? "บริเวณนี้";
            startNode['displayName'] = "${'current_location'.tr()} ($nearName)";

            if (floors.any((f) => f['Floor_ID'] == fId)) {
              selectedFloorId = fId;
            }
          });
          _showSnack('location_found'.tr(args: [fId.toString()]));
        } else {
          _showSnack('location_no_node'.tr());
        }
      } else {
        _showSnack('location_failed'.tr());
      }
    } catch (e) {
      debugPrint("Locate Error: $e");
      _showSnack("Error finding location");
    } finally {
      setState(() => isLocating = false);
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

  Future<void> _calculateRoute() async {
    if (startNode == null || endNode == null) return;
    setState(() => isCalculating = true);

    try {
      int startId =
          startNode['Router_id'] == -1
              ? (startNode['Router_id'] ?? 0)
              : startNode['Router_id'];
      int endId = endNode['Router_id'];

      // ถ้าเป็น User Location (-1) หา ID ที่ใกล้ที่สุดจริงๆ อีกที
      if (startId == -1 || startId == 0) {
        double sx = double.parse(startNode['X'].toString());
        double sy = double.parse(startNode['Y'].toString());
        int sf = startNode['Floor_ID'];
        dynamic nearest = _findNearestNode(sx, sy, sf);
        if (nearest != null) startId = nearest['Router_id'];
      }

      final result = await _apiService.navigate(startId, endId);

      if (mounted) {
        setState(() => isCalculating = false);
        if (result['found'] == true) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (context) => RouteScreen(
                    pathNodes: result['path'],
                    buildingId: selectedBuildingId ?? 1,
                    destinationFloorId: endNode['Floor_ID'],
                  ),
            ),
          );
        } else {
          _showSnack('route_not_found'.tr());
        }
      }
    } catch (e) {
      debugPrint('Navigation Error: $e');
      if (mounted) {
        setState(() => isCalculating = false);
        _showSnack('error_occurred'.tr());
      }
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showSearchModal(bool isSelectingStart) {
    // ✅ กรองให้แสดงเฉพาะโหนดที่มี Name_Place เท่านั้น (ไม่เอา Router ไม่มีชื่อ)
    final displayPlaces =
        places.where((place) {
          if (selectedFloorId != null) {
            if (place['Floor_ID'] != selectedFloorId) return false;
          }
          return place['Name_Place'] != null &&
              place['Name_Place'].toString().trim().isNotEmpty;
        }).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredPlaces =
                displayPlaces.where((place) {
                  if (searchQuery.isEmpty) return true;
                  // ✅ ค้นหาจากชื่อสถานที่เท่านั้น
                  String name = place['Name_Place'] ?? '';
                  return name.toLowerCase().contains(searchQuery.toLowerCase());
                }).toList();

            // ดึงชื่อชั้นมาแสดงผลในหัวข้อตัวกรอง
            String filterFloorDisplay = "";
            if (selectedFloorId != null) {
              var fObj = floors.firstWhere(
                (f) => f['Floor_ID'] == selectedFloorId,
                orElse: () => null,
              );
              if (fObj != null) {
                filterFloorDisplay =
                    fObj['Floor_Name_Localized'] ??
                    fObj['Floor_Name'] ??
                    "ชั้น $selectedFloorId";
              } else {
                filterFloorDisplay = "ชั้น $selectedFloorId";
              }
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.7,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (context, scrollController) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        isSelectingStart
                            ? 'select_start'.tr()
                            : 'select_end'.tr(),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (selectedFloorId != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Text(
                          "แสดงเฉพาะ $filterFloorDisplay",
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'search_hint'.tr(),
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.grey[100],
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged:
                            (value) => setModalState(() => searchQuery = value),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (isSelectingStart && searchQuery.isEmpty) ...[
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.blue,
                          child: Icon(Icons.my_location, color: Colors.white),
                        ),
                        title: Text(
                          'current_location'.tr(),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                        subtitle: Text('scan_wifi_hint'.tr()),
                        onTap: () {
                          Navigator.pop(context);
                          _useCurrentLocation();
                        },
                      ),
                      const Divider(),
                    ],
                    Expanded(
                      child:
                          filteredPlaces.isEmpty
                              ? Center(child: Text('no_data'.tr()))
                              : ListView.separated(
                                controller: scrollController,
                                itemCount: filteredPlaces.length,
                                separatorBuilder:
                                    (c, i) => const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final place = filteredPlaces[index];
                                  // ✅ แสดงชื่อสถานที่เท่านั้น
                                  String name =
                                      place['Name_Place'] ?? "สถานที่";

                                  String logoPath = '';
                                  if (place['Place_ID'] != null &&
                                      placeLogos.containsKey(
                                        place['Place_ID'],
                                      )) {
                                    logoPath = placeLogos[place['Place_ID']]!;
                                  }
                                  String imageUrl = _getValidImageUrl(logoPath);

                                  return ListTile(
                                    leading: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child:
                                          imageUrl.isNotEmpty
                                              ? Image.network(
                                                imageUrl,
                                                width: 50,
                                                height: 50,
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (c, e, s) =>
                                                        _buildFallbackIcon(),
                                              )
                                              : _buildFallbackIcon(),
                                    ),
                                    title: Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    subtitle: Text(
                                      _getFloorName(place),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    onTap: () {
                                      setState(() {
                                        if (isSelectingStart) {
                                          startNode = place;
                                          startNode['displayName'] = null;
                                        } else {
                                          endNode = place;
                                        }
                                      });
                                      Navigator.pop(context);
                                    },
                                  );
                                },
                              ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildFallbackIcon() {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.store, color: Colors.deepOrange, size: 22),
    );
  }

  // ✅ UI
  @override
  Widget build(BuildContext context) {
    // ✅ ตัด Router_Name ทิ้ง ให้แสดงแค่ Name_Place
    String startName =
        startNode != null
            ? (startNode['displayName'] ??
                startNode['Name_Place'] ??
                'จุดเริ่มต้น')
            : 'select_start'.tr();

    String endName =
        endNode != null
            ? (endNode['Name_Place'] ?? 'จุดหมายปลายทาง')
            : 'select_end'.tr();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('find_route_title'.tr()),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.monitor_heart_outlined, color: Colors.red),
            tooltip: "System Check",
            onPressed: _runSystemCheck,
          ),
        ],
      ),
      body:
          isLoadingData
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      // 1. ตัวกรอง (ตึก/ชั้น)
                      Card(
                        elevation: 0,
                        color: Colors.purple.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.purple.shade100),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "ตัวกรอง",
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  // Dropdown ตึก
                                  Expanded(
                                    flex: 3,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<int>(
                                          isExpanded: true,
                                          value: selectedBuildingId,
                                          hint: const Text("อาคาร"),
                                          items:
                                              buildings.map((b) {
                                                return DropdownMenuItem<int>(
                                                  value: b['Building_ID'],
                                                  child: Text(
                                                    b['Building_Name'] ??
                                                        'อาคาร ${b['Building_ID']}',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    maxLines: 1,
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                );
                                              }).toList(),
                                          onChanged: (val) {
                                            if (val != null) {
                                              setState(
                                                () => selectedBuildingId = val,
                                              );
                                              _fetchFloorsAndPlaces(val);
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Dropdown ชั้น
                                  Expanded(
                                    flex: 2,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<int>(
                                          isExpanded: true,
                                          value: selectedFloorId,
                                          hint: const Text("ชั้น"),
                                          items:
                                              floors.map((f) {
                                                // ✅ แสดงชื่อชั้นจริงๆ ไม่เอาแค่ ID
                                                String floorDisplay =
                                                    f['Floor_Name_Localized'] ??
                                                    f['Floor_Name'] ??
                                                    "ชั้น ${f['Floor_ID']}";
                                                return DropdownMenuItem<int>(
                                                  value: f['Floor_ID'],
                                                  child: Text(
                                                    floorDisplay,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                );
                                              }).toList(),
                                          onChanged:
                                              (val) => setState(
                                                () => selectedFloorId = val,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 2. เลือกต้นทาง/ปลายทาง
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Column(
                          children: [
                            _buildLocationItem(
                              title: 'start_point'.tr(),
                              value: startName,
                              icon: Icons.my_location,
                              color: Colors.blue,
                              isLoading: isLocating,
                              onTap: () => _showSearchModal(true),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  const Divider(indent: 40, endIndent: 40),
                                  InkWell(
                                    onTap: _swapLocations,
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.swap_vert,
                                        color: Colors.grey,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _buildLocationItem(
                              title: 'destination'.tr(),
                              value: endName,
                              icon: Icons.location_on,
                              color: Colors.red,
                              onTap: () => _showSearchModal(false),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // 3. ปุ่มเริ่มนำทาง
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed:
                              (isCalculating ||
                                      startNode == null ||
                                      endNode == null ||
                                      isLocating)
                                  ? null
                                  : _calculateRoute,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color.fromARGB(
                              255,
                              29,
                              77,
                              222,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            disabledBackgroundColor: Colors.grey[300],
                            elevation: 0,
                          ),
                          child:
                              isCalculating
                                  ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : Text(
                                    'start_navigation'.tr(),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
    );
  }

  Widget _buildLocationItem({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            if (isLoading)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(icon, color: color, size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
