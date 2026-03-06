import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

class RouteInstruction {
  final IconData icon;
  final String text;
  final String? distance;

  RouteInstruction({required this.icon, required this.text, this.distance});
}

class NavigationHelper {
  // 1. กรองชื่อสถานที่
  static String _formatLocationName(dynamic node) {
    String name =
        node['Name_Place'] ??
        node['Location_Name'] ??
        node['Router_Name'] ??
        'walkway_node'.tr();

    String lowerName = name.toLowerCase();
    if (lowerName.contains('node') || lowerName.contains('router')) {
      return 'walkway_node'.tr();
    }
    // ตัดรหัสห้องท้ายชื่อ (เช่น R1, A201)
    name = name.replaceAll(RegExp(r'\s+[A-Za-z0-9\-]+$'), '');
    return name.trim();
  }

  // ✅ 2. ฟังก์ชันใหม่: ล้างคำว่า "ชั้น/Floor" เก่าทิ้ง แล้วเติมใหม่ตามภาษา
  static String _getFloorLabel(int floorId, Map<int, String> floorNames) {
    // ดึงชื่อจาก DB (อาจจะเป็น "ชั้น 2", "Floor 2", หรือ "2")
    String dbName = floorNames[floorId] ?? "$floorId";

    // 🔥 ลบคำว่า "ชั้น", "Floor", "floor", "Fl." ออกให้หมด เหลือแต่เนื้อๆ (เช่น "2", "G")
    String cleanName =
        dbName
            .replaceAll(
              RegExp(r'ชั้น|Floor|floor|Fl\.|fl\.', caseSensitive: false),
              '',
            )
            .trim();

    // ถ้าลบแล้วไม่เหลืออะไรเลย (กันพลาด) ให้ใช้ ID แทน
    if (cleanName.isEmpty) cleanName = "$floorId";

    // เติมคำนำหน้าตามภาษาปัจจุบัน (TH="ชั้น 2", EN="Floor 2")
    return "${'floor'.tr()} $cleanName";
  }

  static double calculateTotalDistance(
    List<dynamic> nodes,
    double pixelsPerMeter,
  ) {
    double totalPixels = 0.0;
    for (int i = 0; i < nodes.length - 1; i++) {
      totalPixels += _getDistance(nodes[i], nodes[i + 1]);
    }
    return totalPixels / pixelsPerMeter;
  }

  static List<RouteInstruction> generateInstructions(
    List<dynamic> pathNodes,
    double pixelsPerMeter,
    Map<int, String> floorNames,
  ) {
    List<RouteInstruction> instructions = [];
    if (pathNodes.isEmpty) return instructions;

    String startName = _formatLocationName(pathNodes.first);
    instructions.add(
      RouteInstruction(
        icon: Icons.trip_origin,
        text: 'start_at'.tr(args: [startName]),
      ),
    );

    List<dynamic> currentSegment = [pathNodes[0]];

    for (int i = 1; i < pathNodes.length; i++) {
      var prev = pathNodes[i - 1];
      var curr = pathNodes[i];
      int f1 = prev['Floor_ID'] ?? prev['floorId'] ?? 1;
      int f2 = curr['Floor_ID'] ?? curr['floorId'] ?? 1;

      if (f1 == f2) {
        currentSegment.add(curr);
      } else {
        _addSegmentInstruction(
          instructions,
          currentSegment,
          pixelsPerMeter,
          floorNames,
        );

        String action = f2 > f1 ? 'go_up_to'.tr() : 'go_down_to'.tr();
        // ✅ เรียกใช้ฟังก์ชันที่แก้แล้ว
        String floorName = _getFloorLabel(f2, floorNames);

        instructions.add(
          RouteInstruction(
            icon: Icons.swap_vert,
            text: 'use_elevator_stairs'.tr(args: [action, floorName]),
          ),
        );

        currentSegment = [curr];
      }
    }

    _addSegmentInstruction(
      instructions,
      currentSegment,
      pixelsPerMeter,
      floorNames,
    );

    String endName = _formatLocationName(pathNodes.last);
    instructions.add(
      RouteInstruction(
        icon: Icons.place,
        text: 'arrive_at'.tr(args: [endName]),
      ),
    );

    return instructions;
  }

  static void _addSegmentInstruction(
    List<RouteInstruction> instructions,
    List<dynamic> segment,
    double pixelsPerMeter,
    Map<int, String> floorNames,
  ) {
    if (segment.length < 2) return;

    double segmentDistance = 0;
    for (int i = 0; i < segment.length - 1; i++) {
      segmentDistance += _getDistance(segment[i], segment[i + 1]);
    }
    double distanceInMeters = segmentDistance / pixelsPerMeter;

    int floorId = segment[0]['Floor_ID'] ?? segment[0]['floorId'] ?? 1;
    // ✅ เรียกใช้ฟังก์ชันที่แก้แล้ว
    String floorName = _getFloorLabel(floorId, floorNames);

    instructions.add(
      RouteInstruction(
        icon: Icons.directions_walk,
        text: 'walk_on_floor'.tr(args: [floorName]),
        distance: "${distanceInMeters.toStringAsFixed(0)} ${'meters'.tr()}",
      ),
    );
  }

  static double _getDistance(dynamic p1, dynamic p2) {
    double x1 = double.parse(p1['X'].toString());
    double y1 = double.parse(p1['Y'].toString());
    double x2 = double.parse(p2['X'].toString());
    double y2 = double.parse(p2['Y'].toString());
    return math.sqrt(math.pow(x2 - x1, 2) + math.pow(y2 - y1, 2));
  }
}
