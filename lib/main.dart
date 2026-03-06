import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';

// Import หน้าจอต่างๆ
import 'screens/building_selection_screen.dart'; // หน้า User
import 'screens/wifi_scanner_screen.dart'; // หน้า Dev
import 'screens/user_screen.dart'; // หน้า Dev
import 'screens/test_location_screen.dart'; // หน้า Dev (ทดสอบตำแหน่ง)

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  // ล็อคหน้าจอเป็นแนวตั้ง (ถ้าต้องการให้หมุนได้ ให้ใส่ // หน้าบรรทัดนี้)
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  runApp(
    EasyLocalization(
      // --------------------------------------------------------
      // 🔴 จุดที่แก้ไข: ตัด 'TH' และ 'US' ออก เพื่อให้ตรงกับชื่อไฟล์ th.json
      // --------------------------------------------------------
      supportedLocales: const [Locale('th'), Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('th'), // ใช้ th เฉยๆ
      startLocale: const Locale('th'), // ใช้ th เฉยๆ
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Indoor Navigation',

      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,

      theme: ThemeData(primarySwatch: Colors.deepOrange, useMaterial3: true),

      // ✅ 1. หน้า User (เลือกตึก) เปิดเป็นหน้าแรก
      home: const BuildingSelectionScreen(),

      // 🛠️ 2. หน้า Dev Menu (ซ่อนไว้ ถ้าจะใช้ให้สลับ // มาบรรทัดบน)
      //home: const DevMenuScreen(),
    );
  }
}

// 👇 หน้าเมนูสำหรับ Developer (ซ่อนไว้รอเรียกใช้)
class DevMenuScreen extends StatelessWidget {
  const DevMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("Dev Menu (เลือกโหมด)"),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // --- โซน User ---
              const Text(
                "User Zone",
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              // 🏠 ปุ่มเข้าหน้าเลือกตึก
              _buildMenuButton(
                context,
                title: "เข้าแอป (เลือกอาคาร)",
                icon: Icons.home,
                color: Colors.deepOrange,
                targetScreen: const BuildingSelectionScreen(),
              ),

              const SizedBox(height: 15),

              // 🗺️ ปุ่มเข้าหน้านำทาง (Testing Navigation)
              _buildMenuButton(
                context,
                title: "ทดสอบหน้านำทาง (Map)",
                icon: Icons.map,
                color: Colors.blue,
                targetScreen: const UserScreen(),
              ),

              const SizedBox(height: 30),
              const Divider(indent: 50, endIndent: 50),
              const SizedBox(height: 10),

              // --- โซน Admin ---
              const Text(
                "Admin Zone",
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              // 📡 ปุ่ม Admin: เก็บค่า Wi-Fi
              _buildMenuButton(
                context,
                title: "Admin: เก็บค่า Wi-Fi",
                icon: Icons.wifi_find,
                color: Colors.redAccent,
                targetScreen: const WifiScannerScreen(),
              ),

              // ---------------------------------------------------------
              // 👇 เพิ่มปุ่มใหม่ตรงนี้ครับคุณบรรพต 👇
              // ---------------------------------------------------------
              const SizedBox(height: 15),

              // 📊 ปุ่ม Admin: ทดสอบความแม่นยำ (หน้า TestLocationScreen)
              _buildMenuButton(
                context,
                title: "Admin: ทดสอบความแม่นยำ",
                icon: Icons.analytics,
                color: Colors.deepPurple, // ใช้สีม่วงให้ดูแตกต่างจากปุ่มอื่น
                targetScreen: const TestLocationScreen(),
              ),
              // ---------------------------------------------------------
            ],
          ),
        ),
      ),
    );
  }

  // ฟังก์ชันช่วยสร้างปุ่ม
  Widget _buildMenuButton(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required Widget targetScreen,
  }) {
    return SizedBox(
      width: 280,
      height: 60,
      child: ElevatedButton.icon(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => targetScreen),
          );
        },
        icon: Icon(icon, color: Colors.white, size: 28),
        label: Text(
          title,
          style: const TextStyle(fontSize: 18, color: Colors.white),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }
}
