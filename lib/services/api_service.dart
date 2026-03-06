import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:wifi_scan/wifi_scan.dart';

class ApiService {
  // ⚠️ TODO: ก๊อป URL จาก Ngrok มาใส่ตรงนี้ใหม่ทุกครั้งที่รัน!
  final String baseUrl =
      "https://subverticilated-spottedly-candi.ngrok-free.dev";

  // เพิ่มเวลา Timeout เป็น 20 วิ เผื่อเน็ตช้า
  final Duration _timeout = const Duration(seconds: 20);

  /// ============================
  /// 🛠️ Helper function (ช่วยยิง API และดู Log)
  /// ============================
  Future<dynamic> _get(String endpoint) async {
    final url = Uri.parse('$baseUrl$endpoint');
    try {
      print("📡 [GET] $url");
      final res = await http.get(url).timeout(_timeout);

      if (res.statusCode == 200) {
        return json.decode(res.body);
      } else {
        print("⚠️ Server Error (${res.statusCode}): ${res.body}");
        return [];
      }
    } catch (e) {
      print("❌ Connection Error: $e");
      return [];
    }
  }

  /// ============================
  /// 🔹 1. ฟังก์ชันดึงข้อมูลพื้นฐาน
  /// ============================

  Future<List<dynamic>> fetchBuildings({String lang = 'th'}) async {
    return await getBuildings(lang: lang);
  }

  Future<List<dynamic>> getBuildings({String lang = 'th'}) async {
    return await _get('/api/buildings?lang=$lang');
  }

  Future<List<dynamic>> fetchFloors(
    int buildingId, {
    String lang = 'th',
  }) async {
    return await _get('/api/floors?building_id=$buildingId&lang=$lang');
  }

  Future<List<dynamic>> fetchCategories(
    int buildingId, {
    String lang = 'th',
  }) async {
    return await getCategories(buildingId: buildingId, lang: lang);
  }

  Future<List<dynamic>> getCategories({
    int? buildingId,
    String lang = 'th',
  }) async {
    String endpoint = '/api/categories?lang=$lang';
    if (buildingId != null) {
      endpoint += '&building_id=$buildingId';
    }
    return await _get(endpoint);
  }

  /// ============================
  /// 🔹 2. ฟังก์ชันเกี่ยวกับสถานที่ (Places)
  /// ============================

  Future<List<dynamic>> getAllPlaces({
    int? buildingId,
    String lang = 'th',
  }) async {
    String endpoint = '/api/places?lang=$lang';
    if (buildingId != null) {
      endpoint += '&building_id=$buildingId';
    }
    return await _get(endpoint);
  }

  String getValidUrl(String? path) {
    if (path == null || path.isEmpty || path == 'null') return '';
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll('public/', '').replaceAll('\\', '/');
    if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
    return '$baseUrl/$cleanPath';
  }

  /// ============================
  /// 🔹 3. ฟังก์ชันนำทาง (Navigation)
  /// ============================

  Future<Map<String, dynamic>> navigate(
    int start,
    int end, {
    String lang = 'th',
  }) async {
    final url = Uri.parse(
      '$baseUrl/api/navigate?start=$start&end=$end&lang=$lang',
    );
    try {
      final res = await http.get(url).timeout(_timeout);
      if (res.statusCode == 200) return json.decode(res.body);
    } catch (e) {
      print("❌ Error Navigate: $e");
    }
    return {"found": false};
  }

  Future<Map<String, dynamic>> getEmergencyRoute(
    int startNodeId, {
    String lang = 'th',
  }) async {
    final url = Uri.parse(
      '$baseUrl/api/navigate/emergency?start=$startNodeId&lang=$lang',
    );
    try {
      final res = await http.get(url).timeout(_timeout);
      if (res.statusCode == 200) return json.decode(res.body);
    } catch (e) {
      print("❌ Error Emergency: $e");
    }
    return {"found": false};
  }

  /// ============================
  /// 🔹 4. ฟังก์ชันระบุตำแหน่ง & Survey
  /// ============================

  Future<List<dynamic>> fetchRouters({int? floorId, String lang = 'th'}) async {
    String endpoint = '/api/routers?lang=$lang';
    if (floorId != null) endpoint += '&floor_id=$floorId';
    return await _get(endpoint);
  }

  Future<Map<String, dynamic>?> locateUser(dynamic scanResults) async {
    List<Map<String, dynamic>> finalData = [];
    if (scanResults is List<WiFiAccessPoint>) {
      finalData =
          scanResults.map((s) => {"bssid": s.bssid, "rssi": s.level}).toList();
    } else if (scanResults is List) {
      finalData =
          scanResults.map((e) {
            final m = Map<String, dynamic>.from(e);
            return {"bssid": m['bssid'], "rssi": m['rssi'] ?? m['level']};
          }).toList();
    }
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/locate_user'),
            headers: {"Content-Type": "application/json"},
            body: json.encode({"scan_results": finalData}),
          )
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['found'] == true) return data;
      }
    } catch (e) {
      print("❌ Error locating user: $e");
    }
    return null;
  }

  Future<bool> saveSurveyPath(
    int floorId,
    List<Map<String, dynamic>> points,
  ) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/save_survey_path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'floor_id': floorId, 'points': points}),
          )
          .timeout(_timeout);
      return res.statusCode == 200;
    } catch (e) {
      print('❌ Error saving survey: $e');
      return false;
    }
  }

  /// ============================
  /// 🔹 5. ฟังก์ชันแจ้งปัญหา & กิจกรรม (ใหม่!)
  /// ============================

  // ✅ เพิ่มฟังก์ชันดึงข้อมูลกิจกรรมและประกาศจาก API
  Future<List<dynamic>> getActivities({
    int? buildingId,
    String lang = 'th',
  }) async {
    String endpoint = '/api/activities?lang=$lang';
    if (buildingId != null) {
      endpoint += '&building_id=$buildingId';
    }
    return await _get(endpoint);
  }

  Future<bool> sendReport(String topic, String detail) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/report_issue'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'topic': topic, 'detail': detail}),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (e) {
      print("❌ Error report: $e");
      return false;
    }
  }

  /// ============================
  /// 🔹 6. ระบบ Real-time Notifications (ใหม่!)
  /// ============================

  // ✅ ฟังก์ชันเปิดสายเชื่อมต่อกับระบบแจ้งเตือนแบบ Real-time (SSE)
  Stream<Map<String, dynamic>> getNotificationStream() async* {
    final client = http.Client();
    final request = http.Request(
      'GET',
      Uri.parse('$baseUrl/api/notifications/stream'),
    );
    request.headers['Accept'] = 'text/event-stream';
    request.headers['Cache-Control'] = 'no-cache';

    try {
      final response = await client
          .send(request)
          .timeout(const Duration(hours: 1));
      if (response.statusCode == 200) {
        // อ่านข้อมูลที่ส่งมาเป็นบรรทัด
        await for (final line in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
          if (line.startsWith('data: ')) {
            final dataStr = line.substring(6).trim();
            if (dataStr.isNotEmpty) {
              yield json.decode(dataStr);
            }
          }
        }
      }
    } catch (e) {
      print("❌ Notification Stream Error: $e");
      // รอสักพักแล้วค่อยพยายามเชื่อมต่อใหม่ในกรณีที่มี error
      await Future.delayed(const Duration(seconds: 5));
    } finally {
      client.close();
    }
  }
}
