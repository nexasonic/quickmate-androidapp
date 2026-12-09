import 'dart:io';
import '../core/api_config.dart';
import '../core/api_service.dart';
import '../models/live_work_card_model.dart';

class MyLiveWorkService {
  /// Parse and clamp Live Work validity hours to the 1..24 hour maximum.
  static int? _parseClampedHours(String? expiryTime) {
    if (expiryTime == null || expiryTime.trim().isEmpty) return null;
    final match = RegExp(r'(\d+)').firstMatch(expiryTime);
    if (match == null) return 24;
    final parsed = int.tryParse(match.group(1) ?? '');
    if (parsed == null || parsed <= 0) return 24;
    return parsed.clamp(1, 24);
  }

  /// Fetch all Live Work cards owned by the authenticated user.
  static Future<List<LiveWorkCardModel>> fetchMyLiveWorkCards() async {
    final response = await ApiService.get(ApiConfig.myLiveWorks);

    if (response.success && response.data != null) {
      final List list = response.data is List ? response.data : [];
      return list.map((item) => LiveWorkCardModel.fromJson(item as Map<String, dynamic>)).toList();
    }
    return [];
  }

  /// Create a new Live Work card with optional images.
  static Future<ApiResponse> createLiveWorkCard({
    required String title,
    int? categoryId,
    String? description,
    double? price,
    String? priceType,
    String? location,
    String? expiryTime,
    List<String>? tags,
    List<File>? images,
    int? mainImageIdx,
  }) async {
    final clampedHours = _parseClampedHours(expiryTime);
    final normalizedAvailability = clampedHours != null
        ? '$clampedHours ${clampedHours == 1 ? 'hour' : 'hours'}'
        : null;

    final Map<String, dynamic> jsonBody = {
      'title': title,
      'category_id': ?categoryId,
      'description': ?description,
      'price': ?price,
      'price_type': ?priceType,
      'location': ?location,
      'expiry_time': ?normalizedAvailability,
      'availability': ?normalizedAvailability,
      'expiry_hours': ?clampedHours,
      if (tags != null && tags.isNotEmpty) 'tags': tags.join(','),
      'main_image_idx': ?mainImageIdx,
    };

    if (images != null && images.isNotEmpty) {
      final stringFields = <String, String>{};
      jsonBody.forEach((key, value) {
        if (value != null) stringFields[key] = value.toString();
      });
      return await ApiService.multipartPost(
        ApiConfig.createLiveWork,
        fields: stringFields,
        files: images,
        fileParamName: 'images[]',
      );
    } else {
      return await ApiService.post(
        ApiConfig.createLiveWork,
        body: jsonBody,
      );
    }
  }

  /// Update an existing Live Work card
  static Future<ApiResponse> updateLiveWorkCard({
    required int id,
    required String title,
    int? categoryId,
    String? description,
    double? price,
    String? priceType,
    String? location,
    String? expiryTime,
    List<String>? tags,
    List<File>? images,
    int? mainImageIdx,
    int? mainImageId,
    List<int>? removeImageIds,
  }) async {
    final clampedHours = _parseClampedHours(expiryTime);
    final normalizedAvailability = clampedHours != null
        ? '$clampedHours ${clampedHours == 1 ? 'hour' : 'hours'}'
        : null;

    final Map<String, dynamic> jsonBody = {
      'title': title,
      'category_id': ?categoryId,
      'description': ?description,
      'price': ?price,
      'price_type': ?priceType,
      'location': ?location,
      'expiry_time': ?normalizedAvailability,
      'availability': ?normalizedAvailability,
      'expiry_hours': ?clampedHours,
      if (tags != null && tags.isNotEmpty) 'tags': tags.join(','),
      'main_image_idx': ?mainImageIdx,
      'main_image_id': ?mainImageId,
      if (removeImageIds != null && removeImageIds.isNotEmpty) 'remove_image_ids': removeImageIds.join(','),
    };

    final stringFields = <String, String>{
      '_method': 'PUT',
    };
    jsonBody.forEach((key, value) {
      if (value != null) stringFields[key] = value.toString();
    });

    if (images != null && images.isNotEmpty) {
      return await ApiService.multipartPost(
        ApiConfig.updateLiveWork(id),
        fields: stringFields,
        files: images,
        fileParamName: 'images[]',
      );
    } else {
      var response = await ApiService.post(
        ApiConfig.updateLiveWork(id),
        body: stringFields,
      );

      if (!response.success) {
        response = await ApiService.put(
          ApiConfig.updateLiveWork(id),
          body: jsonBody,
        );
      }
      return response;
    }
  }

  /// Toggle Live Work card status (Active <-> Paused) and let backend renew expiry when activating.
  static Future<ApiResponse> toggleCardStatus(int id, {bool? currentIsActive}) async {
    final bool isCurrentlyActive = currentIsActive ?? true;
    final nextStatus = isCurrentlyActive ? 'paused' : 'active';
    final nextStatusCode = isCurrentlyActive ? 2 : 1;

    final body = <String, dynamic>{
      'status': nextStatus,
      'status_code': nextStatusCode,
      'status_name': nextStatus,
      'is_active': isCurrentlyActive ? 0 : 1,
    };

    var response = await ApiService.patch(
      ApiConfig.toggleLiveWorkStatus(id),
      body: body,
    );

    if (!response.success) {
      response = await ApiService.post(
        ApiConfig.toggleLiveWorkStatus(id),
        body: body,
      );
    }

    if (!response.success) {
      response = await ApiService.put(
        ApiConfig.updateLiveWork(id),
        body: body,
      );
    }

    return response;
  }

  /// Bump / Repost Live Work card: sets status=1 (Active) and resets expiration on server.
  static Future<ApiResponse> bumpCard(int id, {String? expiryTime}) async {
    final clampedHours = _parseClampedHours(expiryTime);
    final body = <String, dynamic>{
      'expiry_hours': ?clampedHours,
      if (clampedHours != null) 'availability': '$clampedHours ${clampedHours == 1 ? 'hour' : 'hours'}',
    };

    var response = await ApiService.post(
      ApiConfig.bumpLiveWork(id),
      body: body,
    );

    if (!response.success) {
      response = await ApiService.patch(
        ApiConfig.toggleLiveWorkStatus(id),
        body: {'status': 'active'},
      );
    }

    return response;
  }

  /// Delete a Live Work card.
  static Future<ApiResponse> deleteCard(int id) async {
    return await ApiService.delete(ApiConfig.deleteLiveWork(id));
  }
}
