import 'dart:io';
import '../core/api_config.dart';
import '../core/api_service.dart';
import '../models/card_type.dart';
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

  /// Fetch cards owned by the authenticated user (optionally filtered to [type]).
  static Future<List<LiveWorkCardModel>> fetchMyCards({CardType? type}) async {
    final response = await ApiService.get(ApiConfig.myCards(type: type));

    if (response.success && response.data != null) {
      final List list = response.data is List ? response.data : [];
      return list.map((item) => LiveWorkCardModel.fromJson(item as Map<String, dynamic>)).toList();
    }
    return [];
  }

  /// Fetch all Live Work cards owned by the authenticated user.
  static Future<List<LiveWorkCardModel>> fetchMyLiveWorkCards() =>
      fetchMyCards(type: CardType.liveWork);

  static Map<String, String> _flattenMultipartFields(
    Map<String, dynamic> source, {
    String? methodOverride,
  }) {
    final fields = <String, String>{};
    if (methodOverride != null && methodOverride.isNotEmpty) {
      fields['_method'] = methodOverride;
    }
    source.forEach((key, value) {
      if (value == null) return;
      if (value is List) {
        fields[key] = value.join(',');
      } else if (value is Map) {
        value.forEach((subKey, subVal) {
          if (subVal != null && subVal.toString().trim().isNotEmpty) {
            fields['$key[$subKey]'] = subVal.toString();
          }
        });
      } else if (value is bool) {
        fields[key] = value ? '1' : '0';
      } else {
        fields[key] = value.toString();
      }
    });
    return fields;
  }

  /// Create any of the 6 card types cleanly via POST /api/v1/my-cards/{type}.
  static Future<ApiResponse> createCard({
    required CardType cardType,
    required Map<String, dynamic> payload,
    List<File>? images,
    int? mainImageIdx,
  }) async {
    final endpoint = ApiConfig.createCard(cardType);
    final Map<String, dynamic> body = Map<String, dynamic>.from(payload);
    if (mainImageIdx != null) {
      body['main_image_idx'] = mainImageIdx;
    }

    if (images != null && images.isNotEmpty) {
      return await ApiService.multipartPost(
        endpoint,
        fields: _flattenMultipartFields(body),
        files: images,
        fileParamName: 'images[]',
      );
    }

    return await ApiService.post(endpoint, body: body);
  }

  /// Update an existing card of any [cardType] cleanly.
  static Future<ApiResponse> updateCard({
    required CardType cardType,
    required int id,
    required Map<String, dynamic> payload,
    List<File>? images,
    int? mainImageIdx,
    int? mainImageId,
    List<int>? removeImageIds,
  }) async {
    final endpoint = ApiConfig.updateCard(cardType, id);
    final Map<String, dynamic> jsonBody = Map<String, dynamic>.from(payload);
    if (mainImageIdx != null) jsonBody['main_image_idx'] = mainImageIdx;
    if (mainImageId != null) jsonBody['main_image_id'] = mainImageId;
    if (removeImageIds != null && removeImageIds.isNotEmpty) {
      jsonBody['remove_image_ids'] = removeImageIds.join(',');
    }

    final stringFields = _flattenMultipartFields(jsonBody, methodOverride: 'PUT');

    if (images != null && images.isNotEmpty) {
      return await ApiService.multipartPost(
        endpoint,
        fields: stringFields,
        files: images,
        fileParamName: 'images[]',
      );
    }

    var response = await ApiService.post(endpoint, body: stringFields);
    if (!response.success) {
      response = await ApiService.put(endpoint, body: jsonBody);
    }
    return response;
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
    String? workType,
    int? experienceYears,
    bool? isUrgent,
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
      if (workType != null && workType.isNotEmpty) 'work_type': workType,
      'experience_years': ?experienceYears,
      if (isUrgent == true) 'is_urgent': 1,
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
    String? workType,
    int? experienceYears,
    bool? isUrgent,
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
      'work_type': ?workType,
      'experience_years': ?experienceYears,
      if (isUrgent != null) 'is_urgent': isUrgent ? 1 : 0,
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

  /// Toggle card status (Active <-> Paused) for any card type.
  static Future<ApiResponse> toggleCardStatus(
    int id, {
    bool? currentIsActive,
    CardType cardType = CardType.liveWork,
  }) async {
    final bool isCurrentlyActive = currentIsActive ?? true;
    final nextStatus = isCurrentlyActive ? 'paused' : 'active';
    final nextStatusCode = isCurrentlyActive ? 2 : 1;

    final body = <String, dynamic>{
      'status': nextStatus,
      'status_code': nextStatusCode,
      'status_name': nextStatus,
      'is_active': isCurrentlyActive ? 0 : 1,
    };

    final toggleUrl = ApiConfig.toggleCardStatus(cardType, id);
    var response = await ApiService.patch(toggleUrl, body: body);

    if (!response.success) {
      response = await ApiService.post(toggleUrl, body: body);
    }

    if (!response.success) {
      response = await ApiService.put(
        ApiConfig.updateCard(cardType, id),
        body: body,
      );
    }

    return response;
  }

  /// Bump / Repost a card: sets status=1 (Active) and resets expiration on server.
  static Future<ApiResponse> bumpCard(
    int id, {
    String? expiryTime,
    int? expiryDays,
    CardType cardType = CardType.liveWork,
  }) async {
    final Map<String, dynamic> body = {};
    if (cardType.isLiveWork) {
      final clampedHours = _parseClampedHours(expiryTime);
      if (clampedHours != null) {
        body['expiry_hours'] = clampedHours;
        body['availability'] = '$clampedHours ${clampedHours == 1 ? 'hour' : 'hours'}';
      }
    } else if (expiryDays != null && cardType.maxExpiryDays != null) {
      body['expiry_days'] = expiryDays.clamp(1, cardType.maxExpiryDays!);
    }

    var response = await ApiService.post(
      ApiConfig.bumpCard(cardType, id),
      body: body,
    );

    if (!response.success) {
      response = await ApiService.patch(
        ApiConfig.toggleCardStatus(cardType, id),
        body: {'status': 'active'},
      );
    }

    return response;
  }

  /// Delete a card of any [cardType].
  static Future<ApiResponse> deleteCard(
    int id, {
    CardType cardType = CardType.liveWork,
  }) async {
    return await ApiService.delete(ApiConfig.deleteCard(cardType, id));
  }

  /// Delete an individual media attachment from a card.
  static Future<ApiResponse> deleteCardMedia(int mediaId) async {
    return await ApiService.delete(ApiConfig.deleteCardMedia(mediaId));
  }

  /// Business Storefront Items & Posts management helpers.
  static Future<List<BusinessItemModel>> fetchBusinessItems(int businessCardId) async {
    final res = await ApiService.get(ApiConfig.businessItems(businessCardId));
    if (res.success && res.data is List) {
      return (res.data as List)
          .whereType<Map>()
          .map((m) => BusinessItemModel.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }
    return [];
  }

  static Future<ApiResponse> saveBusinessItem({
    required int businessCardId,
    int? itemId,
    required String name,
    String? description,
    double? price,
    String? category,
    bool isAvailable = true,
    File? image,
    bool removeImage = false,
  }) async {
    final fields = <String, String>{
      'name': name,
      'description': ?description,
      if (price != null) 'price': price.toString(),
      'category': ?category,
      'is_available': isAvailable ? '1' : '0',
      if (removeImage) 'remove_image': '1',
      if (itemId != null) '_method': 'PUT',
    };
    final endpoint = itemId == null
        ? ApiConfig.businessItems(businessCardId)
        : ApiConfig.businessItem(businessCardId, itemId);
    if (image != null) {
      return ApiService.multipartPost(
        endpoint,
        fields: fields,
        files: [image],
        fileParamName: 'image',
      );
    }
    return ApiService.post(endpoint, body: fields);
  }

  static Future<ApiResponse> deleteBusinessItem(int businessCardId, int itemId) =>
      ApiService.delete(ApiConfig.businessItem(businessCardId, itemId));

  static Future<List<BusinessPostModel>> fetchBusinessPosts(int businessCardId) async {
    final res = await ApiService.get(ApiConfig.businessPosts(businessCardId));
    if (res.success && res.data is List) {
      return (res.data as List)
          .whereType<Map>()
          .map((m) => BusinessPostModel.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }
    return [];
  }

  static Future<ApiResponse> saveBusinessPost({
    required int businessCardId,
    int? postId,
    required String title,
    required String description,
    String postType = 'offer',
    String? badgeText,
    bool isActive = true,
    File? image,
    bool removeImage = false,
  }) async {
    final fields = <String, String>{
      'title': title,
      'description': description,
      'post_type': postType,
      'badge_text': ?badgeText,
      'is_active': isActive ? '1' : '0',
      if (removeImage) 'remove_image': '1',
      if (postId != null) '_method': 'PUT',
    };
    final endpoint = postId == null
        ? ApiConfig.businessPosts(businessCardId)
        : ApiConfig.businessPost(businessCardId, postId);
    if (image != null) {
      return ApiService.multipartPost(
        endpoint,
        fields: fields,
        files: [image],
        fileParamName: 'image',
      );
    }
    return ApiService.post(endpoint, body: fields);
  }

  static Future<ApiResponse> deleteBusinessPost(int businessCardId, int postId) =>
      ApiService.delete(ApiConfig.businessPost(businessCardId, postId));
}
