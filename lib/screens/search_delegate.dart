import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'place_detail_screen.dart';
import '../services/api_service.dart';

class PlaceSearchDelegate extends SearchDelegate {
  final List<dynamic> allPlaces;
  final int buildingId;
  final ApiService _apiService = ApiService();

  PlaceSearchDelegate(this.allPlaces, this.buildingId);

  @override
  String get searchFieldLabel => 'search_hint'.tr();

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () {
            query = '';
            showSuggestions(context);
          },
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, null);
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildList(context);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return _buildList(context);
  }

  // ✅ ฟังก์ชันช่วยดึงชื่อชั้น (ใส่ไว้ในนี้ด้วย)
  String _getFloorDisplay(Map<String, dynamic> place) {
    if (place['Floor_Name_Localized'] != null)
      return place['Floor_Name_Localized'];
    if (place['Floor_Name'] != null) return place['Floor_Name'];
    if (place['Floor_ID'] != null)
      return '${"floor".tr()} ${place['Floor_ID']}';
    if (place['Floor'] != null) return '${"floor".tr()} ${place['Floor']}';
    return '-';
  }

  Widget _buildList(BuildContext context) {
    final List<dynamic> suggestions =
        allPlaces.where((place) {
          final String name =
              place['Name_Place']?.toString().toLowerCase() ?? '';
          final String detail =
              place['Description']?.toString().toLowerCase() ?? '';
          final String input = query.toLowerCase();
          return name.contains(input) || detail.contains(input);
        }).toList();

    if (suggestions.isEmpty) {
      return Center(
        child: Text(
          'search_not_found'.tr(),
          style: TextStyle(color: Colors.grey[600], fontSize: 16),
        ),
      );
    }

    return ListView.builder(
      itemCount: suggestions.length,
      itemBuilder: (context, index) {
        final place = suggestions[index];
        final String name = place['Name_Place'] ?? 'no_name'.tr();

        // ✅ ใช้ฟังก์ชันดึงชื่อชั้น
        final String floorDisplay = _getFloorDisplay(place);

        final String? imagePath = place['Logo'] ?? place['Storefront_image'];

        String imageUrl = '';
        if (imagePath != null && imagePath.isNotEmpty) {
          if (imagePath.startsWith('http')) {
            imageUrl = imagePath;
          } else {
            String cleanPath = imagePath
                .replaceAll('public/', '')
                .replaceAll('\\', '/');
            if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
            imageUrl = '${_apiService.baseUrl}/$cleanPath';
          }
        }

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              imageUrl,
              width: 50,
              height: 50,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 50,
                  height: 50,
                  color: Colors.grey[300],
                  child: const Icon(Icons.store, color: Colors.grey),
                );
              },
            ),
          ),
          title: Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(floorDisplay), // ✅ แสดงผลชั้นถูกต้อง
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder:
                    (context) =>
                        PlaceDetailScreen(place: place, buildingId: buildingId),
              ),
            );
          },
        );
      },
    );
  }
}
