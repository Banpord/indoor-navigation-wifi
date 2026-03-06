import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'place_detail_screen.dart';
import '../services/api_service.dart';

class PlacesScreen extends StatefulWidget {
  final String categoryName;
  final int buildingId;

  const PlacesScreen({
    super.key,
    this.categoryName = 'สถานที่ทั้งหมด',
    required this.buildingId,
  });

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  final ApiService _apiService = ApiService();
  List<dynamic> allPlaces = [];
  List<dynamic> filteredPlaces = [];
  List<String> floors = ['All'];
  String selectedFloor = 'All';
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fetchPlaces();
    });
  }

  Future<void> fetchPlaces() async {
    try {
      final result = await _apiService.getAllPlaces(
        buildingId: widget.buildingId,
        lang: context.locale.languageCode,
      );

      // 1. กรองตามหมวดหมู่
      List<dynamic> initialFiltered = result;
      bool isShowAll =
          widget.categoryName == 'สถานที่ทั้งหมด' ||
          widget.categoryName == 'All Places';

      if (!isShowAll) {
        initialFiltered =
            result.where((place) {
              String catName = place['Category_Name'] ?? '';
              return catName == widget.categoryName;
            }).toList();
      }

      // 2. ดึงรายชื่อชั้นแบบ Dynamic
      Set<String> floorSet = {'All'};
      for (var place in initialFiltered) {
        String floor = _getFloorName(place);
        if (floor != '-') {
          floorSet.add(floor);
        }
      }

      List<String> sortedFloors = floorSet.toList();
      sortedFloors.sort((a, b) {
        if (a == 'All') return -1;
        if (b == 'All') return 1;
        return a.compareTo(b);
      });

      if (mounted) {
        setState(() {
          allPlaces = initialFiltered;
          filteredPlaces = initialFiltered;
          floors = sortedFloors;
          if (!floors.contains(selectedFloor)) {
            selectedFloor = 'All';
          }
          isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Error fetching places: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _filterByFloor(String floor) {
    setState(() {
      selectedFloor = floor;
      if (floor == 'All') {
        filteredPlaces = allPlaces;
      } else {
        filteredPlaces =
            allPlaces.where((place) {
              return _getFloorName(place) == floor;
            }).toList();
      }
    });
  }

  String _getValidImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
    return '${_apiService.baseUrl}/$cleanPath';
  }

  String _getFloorName(Map<String, dynamic> place) {
    if (place['Floor_Name_Localized'] != null)
      return place['Floor_Name_Localized'].toString();
    if (place['Floor_Name'] != null) return place['Floor_Name'].toString();
    if (place['Floor_ID'] != null)
      return '${"floor".tr()} ${place['Floor_ID']}';
    if (place['Floor'] != null) return '${"floor".tr()} ${place['Floor']}';
    return '-';
  }

  @override
  Widget build(BuildContext context) {
    const textColor = Color(0xFF1E293B);
    const subtitleColor = Color(0xFF64748B);
    const accentColor = Color(0xFF2563EB); // สีน้ำเงินหลัก

    String displayTitle = widget.categoryName;
    if (widget.categoryName == 'สถานที่ทั้งหมด' ||
        widget.categoryName == 'All Places') {
      displayTitle = 'menu_all_places'.tr();
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: textColor,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          displayTitle,
          style: const TextStyle(
            color: textColor,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: Column(
        children: [
          // --- Header & Floor Filter ---
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 25),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 15,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isLoading && floors.length > 1) ...[
                  Text(
                    'select_floor'.tr(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: subtitleColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Dropdown แบบคลีนๆ
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedFloor,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.unfold_more_rounded,
                          color: subtitleColor,
                        ),
                        items:
                            floors.map((String value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(
                                  value == 'All' ? 'all_floors'.tr() : value,
                                  style: const TextStyle(
                                    color: textColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            }).toList(),
                        onChanged: (val) {
                          if (val != null) _filterByFloor(val);
                        },
                      ),
                    ),
                  ),
                ] else ...[
                  Center(
                    child: Text(
                      'list_of_available_places'
                          .tr(), // "รายชื่อสถานที่ที่มีให้บริการ"
                      style: const TextStyle(
                        fontSize: 14,
                        color: subtitleColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // --- Places List ---
          Expanded(
            child:
                isLoading
                    ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFFF0AB2C),
                      ),
                    )
                    : filteredPlaces.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      physics: const BouncingScrollPhysics(),
                      itemCount: filteredPlaces.length,
                      itemBuilder: (context, index) {
                        final place = filteredPlaces[index];
                        return _buildPlaceCard(place, accentColor);
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceCard(dynamic place, Color accentColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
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
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Logo Image
                Container(
                  width: 65,
                  height: 65,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFF1F5F9)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      _getValidImageUrl(place['Logo']),
                      fit: BoxFit.contain,
                      errorBuilder:
                          (c, e, s) => const Icon(
                            Icons.storefront_rounded,
                            color: Color(0xFFCBD5E1),
                          ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place['Name_Place'] ?? 'no_name'.tr(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      // Floor Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _getFloorName(place),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Color(0xFFCBD5E1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded, size: 70, color: Colors.grey[200]),
          const SizedBox(height: 16),
          Text(
            'no_data'.tr(),
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
