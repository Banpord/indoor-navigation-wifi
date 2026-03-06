import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:easy_localization/easy_localization.dart';
import 'route_screen.dart';
import '../services/api_service.dart';

class NavigateScreen extends StatefulWidget {
  final int? targetNodeId;
  final int buildingId;

  const NavigateScreen({super.key, this.targetNodeId, this.buildingId = 1});

  @override
  State<NavigateScreen> createState() => _NavigateScreenState();
}

class _NavigateScreenState extends State<NavigateScreen> {
  final ApiService _apiService = ApiService();

  List<dynamic> places = [];
  Map<int, String> placeLogos = {};

  bool isLoadingData = true;
  bool isCalculating = false;
  bool isLocating = false;

  dynamic startNode;
  dynamic endNode;

  @override
  void initState() {
    super.initState();
    _fetchPlacesAndImages();
  }

  String _getValidImageUrl(String? path) {
    if (path == null || path.isEmpty || path == 'null') return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    return '${_apiService.baseUrl}/$cleanPath';
  }

  String _getFloorName(dynamic place) {
    if (place == null) return '-';
    if (place['Floor_Name_Localized'] != null)
      return place['Floor_Name_Localized'].toString();
    if (place['Floor_Name'] != null) return place['Floor_Name'].toString();
    if (place['Floor_ID'] != null)
      return '${"floor".tr()} ${place['Floor_ID']}';
    if (place['Floor'] != null) return '${"floor".tr()} ${place['Floor']}';
    return '-';
  }

  Future<void> _fetchPlacesAndImages() async {
    try {
      final routersData = await _apiService.fetchRouters(floorId: null);
      final placesData = await _apiService.getAllPlaces(
        buildingId: widget.buildingId,
        lang: context.locale.languageCode,
      );

      Map<int, String> tempLogoMap = {};
      for (var p in placesData) {
        if (p['Place_ID'] != null) {
          tempLogoMap[p['Place_ID']] = p['Logo'] ?? '';
        }
      }

      if (mounted) {
        setState(() {
          placeLogos = tempLogoMap;
          places =
              routersData
                  .where((item) {
                    return (item['Building_ID'] ?? item['buildingId']) ==
                        widget.buildingId;
                  })
                  .map((router) {
                    var matchingPlace = placesData.firstWhere(
                      (p) => p['Router_id'] == router['Router_id'],
                      orElse: () => null,
                    );

                    if (matchingPlace != null) {
                      return {
                        ...router,
                        'Name_Place': matchingPlace['Name_Place'],
                        'Floor_Name': matchingPlace['Floor_Name'],
                        'Floor_Name_Localized':
                            matchingPlace['Floor_Name_Localized'],
                        'Floor_ID':
                            matchingPlace['Floor_ID'] ?? router['Floor_ID'],
                        'Place_ID': matchingPlace['Place_ID'],
                      };
                    }
                    return router;
                  })
                  .toList();

          isLoadingData = false;

          if (widget.targetNodeId != null) {
            try {
              endNode = places.firstWhere(
                (p) => p['Router_id'] == widget.targetNodeId,
              );
            } catch (e) {
              print("Target node not found");
            }
          }
        });
      }
    } catch (e) {
      print('Error fetching data: $e');
      if (mounted) setState(() => isLoadingData = false);
    }
  }

  // ✅ ฟังก์ชันสลับต้นทาง <-> ปลายทาง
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
    int scanRounds = 3;

    for (int i = 0; i < scanRounds; i++) {
      await WiFiScan.instance.startScan();
      await Future.delayed(const Duration(seconds: 1));
      final results = await WiFiScan.instance.getScannedResults();

      for (var ap in results) {
        if (ap.level > -85) {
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

    final userLocation = await _apiService.locateUser(averagedResults);

    if (userLocation != null && userLocation['found'] == true) {
      dynamic nearestNode = _findNearestNode(
        double.parse(userLocation['x'].toString()),
        double.parse(userLocation['y'].toString()),
        userLocation['floor_id'],
      );

      if (nearestNode != null) {
        setState(() {
          startNode = nearestNode;
          String nearName =
              nearestNode['Name_Place'] ??
              nearestNode['Router_Name'] ??
              "Corridor";
          startNode['displayName'] = "${'current_location'.tr()} ($nearName)";
        });
        _showSnack(
          'location_found'.tr(args: [userLocation['floor_id'].toString()]),
        );
      } else {
        _showSnack('location_no_node'.tr());
      }
    } else {
      _showSnack('location_failed'.tr());
    }

    setState(() => isLocating = false);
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

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _calculateRoute() async {
    if (startNode == null || endNode == null) return;
    setState(() => isCalculating = true);

    try {
      int startId = startNode['Router_id'];
      int endId = endNode['Router_id'];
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
                    buildingId: widget.buildingId,
                    destinationFloorId: endNode['Floor_ID'],
                  ),
            ),
          );
        } else {
          _showSnack('route_not_found'.tr());
        }
      }
    } catch (e) {
      print('Navigation Error: $e');
      if (mounted) {
        setState(() => isCalculating = false);
        _showSnack('error_occurred'.tr());
      }
    }
  }

  void _showSearchModal(bool isSelectingStart) {
    final displayPlaces =
        places.where((place) {
          return place['Place_ID'] != null ||
              (place['Name_Place'] != null && place['Name_Place'] != '');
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
                  String name =
                      place['Name_Place'] ?? place['Router_Name'] ?? '';
                  return name.toLowerCase().contains(searchQuery.toLowerCase());
                }).toList();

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
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 0,
                            horizontal: 10,
                          ),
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
                                  String name =
                                      place['Name_Place'] ??
                                      place['Router_Name'] ??
                                      "Place";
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

  @override
  Widget build(BuildContext context) {
    String startName =
        startNode != null
            ? (startNode['displayName'] ??
                startNode['Name_Place'] ??
                startNode['Router_Name'])
            : 'select_start'.tr();

    String endName =
        endNode != null
            ? (endNode['Name_Place'] ?? endNode['Router_Name'])
            : 'select_end'.tr();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('find_route_title'.tr()),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body:
          isLoadingData
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    // --- ส่วนเลือกต้นทาง / ปลายทาง + ปุ่มสลับ ---
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.grey[50], // พื้นหลังเทาอ่อนๆ
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey[300]!), // เส้นขอบ
                      ),
                      child: Column(
                        children: [
                          // 1. ต้นทาง
                          _buildLocationItem(
                            title: 'start_point'.tr(),
                            value: startName,
                            icon: Icons.my_location,
                            color: Colors.blue,
                            isLoading: isLocating,
                            onTap: () => _showSearchModal(true),
                          ),

                          // ✅ 2. ปุ่มสลับ (Swap Button)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                            ), // ระยะห่างบนล่าง
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const Divider(
                                  height: 1,
                                  indent: 40,
                                  endIndent: 40,
                                ), // เส้นขีดกลาง
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.grey[300]!,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: IconButton(
                                    icon: const Icon(
                                      Icons.swap_vert,
                                      color: Colors.grey,
                                    ),
                                    onPressed:
                                        _swapLocations, // เรียกฟังก์ชันสลับ
                                    constraints: const BoxConstraints(
                                      minWidth: 40,
                                      minHeight: 40,
                                    ),
                                    padding: EdgeInsets.zero,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // 3. ปลายทาง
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

                    const Spacer(),

                    // --- ปุ่มเริ่มนำทาง ---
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
                          ), // สีน้ำเงิน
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
    );
  }

  // Helper สร้าง Item เลือกสถานที่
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
