import 'package:flutter/material.dart';

// ฟังก์ชันแปลงชื่อ (String) -> ไอคอน (IconData)
IconData getIconFromName(String? iconName) {
  // แปลงเป็นตัวพิมพ์เล็กกันพลาด และเช็ค null
  switch (iconName?.toLowerCase() ?? '') {
    // หมวดของกิน
    case 'restaurant':
      return Icons.restaurant;
    case 'fastfood':
      return Icons.fastfood;
    case 'cafe':
      return Icons.local_cafe;
    case 'local_drink':
      return Icons.local_drink;
    case 'icecream':
      return Icons.icecream;
    case 'bakery_dining':
      return Icons.bakery_dining;

    // หมวดบริการ/ธุรกรรม
    case 'account_balance':
      return Icons.account_balance; // ธนาคาร
    case 'local_atm':
      return Icons.local_atm;
    case 'wc':
      return Icons.wc; // ห้องน้ำ
    case 'local_parking':
      return Icons.local_parking;
    case 'wifi':
      return Icons.wifi;

    // หมวดช้อปปิ้ง/สินค้า
    case 'shopping_bag':
      return Icons.shopping_bag;
    case 'checkroom':
      return Icons.checkroom; // เสื้อผ้า/แฟชั่น
    case 'computer':
      return Icons.computer; // ไอที
    case 'smartphone':
      return Icons.smartphone;
    case 'local_mall':
      return Icons.local_mall; // ห้าง/ทั่วไป

    // หมวดอาคาร/ลิฟต์/การศึกษา
    case 'stairs':
      return Icons.stairs;
    case 'elevator':
      return Icons.elevator;
    case 'school':
      return Icons.school; // ห้องเรียน
    case 'science':
      return Icons.science; // วิทย์
    case 'supervisor_account':
      return Icons.supervisor_account; // อาจารย์
    case 'admin_panel_settings':
      return Icons.admin_panel_settings; // ธุรการ
    case 'local_library':
      return Icons.local_library;

    // อื่นๆ / หาไม่เจอ
    case 'local_activity':
      return Icons.local_activity;
    case 'help_outline':
    default:
      return Icons.category; // ไอคอนกันตาย
  }
}
