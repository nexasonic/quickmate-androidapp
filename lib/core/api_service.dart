import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'app_language.dart';
import 'storage_service.dart';

class ApiResponse {
  final bool success;
  final String message;
  final dynamic data;
  final Map<String, dynamic>? meta;
  final int statusCode;
  final String? errorCode;

  ApiResponse({
    required this.success,
    required this.message,
    this.data,
    this.meta,
    required this.statusCode,
    this.errorCode,
  });

  bool get isSubscriptionError =>
      errorCode == 'SUBSCRIPTION_REQUIRED' ||
      errorCode == 'SUBSCRIPTION_LIMIT_REACHED';

  factory ApiResponse.fromJson(Map<String, dynamic> json, int statusCode) {
    final bool isSuccess = json['success'] ?? (statusCode >= 200 && statusCode < 300);
    final String? errorCode = json['error_code']?.toString();
    final String? messageKey = json['message_key']?.toString();

    final List<String> errMsgs = [];
    if (json['errors'] != null && json['errors'] is Map) {
      final Map errorsMap = json['errors'];
      errorsMap.forEach((key, val) {
        if (val is List && val.isNotEmpty) {
          errMsgs.add(val.first.toString());
        } else if (val != null) {
          errMsgs.add(val.toString());
        }
      });
    }

    final String resolvedMsg = AppLanguage.resolveApiMessage(
      message: json['message']?.toString(),
      errorCode: errorCode,
      messageKey: messageKey,
      fieldErrors: errMsgs,
      success: isSuccess,
      statusCode: statusCode,
    );

    return ApiResponse(
      success: isSuccess,
      message: resolvedMsg,
      data: json['data'],
      meta: json['meta'] is Map<String, dynamic> ? json['meta'] as Map<String, dynamic> : null,
      statusCode: statusCode,
      errorCode: errorCode,
    );
  }
}

class ApiService {
  static http.Client? _client;
  static HttpOverrides? _lastOverrides;

  static http.Client _getClient() {
    final currentOverrides = HttpOverrides.current;
    if (_client == null || !identical(_lastOverrides, currentOverrides)) {
      _client?.close();
      _client = http.Client();
      _lastOverrides = currentOverrides;
    }
    return _client!;
  }

  static Map<String, String> _getHeaders({bool withAuth = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (withAuth) {
      final token = StorageService.getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  static Future<ApiResponse> _handleResponse(http.Response response) async {
    if (response.statusCode == 401) {
      await StorageService.clearSession();
    }
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 403 && json['banned'] == true) {
        await StorageService.clearSession();
      }
      return ApiResponse.fromJson(json, response.statusCode);
    } catch (_) {
      return ApiResponse(
        success: response.statusCode >= 200 && response.statusCode < 300,
        message: response.statusCode >= 200 && response.statusCode < 300
            ? AppLanguage.trCode('success')
            : AppLanguage.trCode('server_error_code', params: {'code': '${response.statusCode}'}),
        data: null,
        statusCode: response.statusCode,
      );
    }
  }

  static Future<ApiResponse> _send(
    Future<http.Response> Function(http.Client client) requestFn,
  ) async {
    try {
      final response = await requestFn(_getClient()).timeout(const Duration(seconds: 15));
      return await _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: AppLanguage.trCode('network_error_connect'),
        statusCode: 500,
      );
    }
  }

  static Future<ApiResponse> get(String url, {bool withAuth = true}) {
    return _send(
      (client) => client.get(Uri.parse(url), headers: _getHeaders(withAuth: withAuth)),
    );
  }

  static Future<ApiResponse> post(String url, {Map<String, dynamic>? body, bool withAuth = true}) {
    return _send(
      (client) => client.post(
        Uri.parse(url),
        headers: _getHeaders(withAuth: withAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  static Future<ApiResponse> put(String url, {Map<String, dynamic>? body, bool withAuth = true}) {
    return _send(
      (client) => client.put(
        Uri.parse(url),
        headers: _getHeaders(withAuth: withAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  static Future<ApiResponse> patch(String url, {Map<String, dynamic>? body, bool withAuth = true}) {
    return _send(
      (client) => client.patch(
        Uri.parse(url),
        headers: _getHeaders(withAuth: withAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  static Future<ApiResponse> delete(String url, {Map<String, dynamic>? body, bool withAuth = true}) {
    return _send(
      (client) => client.delete(
        Uri.parse(url),
        headers: _getHeaders(withAuth: withAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  static Future<ApiResponse> multipartPost(
    String url, {
    Map<String, String>? fields,
    List<File>? files,
    String fileParamName = 'images[]',
    bool withAuth = true,
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(url));

      // Add headers
      final headers = _getHeaders(withAuth: withAuth);
      headers.remove('Content-Type'); // Let MultipartRequest handle boundary
      request.headers.addAll(headers);

      // Add text fields
      if (fields != null) {
        request.fields.addAll(fields);
      }

      // Add files
      if (files != null) {
        for (final file in files) {
          request.files.add(await http.MultipartFile.fromPath(fileParamName, file.path));
        }
      }

      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);
      return await _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: AppLanguage.trCode('network_error_upload'),
        statusCode: 500,
      );
    }
  }
}
