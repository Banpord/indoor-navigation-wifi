import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../services/api_service.dart';
import 'home_screen.dart';
import 'settings/setting_screen.dart';

class BuildingSelectionScreen extends StatefulWidget {
  const BuildingSelectionScreen({super.key});

  @override
  State<BuildingSelectionScreen> createState() =>
      _BuildingSelectionScreenState();
}

class _BuildingSelectionScreenState extends State<BuildingSelectionScreen> {
  final ApiService _apiService = ApiService();

  // ตัวแปรสำหรับเก็บข้อมูลทั้งหมด และข้อมูลที่ผ่านการค้นหาแล้ว
  List<dynamic> allBuildings = [];
  List<dynamic> filteredBuildings = [];

  bool isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  // ✅ กำหนดสีธีมหลักเป็นสีฟ้า
  final Color primaryColor = const Color(0xFF2563EB);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fetchBuildings();
    });
  }

  Future<void> fetchBuildings() async {
    try {
      String currentLang = context.locale.languageCode;
      final result = await _apiService.fetchBuildings(lang: currentLang);

      if (mounted) {
        setState(() {
          allBuildings = result;
          filteredBuildings = result; // เริ่มต้นให้แสดงทั้งหมด
          isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Error fetching buildings: $e');
      if (mounted) {
        setState(() {
          isLoading = false;
          // ข้อมูลจำลอง (Mock Data)
          allBuildings = [
            {'Building_ID': 1, 'Building_Name': 'Future Park Rangsit'},
            {'Building_ID': 2, 'Building_Name': 'Faculty of Science'},
            {'Building_ID': 3, 'Building_Name': 'Building 10'},
            {'Building_ID': 4, 'Building_Name': 'Central World'},
            {'Building_ID': 5, 'Building_Name': 'Medical Center'},
            {'Building_ID': 6, 'Building_Name': 'Student Dormitory'},
          ];
          filteredBuildings = allBuildings;
        });
      }
    }
  }

  // ฟังก์ชันค้นหาและกรองข้อมูล
  void _runFilter(String enteredKeyword) {
    List<dynamic> results = [];
    if (enteredKeyword.isEmpty) {
      results = allBuildings;
    } else {
      results =
          allBuildings
              .where(
                (item) => item["Building_Name"]
                    .toString()
                    .toLowerCase()
                    .contains(enteredKeyword.toLowerCase()),
              )
              .toList();
    }

    setState(() {
      filteredBuildings = results;
    });
  }

  // ✅ ฟังก์ชันเลือกไอคอนและสีตาม "ชื่อสถานที่"
  Map<String, dynamic> _getBuildingStyle(String buildingName) {
    String lowerName = buildingName.toLowerCase();

    // 1. ห้างสรรพสินค้า / ตลาด (Shopping)
    if (lowerName.contains('future') ||
        lowerName.contains('central') ||
        lowerName.contains('mall') ||
        lowerName.contains('market') ||
        lowerName.contains('shop') ||
        lowerName.contains('ห้าง') ||
        lowerName.contains('ฟิวเจอร์') ||
        lowerName.contains('เซ็นทรัล') ||
        lowerName.contains('ตลาด')) {
      return {
        'bg': const Color(0xFFDCFCE7), // เขียวพาสเทล
        'iconColor': const Color(0xFF16A34A), // เขียวเข้ม
        'iconData': Icons.shopping_bag_rounded,
      };
    }
    // 2. สถานศึกษา / คณะ (Education)
    else if (lowerName.contains('faculty') ||
        lowerName.contains('college') ||
        lowerName.contains('school') ||
        lowerName.contains('university') ||
        lowerName.contains('science') ||
        lowerName.contains('engineer') ||
        lowerName.contains('คณะ') ||
        lowerName.contains('วิทยาลัย') ||
        lowerName.contains('โรงเรียน') ||
        lowerName.contains('มหาลัย')) {
      return {
        'bg': const Color(0xFFFEF3C7), // ส้ม/เหลืองพาสเทล
        'iconColor': const Color(0xFFD97706), // ส้มเข้ม
        'iconData': Icons.school_rounded, // รูปหมวกปริญญา หรือโรงเรียน
      };
    }
    // 3. หอพัก / ที่อยู่อาศัย (Dormitory / Residence)
    else if (lowerName.contains('dorm') ||
        lowerName.contains('residence') ||
        lowerName.contains('home') ||
        lowerName.contains('apartment') ||
        lowerName.contains('condo') ||
        lowerName.contains('หอ') ||
        lowerName.contains('พัก') ||
        lowerName.contains('คอนโด') ||
        lowerName.contains('บ้าน')) {
      return {
        'bg': const Color(0xFFE0F2FE), // ฟ้าพาสเทล
        'iconColor': const Color(0xFF0284C7), // ฟ้าเข้ม
        'iconData': Icons.bed_rounded, // รูปเตียง หรือ Icons.home_rounded
      };
    }
    // 4. สถานที่ราชการ / สำนักงาน (Government / Office)
    else if (lowerName.contains('office') ||
        lowerName.contains('government') ||
        lowerName.contains('admin') ||
        lowerName.contains('ministry') ||
        lowerName.contains('สำนักงาน') ||
        lowerName.contains('ราชการ') ||
        lowerName.contains('กระทรวง')) {
      return {
        'bg': const Color(0xFFF1F5F9), // เทาพาสเทล
        'iconColor': const Color(0xFF475569), // เทาเข้ม
        'iconData': Icons.account_balance_rounded, // รูปอาคารราชการ
      };
    }
    // 5. โรงพยาบาล / สาธารณสุข (Health)
    else if (lowerName.contains('hospital') ||
        lowerName.contains('clinic') ||
        lowerName.contains('medical') ||
        lowerName.contains('doctor') ||
        lowerName.contains('โรงพยาบาล') ||
        lowerName.contains('คลินิก') ||
        lowerName.contains('แพทย์')) {
      return {
        'bg': const Color(0xFFFEE2E2), // แดงพาสเทล
        'iconColor': const Color(0xFFDC2626), // แดงเข้ม
        'iconData': Icons.local_hospital_rounded,
      };
    }

    // Default: อาคารทั่วไป (General Building)
    return {
      'bg': const Color(0xFFF3E8FF), // ม่วงพาสเทล
      'iconColor': const Color(0xFF9333EA), // ม่วงเข้ม
      'iconData': Icons.business_rounded, // รูปตึก
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(
        0xFFF8FAFC,
      ), // พื้นหลังขาวนวลอมเทานิดๆ ให้ดูพรีเมียม
      body: Column(
        children: [
          // --- ส่วน Header พร้อมช่องค้นหา (ธีมสีฟ้า) ---
          Container(
            padding: const EdgeInsets.fromLTRB(24, 60, 24, 30),
            decoration: BoxDecoration(
              color: primaryColor, // ✅ ใช้สีฟ้าหลัก
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3), // เงาสีฟ้าบางๆ
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'select_location'.tr(), // "เลือกสถานที่"
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: Colors.white, // ✅ เปลี่ยนเป็นสีขาว
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Find your destination', // คำโปรยรอง
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(
                              0.8,
                            ), // ✅ ขาวโปร่งแสง
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(
                          0.15,
                        ), // ✅ พื้นหลังปุ่มใสๆ
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.settings_rounded),
                        color: Colors.white, // ✅ ไอคอนสีขาว
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const SettingScreen(),
                            ),
                          ).then((_) {
                            // โหลดข้อมูลใหม่เผื่อเปลี่ยนภาษา
                            if (mounted) fetchBuildings();
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // --- ช่องค้นหา (Search Bar) ---
                TextField(
                  controller: _searchController,
                  onChanged: (value) => _runFilter(value),
                  decoration: InputDecoration(
                    hintText: 'Search building...', // "ค้นหาตึก..."
                    hintStyle: TextStyle(color: Colors.grey[400]),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: primaryColor,
                    ), // ✅ ไอคอนค้นหาสีฟ้า
                    filled: true,
                    fillColor: Colors.white, // ✅ พื้นหลังช่องค้นหาสีขาว
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ],
            ),
          ),

          // --- ส่วนรายการ (List) ---
          Expanded(
            child:
                isLoading
                    ? Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    ) // ✅ Loading สีฟ้า
                    : filteredBuildings.isEmpty
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 64,
                            color: Colors.grey[300],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "ไม่พบข้อมูล",
                            style: TextStyle(color: Colors.grey[400]),
                          ),
                        ],
                      ),
                    )
                    : ListView.builder(
                      padding: const EdgeInsets.all(24),
                      physics: const BouncingScrollPhysics(),
                      itemCount: filteredBuildings.length,
                      itemBuilder: (context, index) {
                        final building = filteredBuildings[index];
                        // ส่งชื่อตึกไปเช็คเพื่อเลือกไอคอน
                        final style = _getBuildingStyle(
                          building['Building_Name'] ?? '',
                        );

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.grey.shade100),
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
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => HomeScreen(
                                          buildingId:
                                              building['Building_ID'] ?? 0,
                                        ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    // ไอคอนพร้อมพื้นหลังสีพาสเทล
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: style['bg'],
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        style['iconData'], // ใช้ไอคอนที่เลือกมา
                                        color:
                                            style['iconColor'], // ใช้สีที่เลือกมา
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            building['Building_Name'] ?? '',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF1E293B),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Tap to navigate', // ข้อความรอง
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[400],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 16,
                                      color: Colors.grey[300],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}
