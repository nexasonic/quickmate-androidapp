class ApiConfig {
  // Production Endpoints
  static const String baseUrl = 'https://quickmate.nexasonic.com/api/v1';
  static const String storageUrl = 'https://quickmate.nexasonic.com/storage/';

  // Auth Endpoints
  static const String login = '$baseUrl/auth/login';
  static const String register = '$baseUrl/auth/register';
  static const String logout = '$baseUrl/auth/logout';
  static const String socialLogin = '$baseUrl/auth/social-login';
  static const String roleSelect = '$baseUrl/auth/role-select';
  static const String connectSocial = '$baseUrl/auth/connect-social';

  // Home & Feed
  static const String home = '$baseUrl/home';
  static const String categories = '$baseUrl/categories';

  // Live Work Cards Exploration
  static const String liveWorks = '$baseUrl/cards/live-works';
  static String liveWorkDetail(int id) => '$baseUrl/cards/live-work/$id';
  static String cardDetail(String type, int id) {
    final trimmed = type.trim().toLowerCase();
    final formattedType = (trimmed.isEmpty || trimmed == 'multi')
        ? 'live-work'
        : trimmed.replaceAll('_', '-');
    return '$baseUrl/cards/$formattedType/$id';
  }
  static String addUserReview(int userId) => '$baseUrl/users/$userId/reviews';
  static String reportUser(int userId) => '$baseUrl/users/$userId/report';
  static const String recordView = '$baseUrl/cards/view';

  // My Live Work Cards CRUD
  static const String myLiveWorks = '$baseUrl/my-cards?type=live-work';
  static const String createLiveWork = '$baseUrl/my-cards/live-work';
  static String updateLiveWork(int id) => '$baseUrl/my-cards/live-work/$id';
  static String toggleLiveWorkStatus(int id) => '$baseUrl/my-cards/live-work/$id/status';
  static String bumpLiveWork(int id) => '$baseUrl/my-cards/live-work/$id/bump';
  static String deleteLiveWork(int id) => '$baseUrl/my-cards/live-work/$id';

  // Profile
  static const String profile = '$baseUrl/user/profile';
  static const String updateAvatar = '$baseUrl/user/avatar';
  static const String importGoogleAvatar = '$baseUrl/user/avatar/google';

  // Saved Cards / Bookmarks
  static const String savedCards = '$baseUrl/saved-cards';
  static const String toggleSavedCard = '$baseUrl/saved-cards/toggle';

  // Support & Account Deletion
  static const String supportContact = '$baseUrl/support/contact';
  static const String deleteAccount = '$baseUrl/user/account';

  // Razorpay Payee Display Config (Key ID and verification fee come from Laravel .env)
  static const String payeeName = 'NexaSonic QuickMate';

  // Chat Endpoints
  static const String conversations = '$baseUrl/chat/conversations';
  static String conversationMessages(int id) => '$baseUrl/chat/conversations/$id/messages';
  static String sendMessage(int id) => '$baseUrl/chat/conversations/$id/messages';
  static String blockChat(int id) => '$baseUrl/chat/conversations/$id/block';
  static String unblockChat(int id) => '$baseUrl/chat/conversations/$id/unblock';
  static String deleteChat(int id) => '$baseUrl/chat/conversations/$id';
  static const String blockedUsers = '$baseUrl/chat/blocked-users';
  static const String unreadChatCount = '$baseUrl/chat/unread-count';

  // Helper to normalize relative or legacy image URLs to HTTPS production storage
  static String fixImageUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    var formatted = url.trim();

    if (!formatted.startsWith('http://') && !formatted.startsWith('https://')) {
      if (formatted.startsWith('/')) {
        formatted = 'https://quickmate.nexasonic.com$formatted';
      } else {
        formatted = '$storageUrl$formatted';
      }
    } else if (formatted.startsWith('http://quickmate.nexasonic.com')) {
      formatted = formatted.replaceFirst('http://', 'https://');
    }
    return formatted;
  }

  /// Append a cache-busting timestamp safely to local or external URLs.
  static String withCacheBuster(String? url, int timestamp) {
    final fixed = fixImageUrl(url);
    if (fixed.isEmpty) return '';
    final separator = fixed.contains('?') ? '&' : '?';
    return '$fixed${separator}t=$timestamp';
  }
}
