import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:easy_localization/easy_localization.dart';
import 'navigate_screen.dart';
import 'maps_screen.dart';
import 'places_screen.dart';
import 'category_screen.dart';
import 'search_delegate.dart';
import 'place_detail_screen.dart';
import '../services/api_service.dart';
import 'settings/setting_screen.dart';
import 'all_promotions_screen.dart';
import 'route_screen.dart';
import 'activities_screen.dart'; // ✅ นำเข้าหน้ากิจกรรมเพื่อใช้สำหรับการกดปุ่ม

class HomeScreen extends StatefulWidget {
  final int buildingId;
  const HomeScreen({super.key, required this.buildingId});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();

  List<dynamic> allPlacesForSearch = [];
  List<Map<String, dynamic>> realPromotions = [];

  bool isLoadingPromos = true;
  bool isFetchingBuilding = true;

  String buildingName = '';

  // ✅ ตัวแปรสำหรับระบบแจ้งเตือนกิจกรรมใหม่
  int newActivitiesCount = 0;
  int _lastSeenActivitiesCount = 0; // ✅ เพิ่มตัวแปรจำจำนวนที่เคยดูไปแล้ว
  int _totalActivities = 0; // ✅ เพิ่มตัวแปรเก็บจำนวนกิจกรรมทั้งหมด
  late AnimationController _badgeAnimationController;
  late Animation<double> _badgeScaleAnimation;

  final List<Map<String, dynamic>> newsItems = [
    {
      'title': 'งดใช้ห้องแล็บ 3',
      'subtitle': 'ปรับปรุงระบบไฟ',
      'color': const Color(0xFF64748B),
      'icon': Icons.science_rounded,
    },
    {
      'title': 'ตารางสอบออกแล้ว',
      'subtitle': 'เช็คได้ที่บอร์ดคณะ',
      'color': const Color(0xFF6366F1),
      'icon': Icons.assignment_rounded,
    },
    {
      'title': 'กิจกรรม Open House',
      'subtitle': 'เสาร์นี้ที่ลานเกียร์',
      'color': const Color(0xFFEF4444),
      'icon': Icons.event_available_rounded,
    },
  ];

  @override
  void initState() {
    super.initState();

    // ✅ ตั้งค่า Animation สำหรับ Badge ตัวเลขแจ้งเตือน (กระพริบดุ๊กดิ๊ก)
    _badgeAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    )..repeat(reverse: true);

    _badgeScaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(
        parent: _badgeAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAllData();
      _checkNewActivities(); // ✅ เรียกฟังก์ชันเช็คกิจกรรมใหม่
    });
  }

  @override
  void dispose() {
    _badgeAnimationController.dispose();
    super.dispose();
  }

  void _loadAllData() {
    _fetchBuildingInfo();
    _fetchAllPlacesAndPromotions();
  }

  // ✅ ฟังก์ชันเช็คกิจกรรมจาก API เพื่อแสดงเป็นตัวเลขแจ้งเตือนแบบฉลาดขึ้น
  Future<void> _checkNewActivities() async {
    try {
      final activities = await _apiService.getActivities(
        buildingId: widget.buildingId,
        lang: context.locale.languageCode,
      );
      if (mounted) {
        setState(() {
          _totalActivities = activities.length;
          // ถ้ายอดรวมใหม่ มากกว่า ยอดที่เคยดู ให้เอามาลบกันเพื่อหา "จำนวนรายการใหม่"
          if (_totalActivities > _lastSeenActivitiesCount) {
            newActivitiesCount = _totalActivities - _lastSeenActivitiesCount;
          } else {
            newActivitiesCount = 0; // ถ้าไม่มากกว่าแสดงว่าไม่มีของใหม่
          }
        });
      }
    } catch (e) {
      print('Error checking new activities: $e');
    }
  }

  List<Map<String, dynamic>> _getDynamicNewsItems(bool isEn) {
    return [
      {
        'title': isEn ? 'Lab 3 Closed' : 'งดใช้ห้องแล็บ 3',
        'subtitle': isEn ? 'Electrical maintenance' : 'ปรับปรุงระบบไฟ',
        'color': const Color(0xFF64748B),
        'icon': Icons.science_rounded,
      },
      {
        'title': isEn ? 'Exam Schedule' : 'ตารางสอบออกแล้ว',
        'subtitle': isEn ? 'Check at the faculty board' : 'เช็คได้ที่บอร์ดคณะ',
        'color': const Color(0xFF6366F1),
        'icon': Icons.assignment_rounded,
      },
      {
        'title': isEn ? 'Open House Event' : 'กิจกรรม Open House',
        'subtitle':
            isEn ? 'This Saturday at the gear yard' : 'เสาร์นี้ที่ลานเกียร์',
        'color': const Color(0xFFEF4444),
        'icon': Icons.event_available_rounded,
      },
    ];
  }

  Future<void> _fetchBuildingInfo() async {
    if (mounted) setState(() => isFetchingBuilding = true);

    try {
      final buildings = await _apiService.fetchBuildings(
        lang: context.locale.languageCode,
      );

      final currentBuilding = buildings.firstWhere(
        (b) => b['Building_ID']?.toString() == widget.buildingId.toString(),
        orElse: () => null,
      );

      if (currentBuilding != null && mounted) {
        setState(() {
          buildingName = currentBuilding['Building_Name'] ?? '';
          isFetchingBuilding = false;
        });
      } else {
        if (mounted) setState(() => isFetchingBuilding = false);
      }
    } catch (e) {
      print('Error fetching building info: $e');
      if (mounted) setState(() => isFetchingBuilding = false);
    }
  }

  String t(String key, String fallback) {
    String translated = key.tr();
    return translated == key ? fallback : translated;
  }

  String _getValidImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
    return '${_apiService.baseUrl}/$cleanPath';
  }

  Future<void> _fetchAllPlacesAndPromotions() async {
    if (mounted) setState(() => isLoadingPromos = true);

    try {
      final places = await _apiService.getAllPlaces(
        buildingId: widget.buildingId,
        lang: context.locale.languageCode,
      );

      final placesTH = await _apiService.getAllPlaces(
        buildingId: widget.buildingId,
        lang: 'th',
      );

      List<Map<String, dynamic>> tempPromos = [];

      for (var place in places) {
        final fallbackPlace = placesTH.firstWhere(
          (p) => p['Place_ID'] == place['Place_ID'],
          orElse: () => place,
        );

        String rawPromo = place['Promotion']?.toString() ?? '';
        String legacyPromoImg = place['Promotion_Image']?.toString() ?? '';

        if (!rawPromo.trim().startsWith('[')) {
          String fallbackPromo = fallbackPlace['Promotion']?.toString() ?? '';
          if (fallbackPromo.trim().startsWith('[')) {
            rawPromo = fallbackPromo;
          }
        }

        if (legacyPromoImg.isEmpty) {
          legacyPromoImg = fallbackPlace['Promotion_Image']?.toString() ?? '';
        }

        List<Map<String, dynamic>> parsedPromos = [];

        if (rawPromo.isNotEmpty && rawPromo != '-') {
          try {
            final decoded = json.decode(rawPromo);
            if (decoded is List) {
              parsedPromos = List<Map<String, dynamic>>.from(decoded);
            } else {
              parsedPromos = [
                {'text': rawPromo, 'image': legacyPromoImg},
              ];
            }
          } catch (e) {
            parsedPromos = [
              {'text': rawPromo, 'image': legacyPromoImg},
            ];
          }
        } else if (legacyPromoImg.isNotEmpty) {
          parsedPromos = [
            {'text': '', 'image': legacyPromoImg},
          ];
        }

        for (var p in parsedPromos) {
          if ((p['text'] != null && p['text'].toString().trim().isNotEmpty) ||
              (p['image'] != null && p['image'].toString().trim().isNotEmpty)) {
            tempPromos.add({
              'place': place,
              'title': place['Name_Place'] ?? t('promotion', 'โปรโมชั่น'),
              'subtitle': p['text']?.toString() ?? '',
              'image': p['image']?.toString() ?? '',
              'color': const Color(0xFF2563EB),
              'icon': Icons.local_offer_rounded,
            });
          }
        }
      }

      if (mounted) {
        setState(() {
          allPlacesForSearch = places;
          realPromotions = tempPromos.reversed.toList();
          isLoadingPromos = false;
        });
      }
    } catch (e) {
      print('Error fetching search data: $e');
      if (mounted) setState(() => isLoadingPromos = false);
    }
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
                  t('scanning_location', 'กำลังค้นหาตำแหน่ง...'),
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
      var status = await Permission.location.request();
      if (status.isGranted) {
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
        SnackBar(content: Text(t('route_not_found', 'ไม่พบเส้นทางหนีไฟ'))),
      );
    }
  }

  void _showSearchableLocationDialog() {
    showDialog(
      context: context,
      builder: (context) {
        String searchText = "";
        List<dynamic> filteredPlaces = List.from(allPlacesForSearch);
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
                      t('identify_location', 'ระบุตำแหน่งของคุณ'),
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
                        hintText: t('search_hint', 'ค้นหาสถานที่...'),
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
                              allPlacesForSearch
                                  .where(
                                    (p) => (p['Name_Place']
                                                ?.toString()
                                                .toLowerCase() ??
                                            '')
                                        .contains(searchText),
                                  )
                                  .toList();
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: SizedBox(
                        height: 300,
                        child:
                            filteredPlaces.isEmpty
                                ? Center(
                                  child: Text(
                                    t('no_data', 'ไม่พบข้อมูล'),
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
                                        place['Name_Place'] ?? '',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${t('floor', 'ชั้น')} ${place['Floor_ID']}',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                      trailing: TextButton(
                                        child: Text(
                                          t('escape_btn', 'หนีไฟ!'),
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
                    t('cancel', 'ยกเลิก'),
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

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2563EB);
    const textColor = Color(0xFF1E293B);

    bool isFaculty = widget.buildingId == 2;
    bool isEn = context.locale.languageCode == 'en';

    String sectionTitle =
        isFaculty
            ? t('news_and_announcements', 'ข่าวสารและประกาศ')
            : t('recommended_promotions', 'โปรโมชั่นแนะนำ');

    List<Map<String, dynamic>> allItems =
        isFaculty ? _getDynamicNewsItems(isEn) : realPromotions;

    List<Map<String, dynamic>> displayItems = allItems.take(5).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          Container(
            height: 200,
            decoration: const BoxDecoration(
              color: primaryColor,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(40),
                bottomRight: Radius.circular(40),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            isFetchingBuilding
                                ? const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 4.0),
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 3,
                                    ),
                                  ),
                                )
                                : Text(
                                  buildingName.isNotEmpty
                                      ? buildingName
                                      : t('building_default', 'อาคาร'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap:
                            () => showSearch(
                              context: context,
                              delegate: PlaceSearchDelegate(
                                allPlacesForSearch,
                                widget.buildingId,
                              ),
                            ),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.search_rounded,
                            color: primaryColor,
                            size: 26,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 15),
                          child: Text(
                            t('main_menu', 'เมนูหลัก'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color.fromARGB(255, 255, 255, 255),
                            ),
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            childAspectRatio: 1.2,
                            children: [
                              _buildCleanMenuCard(
                                t('menu_map', 'แผนที่อาคาร'),
                                Icons.map_outlined,
                                const Color(0xFF3B82F6),
                                () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (c) => MapsScreen(
                                            buildingId: widget.buildingId,
                                            buildingName: buildingName,
                                          ),
                                    ),
                                  );
                                },
                              ),
                              _buildCleanMenuCard(
                                t('menu_route', 'ค้นหาเส้นทาง'),
                                Icons.alt_route_rounded,
                                const Color(0xFF10B981),
                                () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (c) => NavigateScreen(
                                            buildingId: widget.buildingId,
                                          ),
                                    ),
                                  );
                                },
                              ),
                              _buildCleanMenuCard(
                                t('menu_category', 'หมวดหมู่'),
                                Icons.grid_view_rounded,
                                const Color.fromARGB(255, 235, 162, 37),
                                () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (c) => CategoryScreen(
                                            buildingId: widget.buildingId,
                                          ),
                                    ),
                                  );
                                },
                              ),
                              _buildCleanMenuCard(
                                t('menu_all_places', 'สถานที่ทั้งหมด'),
                                Icons.storefront_rounded,
                                const Color(0xFF8B5CF6),
                                () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (c) => PlacesScreen(
                                            buildingId: widget.buildingId,
                                          ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 30),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                sectionTitle,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => AllPromotionsScreen(
                                            buildingId: widget.buildingId,
                                            isFaculty: isFaculty,
                                            items: allItems,
                                          ),
                                    ),
                                  );
                                },
                                child: Text(
                                  isFaculty
                                      ? t('see_all_news', 'ดูประกาศทั้งหมด')
                                      : t('see_all', 'ดูทั้งหมด'),
                                  style: const TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        if (isLoadingPromos)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20.0),
                              child: CircularProgressIndicator(
                                color: primaryColor,
                              ),
                            ),
                          )
                        else if (displayItems.isEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20.0),
                              child: Text(
                                t(
                                  'no_promotions_yet',
                                  'ยังไม่มีโปรโมชั่นในขณะนี้',
                                ),
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          )
                        else
                          SizedBox(
                            height: 160,
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: displayItems.length,
                              itemBuilder: (context, index) {
                                return _buildInfoCard(
                                  displayItems[index],
                                  isFaculty,
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.only(
                bottom:
                    MediaQuery.of(context).padding.bottom > 0
                        ? MediaQuery.of(context).padding.bottom
                        : 16,
                top: 12,
              ),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 20,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _buildMinimalNavTab(
                    t('fire_exit', 'ทางหนีไฟ'),
                    Icons.directions_run_rounded,
                    Colors.white,
                    _handleEmergency,
                  ),
                  _buildMinimalNavTab(
                    t('switch_building', 'เปลี่ยนตึก'),
                    Icons.domain_rounded,
                    Colors.white,
                    () => Navigator.pop(context),
                  ),
                  // ✅ ปุ่มกิจกรรม พร้อม Badge แจ้งเตือนกระพริบ
                  _buildNavTabWithBadge(
                    t('activities', 'กิจกรรม'),
                    Icons.celebration_rounded,
                    Colors.white,
                    newActivitiesCount,
                    () {
                      // พอกดเข้าไปดูแล้ว รีเซ็ตตัวเลขเป็น 0 และอัปเดตยอดการมองเห็น
                      setState(() {
                        newActivitiesCount = 0;
                        _lastSeenActivitiesCount =
                            _totalActivities; // ✅ จดจำยอดล่าสุดที่ดูไปแล้ว
                      });
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (c) => ActivitiesScreen(
                                buildingId: widget.buildingId,
                              ),
                        ),
                      ).then((_) {
                        // กลับมาเช็คอีกรอบ เผื่อระหว่างที่อยู่ในหน้านั้นมีเด้งมาใหม่
                        _checkNewActivities();
                      });
                    },
                  ),
                  _buildMinimalNavTab(
                    t('settings', 'ตั้งค่า'),
                    Icons.settings_rounded,
                    Colors.white,
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (c) => const SettingScreen(),
                        ),
                      ).then((_) async {
                        await Future.delayed(const Duration(milliseconds: 100));
                        if (mounted) {
                          setState(() {});
                          _loadAllData();
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(Map<String, dynamic> data, bool isFaculty) {
    final String title = data['title'] ?? '';
    final String subtitle = data['subtitle'] ?? '';
    final Color color = data['color'] ?? const Color(0xFF2563EB);
    final IconData icon = data['icon'] ?? Icons.local_offer_rounded;

    final String imgPath = data['image'] ?? '';
    final String fullImgUrl = _getValidImageUrl(imgPath);

    return GestureDetector(
      onTap: () {
        if (data['place'] != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (context) => PlaceDetailScreen(
                    place: data['place'],
                    buildingId: widget.buildingId,
                  ),
            ),
          );
        } else if (isFaculty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(t('opening_announcement', 'กำลังเปิดประกาศ...')),
            ),
          );
        }
      },
      child: Container(
        width: 280,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              if (fullImgUrl.isEmpty)
                Positioned(
                  right: -10,
                  bottom: -10,
                  child: Icon(icon, size: 80, color: color.withOpacity(0.15)),
                ),
              if (fullImgUrl.isNotEmpty)
                Positioned.fill(
                  child: Image.network(
                    fullImgUrl,
                    fit: BoxFit.cover,
                    headers: const {'ngrok-skip-browser-warning': 'true'},
                    errorBuilder: (c, e, s) => const SizedBox.shrink(),
                  ),
                ),
              if (fullImgUrl.isNotEmpty)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.8),
                        ],
                      ),
                    ),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color:
                            fullImgUrl.isNotEmpty
                                ? Colors.white
                                : const Color(0xFF1E293B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color:
                            fullImgUrl.isNotEmpty
                                ? Colors.white.withOpacity(0.9)
                                : const Color(0xFF475569),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isFaculty
                            ? t('read_details', 'อ่านรายละเอียด')
                            : t('view_details', 'ดูรายละเอียดเลย'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCleanMenuCard(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 32, color: color),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalNavTab(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ✅ Widget ใหม่สำหรับปุ่มที่มีการแจ้งเตือน (Badge)
  Widget _buildNavTabWithBadge(
    String label,
    IconData icon,
    Color color,
    int badgeCount,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, color: color, size: 28),
                if (badgeCount > 0)
                  Positioned(
                    right: -6,
                    top: -4,
                    child: ScaleTransition(
                      scale: _badgeScaleAnimation,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          badgeCount > 9 ? '9+' : badgeCount.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
