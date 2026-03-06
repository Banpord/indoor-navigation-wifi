import 'package:flutter/material.dart';
import 'place_detail_screen.dart';
import '../services/api_service.dart'; // ✅ Import ApiService เข้ามาใช้งาน

class AllPromotionsScreen extends StatelessWidget {
  final int buildingId;
  final bool isFaculty;
  final List<Map<String, dynamic>> items;

  // ✅ เอาคำว่า const ออก เพราะเรามีการเรียกใช้ ApiService() ภายในคลาส
  AllPromotionsScreen({
    super.key,
    required this.buildingId,
    required this.isFaculty,
    required this.items,
  });

  final ApiService _apiService = ApiService(); // ✅ เรียกใช้งาน ApiService

  // ✅ ฟังก์ชันสำหรับแปลงชื่อไฟล์รูป ให้เป็นลิงก์ URL เต็มรูปแบบ
  String _getValidImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
    return '${_apiService.baseUrl}/$cleanPath';
  }

  @override
  Widget build(BuildContext context) {
    const textColor = Color(0xFF1E293B);
    final String title =
        isFaculty ? 'ข่าวสารและประกาศทั้งหมด' : 'โปรโมชั่นแนะนำทั้งหมด';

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
          title,
          style: const TextStyle(
            color: textColor,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body:
          items.isEmpty
              ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.inbox_rounded,
                      size: 80,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'ยังไม่มีข้อมูลในขณะนี้',
                      style: TextStyle(color: Colors.grey[500], fontSize: 16),
                    ),
                  ],
                ),
              )
              : ListView.builder(
                padding: const EdgeInsets.all(20),
                physics: const BouncingScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final data = items[index];
                  final String titleText = data['title']?.toString() ?? '';
                  final String subtitleText =
                      data['subtitle']?.toString() ?? '';

                  // ✅ นำชื่อไฟล์รูปไปแปลงเป็น Full URL ก่อนใช้งาน
                  final String rawImgUrl = data['image']?.toString() ?? '';
                  final String imgUrl = _getValidImageUrl(rawImgUrl);

                  final Color color = data['color'] ?? const Color(0xFFF59E0B);
                  final IconData icon =
                      data['icon'] ?? Icons.local_offer_rounded;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Material(
                        color: Colors.white,
                        child: InkWell(
                          onTap: () {
                            if (data['place'] != null) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) => PlaceDetailScreen(
                                        place: data['place'],
                                        buildingId: buildingId,
                                      ),
                                ),
                              );
                            }
                          },
                          child:
                              imgUrl.isNotEmpty
                                  ? _buildImageCard(
                                    imgUrl,
                                    titleText,
                                    subtitleText,
                                  )
                                  : _buildTextCard(
                                    titleText,
                                    subtitleText,
                                    color,
                                    icon,
                                  ),
                        ),
                      ),
                    ),
                  );
                },
              ),
    );
  }

  // ✅ การ์ดแบบมีรูปภาพ (เน้นรูปภาพเต็มใบ)
  Widget _buildImageCard(String imgUrl, String title, String subtitle) {
    return Stack(
      children: [
        // รูปภาพพื้นหลัง
        Image.network(
          imgUrl,
          width: double.infinity,
          height: 220,
          fit: BoxFit.cover,
          headers: const {
            'ngrok-skip-browser-warning': 'true',
          }, // ป้องกัน Ngrok บล็อก
          errorBuilder:
              (c, e, s) => Container(
                height: 220,
                color: Colors.grey[200],
                child: const Icon(
                  Icons.broken_image_rounded,
                  size: 50,
                  color: Colors.grey,
                ),
              ),
        ),
        // Gradient สีดำบังด้านล่างเพื่อให้อ่านตัวหนังสือชัด
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.1),
                  Colors.black.withOpacity(0.85),
                ],
                stops: const [0.4, 0.7, 1.0],
              ),
            ),
          ),
        ),
        // ตัวหนังสือ
        Positioned(
          bottom: 20,
          left: 20,
          right: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title, // ชื่อร้าน
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle, // รายละเอียดโปรโมชั่น
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 15,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ✅ การ์ดสำรองกรณีไม่มีรูปภาพ (แสดงสีและไอคอน)
  Widget _buildTextCard(
    String title,
    String subtitle,
    Color color,
    IconData icon,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: color.withOpacity(0.1)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(
                color: Color(0xFF475569),
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
