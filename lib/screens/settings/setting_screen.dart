import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../services/api_service.dart'; // ✅ Import ApiService

class SettingScreen extends StatefulWidget {
  const SettingScreen({super.key});

  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {
  final ApiService _apiService = ApiService(); // ✅ เรียกใช้ ApiService
  final Color primaryColor = const Color(
    0xFF2563EB,
  ); // ✅ เปลี่ยนเป็นสีฟ้าสบายตา

  @override
  Widget build(BuildContext context) {
    String currentLangDisplay =
        context.locale.languageCode == 'en' ? 'English' : 'ไทย';

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(
          'settings'.tr(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: primaryColor, // ✅ เปลี่ยน AppBar เป็นสีฟ้า
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildSectionHeader("general_settings".tr()),
            _buildSettingsContainer([
              _buildSettingTile(
                icon: Icons.language,
                title: "language".tr(),
                subtitle: currentLangDisplay,
                onTap: _showLanguageDialog,
              ),
            ]),

            const SizedBox(height: 20),

            _buildSectionHeader("help_support".tr()),
            _buildSettingsContainer([
              _buildSettingTile(
                icon: Icons.support_agent,
                title: "contact_dev".tr(),
                onTap: _showContactDialog,
              ),
              const Divider(height: 1),
              _buildSettingTile(
                icon: Icons.report_problem_outlined,
                title: "report_issue".tr(),
                subtitle: "Bug, Lag, Error",
                onTap: _showReportDialog,
              ),
              const Divider(height: 1),
              _buildSettingTile(
                icon: Icons.menu_book_rounded,
                title: "user_manual".tr(),
                onTap: _showUserManual,
              ),
            ]),

            const SizedBox(height: 20),

            _buildSectionHeader("about_app".tr()),
            _buildSettingsContainer([
              _buildSettingTile(
                icon: Icons.info_outline,
                title: "app_version".tr(),
                trailing: const Text(
                  "v3.1.8",
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {},
              ),
            ]),

            const SizedBox(height: 40),

            Text(
              "Indoor Navigation App\nDeveloped by [Banpord]",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400], fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // --- Widgets Helpers ---
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 5),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E293B),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsContainer(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: primaryColor.withOpacity(0.15), // ✅ พื้นหลังไอคอนสีฟ้าอ่อน
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: primaryColor, // ✅ ไอคอนสีฟ้า
          size: 22,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: Color(0xFF334155),
        ),
      ),
      subtitle:
          subtitle != null
              ? Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              )
              : null,
      trailing:
          trailing ??
          const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
      onTap: onTap,
    );
  }

  // --- Dialogs Logic ---
  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: Text(
            'choose_language'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          children: [
            SimpleDialogOption(
              padding: const EdgeInsets.all(15),
              child: const Text('🇹🇭 ภาษาไทย', style: TextStyle(fontSize: 16)),
              onPressed: () async {
                // ✅ เพิ่ม await เพื่อรอให้เปลี่ยนภาษาเสร็จสมบูรณ์ก่อน
                await context.setLocale(const Locale('th'));
                if (context.mounted) Navigator.pop(context);
              },
            ),
            SimpleDialogOption(
              padding: const EdgeInsets.all(15),
              child: const Text('🇺🇸 English', style: TextStyle(fontSize: 16)),
              onPressed: () async {
                // ✅ เพิ่ม await เพื่อรอให้เปลี่ยนภาษาเสร็จสมบูรณ์ก่อน
                await context.setLocale(const Locale('en'));
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        );
      },
    );
  }

  void _showReportDialog() {
    final TextEditingController detailController = TextEditingController();
    String selectedTopic = 'Bug'; // ค่า Default (ส่งเข้า DB เป็นภาษาอังกฤษ)
    bool isSending = false;

    // Map สำหรับแปลงค่าจาก Database Key -> Translation Key
    final Map<String, String> topicDisplayNames = {
      'Bug': 'topic_bug',
      'Lag': 'topic_lag',
      'Error': 'topic_error',
      'Other': 'topic_other',
    };

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.report_problem_rounded,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'report_issue'.tr(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Dropdown เลือกหัวข้อ
                  DropdownButtonFormField<String>(
                    value: selectedTopic,
                    decoration: InputDecoration(
                      labelText: 'topic_label'.tr(),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    items:
                        ['Bug', 'Lag', 'Error', 'Other'].map((String value) {
                          return DropdownMenuItem<String>(
                            value: value,
                            child: Text(topicDisplayNames[value]!.tr()),
                          );
                        }).toList(),
                    onChanged: (newValue) {
                      setState(() {
                        selectedTopic = newValue!;
                      });
                    },
                  ),
                  const SizedBox(height: 15),
                  // 2. ช่องกรอกรายละเอียด
                  TextField(
                    controller: detailController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: "issue_hint".tr(),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'cancel'.tr(),
                    style: const TextStyle(
                      color: Colors.grey,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor, // ✅ ใช้สีฟ้า
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed:
                      isSending
                          ? null
                          : () async {
                            if (detailController.text.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('issue_empty_warning'.tr()),
                                ),
                              );
                              return;
                            }

                            setState(() => isSending = true);

                            bool success = await _apiService.sendReport(
                              selectedTopic,
                              detailController.text,
                            );

                            if (mounted) {
                              setState(() => isSending = false);
                              Navigator.pop(context);

                              if (success) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('issue_success'.tr()),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('issue_fail'.tr()),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          },
                  child:
                      isSending
                          ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                          : Text(
                            'send_btn'.tr(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showContactDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder:
          (context) => Container(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'contact_dev'.tr(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.email_rounded, color: primaryColor),
                  ),
                  title: const Text(
                    "Email",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text("developer@example.com"),
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.phone_rounded, color: primaryColor),
                  ),
                  title: const Text(
                    "Phone",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text("02-123-4567"),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
    );
  }

  void _showUserManual() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'user_manual'.tr(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: const SingleChildScrollView(
              child: Text(
                "1. Select a building from the main screen.\n2. Choose a category or browse all places.\n3. Click on a place to see details or navigate.\n4. Use 'Navigate' menu to find routes between points.",
                style: TextStyle(height: 1.5, color: Color(0xFF475569)),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  "OK",
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
    );
  }
}
