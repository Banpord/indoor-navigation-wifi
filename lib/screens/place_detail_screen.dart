import 'dart:convert';
import 'dart:ui'; // ✅ นำเข้า dart:ui สำหรับทำเอฟเฟกต์ฉากหลังเบลอ (Blur)
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'navigate_screen.dart';
import '../services/api_service.dart';

class PlaceDetailScreen extends StatelessWidget {
  final Map<String, dynamic> place;
  final int buildingId;
  final ApiService _apiService = ApiService();

  PlaceDetailScreen({super.key, required this.place, required this.buildingId});

  String _getValidImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
    return '${_apiService.baseUrl}/$cleanPath';
  }

  // ✅ ฟังก์ชันช่วยดึงชื่อชั้น
  String _getFloorDisplay() {
    if (place['Floor_Name_Localized'] != null) {
      return place['Floor_Name_Localized'];
    }
    if (place['Floor_Name'] != null) return place['Floor_Name'];
    if (place['Floor_ID'] != null) {
      return '${"floor".tr()} ${place['Floor_ID']}';
    }
    if (place['Floor'] != null) return '${"floor".tr()} ${place['Floor']}';
    return '-';
  }

  // ✅ ฟังก์ชันแสดงรูปภาพเต็มจอ (Full Screen Image Viewer) พร้อมฉากหลังเบลอ
  void _showFullScreenImage(BuildContext context, String imageUrl) {
    showGeneralDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.4), // สีพื้นหลังจางๆ
      barrierDismissible: true,
      barrierLabel: "Close",
      transitionDuration: const Duration(
        milliseconds: 300,
      ), // ความเร็วตอนเด้งขึ้น
      pageBuilder: (context, animation, secondaryAnimation) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              // 1. ฉากหลังเบลอ (Blur Effect)
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 15,
                    sigmaY: 15,
                  ), // ระดับความเบลอ
                  child: Container(color: Colors.black.withOpacity(0.3)),
                ),
              ),

              // 2. ตัวรูปภาพที่สามารถใช้นิ้วซูมและเลื่อนได้
              Center(
                child: InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.5,
                  maxScale: 4.0, // ซูมได้สูงสุด 4 เท่า
                  child: Image.network(
                    imageUrl,
                    headers: const {'ngrok-skip-browser-warning': 'true'},
                    fit: BoxFit.contain,
                  ),
                ),
              ),

              // 3. ปุ่มปิด (กากบาท) มุมขวาบน
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                right: 20,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      // แอนิเมชันตอนซูมขึ้นมา
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutExpo),
            ),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String name = place['Name_Place'] ?? 'shop_name'.tr();
    final String detail = place['Description'] ?? 'no_description'.tr();
    final String openTime = place['Opening_hours'] ?? '10:00 - 22:00';

    // ระบบจัดการโปรโมชั่น (รองรับ JSON หลายรายการ และ Text เก่า)
    List<Map<String, dynamic>> promoList = [];
    final String rawPromo = place['Promotion']?.toString() ?? '';
    final String legacyPromoImg = place['Promotion_Image']?.toString() ?? '';

    if (rawPromo.isNotEmpty && rawPromo != '-') {
      try {
        final decoded = json.decode(rawPromo);
        if (decoded is List) {
          promoList = List<Map<String, dynamic>>.from(decoded);
        } else {
          promoList = [
            {'text': rawPromo, 'image': legacyPromoImg},
          ];
        }
      } catch (e) {
        promoList = [
          {'text': rawPromo, 'image': legacyPromoImg},
        ];
      }
    } else if (legacyPromoImg.isNotEmpty) {
      promoList = [
        {'text': '', 'image': legacyPromoImg},
      ];
    }

    // กรองเอาอันที่ว่างเปล่าจริงๆ ออกไป
    promoList.removeWhere(
      (p) =>
          (p['text'] == null || p['text'].toString().trim().isEmpty) &&
          (p['image'] == null || p['image'].toString().trim().isEmpty),
    );

    final String floorDisplay = _getFloorDisplay();
    String? storefront = place['Storefront_image'];
    String? logo = place['Logo'];
    final String rawImage = storefront ?? logo ?? '';
    final String imageUrl = _getValidImageUrl(rawImage);

    // 🔑 Header ทะลวงบล็อกของ Ngrok สำหรับการโหลดรูป
    final imageHeaders = const {'ngrok-skip-browser-warning': 'true'};

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250.0,
            pinned: true,
            backgroundColor: Colors.deepOrange,
            iconTheme: const IconThemeData(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 2)],
                ),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  imageUrl.isNotEmpty
                      ? GestureDetector(
                        // ✅ ทำให้รูปหน้าปกร้านค้ากดซูมดูได้ด้วยเหมือนกัน
                        onTap: () => _showFullScreenImage(context, imageUrl),
                        child: Image.network(
                          imageUrl,
                          headers: imageHeaders,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (c, e, s) => Container(
                                color: Colors.grey[300],
                                child: const Icon(Icons.broken_image, size: 80),
                              ),
                        ),
                      )
                      : Container(
                        color: Colors.grey[300],
                        child: const Icon(Icons.store, size: 80),
                      ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black54],
                        stops: [0.6, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 20.0, bottom: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- ส่วนข้อมูลร้านค้า ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.deepOrange,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.layers,
                                size: 16,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                floorDisplay,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            const Icon(
                              Icons.access_time,
                              size: 18,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              openTime,
                              style: const TextStyle(
                                color: Colors.grey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.0),
                    child: Divider(),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Text(
                      "shop_details".tr(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                        height: 1.6,
                      ),
                      softWrap: true,
                    ),
                  ),

                  // ✅ แสดงรายการโปรโมชั่นแบบเลื่อนซ้ายขวา
                  if (promoList.isNotEmpty) ...[
                    const SizedBox(height: 30),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.local_offer_rounded,
                            color: Colors.deepOrange,
                            size: 26,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            "promotion".tr(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Colors.deepOrange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 15),

                    SizedBox(
                      height: 320,
                      child: PageView.builder(
                        controller: PageController(viewportFraction: 0.88),
                        physics: const BouncingScrollPhysics(),
                        itemCount: promoList.length,
                        itemBuilder: (context, index) {
                          final promo = promoList[index];
                          final String text = promo['text']?.toString() ?? '';
                          final String imgPath =
                              promo['image']?.toString() ?? '';
                          final String fullImgUrl = _getValidImageUrl(imgPath);

                          return Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.orange.shade200),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.orange.withOpacity(0.15),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // โชว์รูป (ถ้ามี)
                                if (fullImgUrl.isNotEmpty)
                                  Expanded(
                                    flex: 3,
                                    child: GestureDetector(
                                      // ✅ กดที่รูปแล้วแสดงหน้าจอซูมรูปแบบมี Blur
                                      onTap:
                                          () => _showFullScreenImage(
                                            context,
                                            fullImgUrl,
                                          ),
                                      child: ClipRRect(
                                        borderRadius:
                                            text.isNotEmpty
                                                ? const BorderRadius.vertical(
                                                  top: Radius.circular(16),
                                                )
                                                : BorderRadius.circular(16),
                                        child: Container(
                                          width: double.infinity,
                                          color: Colors.white,
                                          child: Image.network(
                                            fullImgUrl,
                                            headers: imageHeaders,
                                            fit: BoxFit.contain,
                                            errorBuilder:
                                                (c, e, s) =>
                                                    const SizedBox.shrink(),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                // โชว์ข้อความรายละเอียด (ถ้ามี)
                                if (text.isNotEmpty)
                                  Expanded(
                                    flex: 1,
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: SingleChildScrollView(
                                        physics: const BouncingScrollPhysics(),
                                        child: Text(
                                          text,
                                          style: TextStyle(
                                            color: Colors.orange[900],
                                            fontSize: 15,
                                            height: 1.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 40),
                  ] else ...[
                    const SizedBox(height: 80),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 10,
              offset: Offset(0, -5),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          onPressed: () {
            var rawId = place['Router_id'] ?? place['router_id'];
            int? targetId = int.tryParse(rawId.toString());

            if (targetId != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (context) => NavigateScreen(
                        targetNodeId: targetId,
                        buildingId: buildingId,
                      ),
                ),
              );
            } else {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('no_location_data'.tr())));
            }
          },
          icon: const Icon(Icons.navigation, color: Colors.white),
          label: Text(
            "navigate_here".tr(),
            style: const TextStyle(
              fontSize: 18,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blueAccent,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }
}
