import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'places_screen.dart';
import '../services/api_service.dart';
import '../utils/icon_helper.dart';

class CategoryScreen extends StatefulWidget {
  final int buildingId;
  const CategoryScreen({super.key, required this.buildingId});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  final ApiService _apiService = ApiService();
  List<dynamic> allCategories = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fetchCategories();
    });
  }

  Future<void> fetchCategories() async {
    try {
      final result = await _apiService.getCategories(
        buildingId: widget.buildingId,
        lang: context.locale.languageCode,
      );

      if (mounted) {
        setState(() {
          allCategories = result;
          isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching categories: $e');
      if (mounted) {
        setState(() {
          isLoading = false;
          // ข้อมูลจำลองสำหรับแสดง UI กรณีเกิดข้อผิดพลาดจาก API
          allCategories = [
            {'Category_Name': 'ร้านอาหาร', 'Icon_Name': 'restaurant'},
            {'Category_Name': 'ไอทีและแกดเจ็ต', 'Icon_Name': 'computer'},
            {'Category_Name': 'ธนาคาร', 'Icon_Name': 'account_balance'},
            {'Category_Name': 'แฟชั่น', 'Icon_Name': 'checkroom'},
            {'Category_Name': 'โรงภาพยนตร์', 'Icon_Name': 'movie'},
            {'Category_Name': 'ห้องน้ำ', 'Icon_Name': 'wc'},
          ];
        });
      }
    }
  }

  // ชุดสีพาสเทลสำหรับไอคอนหมวดหมู่เพื่อให้ดูคลีนและสบายตา
  Map<String, Color> _getCategoryColors(int index) {
    const List<Color> bgColors = [
      Color(0xFFE0F2FE), // Blue
      Color(0xFFDCFCE7), // Green
      Color(0xFFFEF3C7), // Amber
      Color(0xFFF3E8FF), // Purple
      Color(0xFFFEE2E2), // Red
      Color(0xFFE0F7FA), // Cyan
    ];
    const List<Color> iconColors = [
      Color(0xFF0284C7),
      Color(0xFF16A34A),
      Color(0xFFD97706),
      Color(0xFF9333EA),
      Color(0xFFDC2626),
      Color(0xFF0891B2),
    ];
    return {
      'bg': bgColors[index % bgColors.length],
      'icon': iconColors[index % iconColors.length],
    };
  }

  @override
  Widget build(BuildContext context) {
    const textColor = Color(0xFF1E293B);
    const primaryColor = Color(0xFFF0AB2C);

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
          'place_categories'.tr(), // ดึงจาก "หมวดหมู่สถานที่" ใน json
          style: const TextStyle(
            color: textColor,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: Column(
        children: [
          // --- Header Section ---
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
            child: Text(
              'explore_by_category'
                  .tr(), // ดึงจาก "Explore by category" ใน json
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
                letterSpacing: 0.3,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          // --- รายการหมวดหมู่ (Grid 2 คอลัมน์ กดง่าย คลีน) ---
          Expanded(
            child:
                isLoading
                    ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                    : allCategories.isEmpty
                    ? _buildEmptyState()
                    : GridView.builder(
                      padding: const EdgeInsets.all(24),
                      physics: const BouncingScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 1.1,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                          ),
                      itemCount: allCategories.length,
                      itemBuilder: (context, index) {
                        final cat = allCategories[index];
                        final style = _getCategoryColors(index);

                        return _buildCategoryCard(cat, style);
                      },
                    ),
          ),
        ],
      ),
    );
  }

  // Widget สำหรับบัตรหมวดหมู่
  Widget _buildCategoryCard(dynamic cat, Map<String, Color> style) {
    return Container(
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
                    (context) => PlacesScreen(
                      buildingId: widget.buildingId,
                      categoryName: cat['Category_Name'],
                    ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // วงกลมไอคอนสีพาสเทล
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: style['bg'],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    getIconFromName(cat['Icon_Name'] ?? ''),
                    color: style['icon'],
                    size: 28,
                  ),
                ),
                const SizedBox(height: 12),
                // ชื่อหมวดหมู่
                Text(
                  cat['Category_Name'] ?? 'category_default'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Widget แสดงผลเมื่อไม่พบหมวดหมู่
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.category_outlined, size: 70, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            'no_categories_found'
                .tr(), // ดึงจาก "ไม่พบหมวดหมู่ในตึกนี้" ใน json
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
