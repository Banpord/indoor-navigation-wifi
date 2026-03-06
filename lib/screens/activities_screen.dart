import 'dart:async';
import 'dart:convert'; // ✅ เพิ่ม import เพื่อใช้ถอดรหัส JSON
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../services/api_service.dart';

class ActivitiesScreen extends StatefulWidget {
  final int buildingId;
  const ActivitiesScreen({super.key, required this.buildingId});

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  final Color primaryColor = const Color(0xFF2563EB); // ธีมสีฟ้า
  final ApiService _apiService = ApiService();

  List<dynamic> activities = [];
  bool isLoading = true;

  StreamSubscription? _notificationSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchActivities();
      _listenForUpdates();
    });
  }

  @override
  void dispose() {
    _notificationSub?.cancel();
    super.dispose();
  }

  void _listenForUpdates() {
    _notificationSub = _apiService.getNotificationStream().listen((event) {
      if (event['type'] == 'update') {
        _fetchActivities(showLoading: false);
      }
    });
  }

  Future<void> _fetchActivities({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() => isLoading = true);
    }

    try {
      final data = await _apiService.getActivities(
        buildingId: widget.buildingId,
        lang: context.locale.languageCode,
      );

      if (mounted) {
        setState(() {
          activities = data;
          isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Error fetching activities: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  String t(String key, String fallback) {
    String translated = key.tr();
    return translated == key ? fallback : translated;
  }

  Color _parseColor(String? colorStr) {
    if (colorStr == null || colorStr.isEmpty) return primaryColor;
    try {
      String hex = colorStr.replaceAll('#', '0xFF');
      return Color(int.parse(hex));
    } catch (e) {
      return primaryColor;
    }
  }

  IconData _parseIcon(String? iconName) {
    switch (iconName) {
      case 'campaign_rounded':
        return Icons.campaign_rounded;
      case 'warning_rounded':
        return Icons.warning_rounded;
      case 'event_available_rounded':
        return Icons.event_available_rounded;
      case 'music_note_rounded':
        return Icons.music_note_rounded;
      case 'shopping_bag_rounded':
        return Icons.shopping_bag_rounded;
      case 'science_rounded':
        return Icons.science_rounded;
      case 'assignment_rounded':
        return Icons.assignment_rounded;
      default:
        return Icons.event_rounded;
    }
  }

  // ✅ ฟังก์ชันแสดงรูปภาพเต็มจอ (รองรับหลายรูป)
  void _showFullScreenImages(
    BuildContext context,
    List<String> imageUrls,
    int initialIndex,
  ) {
    showGeneralDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.8),
      barrierDismissible: true,
      barrierLabel: "Close",
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            int currentIndex = initialIndex;
            PageController pageController = PageController(
              initialPage: initialIndex,
            );

            return Scaffold(
              backgroundColor: Colors.transparent,
              body: Stack(
                children: [
                  // ตัวปัดรูปภาพ
                  PageView.builder(
                    controller: pageController,
                    physics: const BouncingScrollPhysics(),
                    onPageChanged: (index) {
                      setDialogState(() => currentIndex = index);
                    },
                    itemCount: imageUrls.length,
                    itemBuilder: (context, index) {
                      return InteractiveViewer(
                        panEnabled: true,
                        minScale: 0.5,
                        maxScale: 4.0,
                        child: Center(
                          child: Image.network(
                            imageUrls[index],
                            headers: const {
                              'ngrok-skip-browser-warning': 'true',
                            },
                            fit: BoxFit.contain,
                            errorBuilder:
                                (c, e, s) => const Icon(
                                  Icons.broken_image,
                                  color: Colors.white,
                                  size: 50,
                                ),
                          ),
                        ),
                      );
                    },
                  ),

                  // ปุ่มปิด (กากบาท)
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

                  // ✅ ตัวเลขบอกหน้า (เช่น 1 / 3)
                  if (imageUrls.length > 1)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 20,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${currentIndex + 1} / ${imageUrls.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isFaculty = widget.buildingId == 2;
    String screenTitle =
        isFaculty
            ? t('news_and_announcements', 'ข่าวสารและประกาศ')
            : t('events_and_activities', 'กิจกรรมและงานแสดง');

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: primaryColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          screenTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body:
          isLoading
              ? Center(child: CircularProgressIndicator(color: primaryColor))
              : activities.isEmpty
              ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.event_busy_rounded,
                      size: 60,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t('no_activities', 'ยังไม่มีกิจกรรมในขณะนี้'),
                      style: TextStyle(color: Colors.grey[500], fontSize: 16),
                    ),
                  ],
                ),
              )
              : RefreshIndicator(
                onRefresh: () => _fetchActivities(),
                color: primaryColor,
                child: ListView.builder(
                  padding: const EdgeInsets.all(20),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: activities.length,
                  itemBuilder: (context, index) {
                    final data = activities[index];
                    return _buildActivityCard(data);
                  },
                ),
              ),
    );
  }

  Widget _buildActivityCard(Map<String, dynamic> data) {
    Color cardColor = _parseColor(data['color_code']);
    IconData cardIcon = _parseIcon(data['icon_name']);

    // ✅ 1. ระบบแปลงข้อมูลรูปภาพ (รองรับทั้ง JSON Array หลายรูป และ String รูปเดียว)
    List<String> imgUrls = [];
    final String rawImage = data['activity_image']?.toString() ?? '';

    if (rawImage.isNotEmpty) {
      if (rawImage.startsWith('[')) {
        try {
          List<dynamic> decoded = json.decode(rawImage);
          imgUrls =
              decoded
                  .map((e) => _apiService.getValidUrl(e.toString()))
                  .toList();
        } catch (e) {
          imgUrls = [_apiService.getValidUrl(rawImage)];
        }
      } else {
        imgUrls = [_apiService.getValidUrl(rawImage)];
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ✅ 2. ส่วนแสดงรูปภาพ (ใช้วิดเจ็ตแยกด้านล่างเพื่อจัดการการเลื่อนรูป)
          if (imgUrls.isNotEmpty)
            ActivityImageSlider(
              imageUrls: imgUrls,
              onTapImage:
                  (index) => _showFullScreenImages(context, imgUrls, index),
            ),

          // ส่วนเนื้อหา
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: cardColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        data['type'] ?? '-',
                        style: TextStyle(
                          color: cardColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Icon(cardIcon, color: cardColor.withOpacity(0.5), size: 24),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  data['title'] ?? 'ไม่มีชื่อกิจกรรม',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 12),

                if (data['date_text'] != null &&
                    data['date_text'].toString().trim().isNotEmpty)
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: Colors.grey[500],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          data['date_text'].toString(),
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ),
                if (data['date_text'] != null &&
                    data['date_text'].toString().trim().isNotEmpty)
                  const SizedBox(height: 6),

                if (data['location'] != null &&
                    data['location'].toString().trim().isNotEmpty)
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        size: 16,
                        color: Colors.grey[500],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          data['location'].toString(),
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ),

                if (data['description'] != null &&
                    data['description'].toString().trim().isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1),
                  ),
                  Text(
                    data['description'].toString(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF475569),
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ✅ วิดเจ็ตสำหรับแสดงสไลด์รูปภาพในหน้ากิจกรรม
class ActivityImageSlider extends StatefulWidget {
  final List<String> imageUrls;
  final Function(int) onTapImage;

  const ActivityImageSlider({
    super.key,
    required this.imageUrls,
    required this.onTapImage,
  });

  @override
  State<ActivityImageSlider> createState() => _ActivityImageSliderState();
}

class _ActivityImageSliderState extends State<ActivityImageSlider> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 190,
      child: Stack(
        children: [
          // 1. ตัวปัดเลื่อนรูปภาพ
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: PageView.builder(
              physics: const BouncingScrollPhysics(),
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
              },
              itemCount: widget.imageUrls.length,
              itemBuilder: (context, index) {
                return GestureDetector(
                  onTap: () => widget.onTapImage(index),
                  child: Image.network(
                    widget.imageUrls[index],
                    width: double.infinity,
                    height: 190,
                    fit: BoxFit.cover,
                    headers: const {'ngrok-skip-browser-warning': 'true'},
                    errorBuilder:
                        (c, e, s) => Container(
                          height: 190,
                          width: double.infinity,
                          color: Colors.grey[200],
                          child: const Icon(
                            Icons.broken_image_rounded,
                            color: Colors.grey,
                            size: 40,
                          ),
                        ),
                  ),
                );
              },
            ),
          ),

          // 2. จุดไข่ปลา (Dots Indicator) - แสดงเมื่อมีรูปมากกว่า 1 รูป
          if (widget.imageUrls.length > 1)
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  widget.imageUrls.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentIndex == index ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color:
                          _currentIndex == index
                              ? Colors.white
                              : Colors.white.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 2),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // 3. ป้ายบอกจำนวนรูปภาพมุมขวาบน
          if (widget.imageUrls.length > 1)
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_currentIndex + 1}/${widget.imageUrls.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
