import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:easy_localization/easy_localization.dart';
import 'navigate_screen.dart';
import 'route_screen.dart';
import 'place_detail_screen.dart';
import '../services/api_service.dart';

class MapsScreen extends StatefulWidget {
  final int buildingId;
  final String buildingName;

  const MapsScreen({
    super.key,
    this.buildingId = 1,
    this.buildingName = 'แผนที่',
  });

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  final TransformationController _transformationController =
      TransformationController();
  final ApiService _apiService = ApiService();

  double _currentScale = 1.0;
  final double _minScale = 0.5;
  final double _maxScale = 4.0;

  List<dynamic> floors = [];
  bool isLoading = true;
  String? errorMessage;

  dynamic currentFloorId;
  String? currentMapUrl;

  double? actualImageWidth;
  double? actualImageHeight;

  List<dynamic> _allPlaces = [];
  List<dynamic> _currentFloorPlaces = [];

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(() {
      if (mounted) {
        setState(() {
          _currentScale = _transformationController.value.getMaxScaleOnAxis();
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchFloors();
      _fetchAllPlaces();
    });
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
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

    final Matrix4 currentMatrix = _transformationController.value;
    final double currentScaleValue = currentMatrix.getMaxScaleOnAxis();

    final double sceneCenterX =
        (centerX - currentMatrix.getTranslation().x) / currentScaleValue;
    final double sceneCenterY =
        (centerY - currentMatrix.getTranslation().y) / currentScaleValue;

    final double newTransX = centerX - (sceneCenterX * newScale);
    final double newTransY = centerY - (sceneCenterY * newScale);

    _transformationController.value =
        Matrix4.identity()
          ..translate(newTransX, newTransY)
          ..scale(newScale);
  }

  void _centerMap() {
    if (actualImageWidth == null || actualImageHeight == null) return;

    final Size screenSize = MediaQuery.of(context).size;
    final double xOffset = (screenSize.width - actualImageWidth!) / 2;
    final double yOffset = (screenSize.height - actualImageHeight!) / 2;

    setState(() {
      _transformationController.value =
          Matrix4.identity()..translate(xOffset, yOffset);
    });
  }

  Future<ui.Image> _getImageInfo(String url) async {
    final ImageStream stream = NetworkImage(
      url,
    ).resolve(ImageConfiguration.empty);
    final Completer<ui.Image> completer = Completer();

    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        completer.complete(info.image);
        stream.removeListener(listener);
      },
      onError: (dynamic exception, StackTrace? stackTrace) {
        completer.completeError(exception);
      },
    );

    stream.addListener(listener);
    return completer.future;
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
          _updateCurrentFloorPlaces();
        });
      }
    } catch (e) {
      print('❌ Error loading places: $e');
    }
  }

  void _updateCurrentFloorPlaces() {
    if (currentFloorId == null) {
      setState(() => _currentFloorPlaces = []);
      return;
    }

    setState(() {
      _currentFloorPlaces =
          _allPlaces.where((p) {
            final hasValidCoords =
                p['Logo_X'] != null &&
                p['Logo_Y'] != null &&
                (double.tryParse(p['Logo_X'].toString()) ?? 0) > 0 &&
                (double.tryParse(p['Logo_Y'].toString()) ?? 0) > 0;

            final matchesFloor =
                p['Floor_ID']?.toString() == currentFloorId?.toString();

            return hasValidCoords && matchesFloor;
          }).toList();
    });
  }

  Future<void> _fetchFloors() async {
    try {
      final data = await _apiService.fetchFloors(
        widget.buildingId,
        lang: context.locale.languageCode,
      );

      if (mounted) {
        setState(() {
          floors = data;
          isLoading = false;

          if (floors.isEmpty) {
            errorMessage = 'ไม่พบข้อมูลชั้นในตึกนี้';
          } else {
            floors.sort(
              (a, b) => (int.tryParse(
                        _extractFloorNumber(a['Floor_Name'].toString()),
                      ) ??
                      0)
                  .compareTo(
                    int.tryParse(
                          _extractFloorNumber(b['Floor_Name'].toString()),
                        ) ??
                        0,
                  ),
            );
            _selectFloor(floors[0]);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoading = false;
          errorMessage = 'ไม่สามารถโหลดข้อมูลชั้นได้: $e';
        });
      }
    }
  }

  Future<void> _selectFloor(dynamic floor) async {
    if (!mounted) return;

    final mapImage = floor['Map_Image'];
    final fullMapUrl = _apiService.getValidUrl(mapImage);

    setState(() {
      currentFloorId = floor['Floor_ID'];
      currentMapUrl = fullMapUrl;
      actualImageWidth = null;
      actualImageHeight = null;

      _updateCurrentFloorPlaces();

      _transformationController.value = Matrix4.identity();
      _currentScale = 1.0;
    });

    try {
      final image = await _getImageInfo(fullMapUrl);
      if (mounted && currentMapUrl == fullMapUrl) {
        setState(() {
          actualImageWidth = image.width.toDouble();
          actualImageHeight = image.height.toDouble();
        });
        _centerMap();
      }
    } catch (e) {
      print('⚠️ ไม่สามารถดึงขนาดรูปได้: $e');
    }
  }

  Widget _buildShopMarker(dynamic place) {
    const markerSize = 42.0;
    final logoX = double.tryParse(place['Logo_X'].toString()) ?? 0;
    final logoY = double.tryParse(place['Logo_Y'].toString()) ?? 0;

    return Positioned(
      left: logoX - (markerSize / 2),
      top: logoY - (markerSize / 2),
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (context) => PlaceDetailScreen(
                    place: place,
                    buildingId: widget.buildingId,
                  ),
            ),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: markerSize,
              height: markerSize,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  _apiService.getValidUrl(place['Logo']),
                  fit: BoxFit.contain,
                  errorBuilder:
                      (c, e, s) => const Icon(
                        Icons.storefront_rounded,
                        color: Color(0xFF94A3B8),
                        size: 24,
                      ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 4),
                ],
              ),
              child: Text(
                place['Name_Place'] ?? '',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalFloorSelector() {
    if (floors.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children:
              floors.map<Widget>((floor) {
                bool isActive =
                    currentFloorId.toString() == floor['Floor_ID'].toString();
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: GestureDetector(
                    onTap: () => _selectFloor(floor),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            isActive
                                ? const Color(0xFF2563EB)
                                : const Color(0xFFF1F5F9),
                      ),
                      child: Text(
                        _extractFloorNumber(floor['Floor_Name'].toString()),
                        style: TextStyle(
                          color:
                              isActive ? Colors.white : const Color(0xFF64748B),
                          fontWeight:
                              isActive ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
        ),
      ),
    );
  }

  Widget _buildZoomSliderControl() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildZoomBtn(Icons.add_rounded, () => _setZoom(_currentScale + 0.4)),
          const Divider(height: 1, indent: 8, endIndent: 8),
          SizedBox(
            height: 110,
            child: RotatedBox(
              quarterTurns: 3,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 14,
                  ),
                  activeTrackColor: const Color(0xFF2563EB),
                  inactiveTrackColor: const Color(0xFFE2E8F0),
                  thumbColor: const Color(0xFF2563EB),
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
          const Divider(height: 1, indent: 8, endIndent: 8),
          _buildZoomBtn(
            Icons.remove_rounded,
            () => _setZoom(_currentScale - 0.4),
          ),
        ],
      ),
    );
  }

  Widget _buildZoomBtn(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: Icon(icon, size: 24, color: const Color(0xFF475569)),
        ),
      ),
    );
  }

  Future<void> _handleEmergency() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (c) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 15),
                Text(
                  'scanning_location'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    decoration: TextDecoration.none,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
    );

    bool foundLocation = false;
    int? startNodeId;

    try {
      final canScan = await WiFiScan.instance.canStartScan(
        askPermissions: true,
      );
      if (canScan == CanStartScan.yes) {
        await WiFiScan.instance.startScan();
        await Future.delayed(const Duration(seconds: 2));
        final results = await WiFiScan.instance.getScannedResults();
        if (results.isNotEmpty) {
          final loc = await _apiService.locateUser(results);
          if (loc != null && loc['found'] == true) {
            startNodeId = loc['router_id'];
            foundLocation = true;
          }
        }
      }
    } catch (e) {
      print("❌ Scan error: $e");
    }

    if (!mounted) return;
    Navigator.pop(context);

    if (foundLocation && startNodeId != null) {
      await _startEmergencyNavigation(startNodeId);
    } else {
      _showSearchableLocationDialog();
    }
  }

  void _showSearchableLocationDialog() {
    showDialog(
      context: context,
      builder: (context) {
        String searchText = "";
        List<dynamic> filteredPlaces = List.from(_allPlaces);
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.my_location_rounded,
                    color: Color(0xFF2563EB),
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'identify_location'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF1E293B),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'search_hint'.tr(),
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (value) {
                        setStateDialog(() {
                          searchText = value.toLowerCase();
                          filteredPlaces =
                              _allPlaces
                                  .where(
                                    (p) => p['Name_Place']
                                        .toString()
                                        .toLowerCase()
                                        .contains(searchText),
                                  )
                                  .toList();
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Container(
                        height: 300,
                        child:
                            filteredPlaces.isEmpty
                                ? Center(
                                  child: Text(
                                    'no_data'.tr(),
                                    style: const TextStyle(color: Colors.grey),
                                  ),
                                )
                                : ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: filteredPlaces.length,
                                  separatorBuilder:
                                      (c, i) => const Divider(
                                        height: 1,
                                        color: Color(0xFFF1F5F9),
                                      ),
                                  itemBuilder: (context, index) {
                                    final place = filteredPlaces[index];
                                    return ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        place['Name_Place'],
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${"floor".tr()} ${place['Floor_ID']}',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                      trailing: TextButton(
                                        child: Text(
                                          'escape_btn'.tr(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.redAccent,
                                          ),
                                        ),
                                        onPressed: () {
                                          Navigator.pop(context);
                                          _startEmergencyNavigation(
                                            place['Router_id'],
                                          );
                                        },
                                      ),
                                    );
                                  },
                                ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: Text(
                    'cancel'.tr(),
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _startEmergencyNavigation(int startId) async {
    final result = await _apiService.getEmergencyRoute(
      startId,
      lang: context.locale.languageCode,
    );
    if (!mounted) return;
    if (result['found'] == true) {
      final path = result['path'] as List;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (context) => RouteScreen(
                pathNodes: path,
                buildingId: widget.buildingId,
                isEmergency: true,
              ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'route_not_found'.tr())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const textColor = Color(0xFF1E293B);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          widget.buildingName,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: textColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body:
          isLoading
              ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF2563EB)),
              )
              : errorMessage != null
              ? _buildErrorState()
              : Stack(
                children: [
                  InteractiveViewer(
                    transformationController: _transformationController,
                    minScale: _minScale,
                    maxScale: _maxScale,
                    boundaryMargin: const EdgeInsets.all(1000),
                    constrained: false,
                    child: Center(
                      child: Stack(
                        children: [
                          if (currentMapUrl != null &&
                              actualImageWidth != null &&
                              actualImageHeight != null)
                            SizedBox(
                              width: actualImageWidth,
                              height: actualImageHeight,
                              child: Image.network(
                                currentMapUrl!,
                                fit: BoxFit.fill,
                                loadingBuilder:
                                    (c, child, progress) =>
                                        progress == null
                                            ? child
                                            : const Center(
                                              child:
                                                  CircularProgressIndicator(),
                                            ),
                              ),
                            ),
                          ..._currentFloorPlaces
                              .map((place) => _buildShopMarker(place))
                              .toList(),
                        ],
                      ),
                    ),
                  ),

                  // Floor Selector (Top Floating)
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: Center(child: _buildHorizontalFloorSelector()),
                  ),

                  // Zoom Controls (Right Floating)
                  Positioned(
                    top: 90,
                    right: 16,
                    child: _buildZoomSliderControl(),
                  ),

                  // Fire Exit Button (Bottom Right)
                  Positioned(
                    bottom: 110,
                    right: 20,
                    child: FloatingActionButton.extended(
                      heroTag: "emergency_fab",
                      onPressed: _handleEmergency,
                      backgroundColor: const Color(0xFFEF4444),
                      elevation: 6,
                      icon: const Icon(
                        Icons.directions_run_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      label: Text(
                        'fire_exit'.tr().toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),

                  // Find Route Button (Bottom Floating)
                  Positioned(
                    bottom: 36,
                    left: 40,
                    right: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2563EB).withOpacity(0.2),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ElevatedButton.icon(
                        onPressed:
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (c) => NavigateScreen(
                                      buildingId: widget.buildingId,
                                    ),
                              ),
                            ),
                        icon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF2563EB),
                        ),
                        label: Text(
                          'find_route'.tr(),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                            side: const BorderSide(
                              color: Color(0xFF2563EB),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.map_outlined, size: 80, color: Color(0xFFCBD5E1)),
            const SizedBox(height: 20),
            Text(
              errorMessage!,
              style: const TextStyle(fontSize: 16, color: Color(0xFF64748B)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  isLoading = true;
                  errorMessage = null;
                });
                _fetchFloors();
                _fetchAllPlaces();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'ลองใหม่อีกครั้ง',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
