import '../models/card_type.dart';

class ApiConfig {
  static const String _originUrl = 'https://demo.nexasonic.com';

  // Demo Server Endpoints
  static const String baseUrl = '$_originUrl/api/v1';
  static const String storageUrl = '$_originUrl/storage/';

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

  // Live Work & Multi-Card Exploration
  static const String liveWorks = '$baseUrl/cards/live-works';
  static String cardsBrowse(CardType type) => '$baseUrl${type.browsePath}';
  static String liveWorkDetail(int id) => '$baseUrl/cards/live-work/$id';
  static String cardDetail(String type, int id) {
    final trimmed = type.trim().toLowerCase();
    final parsed = CardType.tryParse(trimmed);
    final formattedType = parsed != null
        ? parsed.apiSlug
        : ((trimmed.isEmpty || trimmed == 'multi')
            ? 'live-work'
            : trimmed.replaceAll('_', '-'));
    return '$baseUrl/cards/$formattedType/$id';
  }
  static String addUserReview(int userId) => '$baseUrl/users/$userId/reviews';
  static String reportUser(int userId) => '$baseUrl/users/$userId/report';
  static const String recordView = '$baseUrl/cards/view';

  // My Cards CRUD (All 6 types + Business Items/Posts)
  static const String myLiveWorks = '$baseUrl/my-cards?type=live-work';
  static String myCards({CardType? type}) =>
      type == null ? '$baseUrl/my-cards' : '$baseUrl/my-cards?type=${type.apiSlug}';
  static const String createLiveWork = '$baseUrl/my-cards/live-work';
  static String createCard(CardType type) => '$baseUrl/my-cards/${type.apiSlug}';
  static String updateLiveWork(int id) => '$baseUrl/my-cards/live-work/$id';
  static String updateCard(CardType type, int id) =>
      '$baseUrl/my-cards/${type.apiSlug}/$id';
  static String toggleLiveWorkStatus(int id) => '$baseUrl/my-cards/live-work/$id/status';
  static String toggleCardStatus(CardType type, int id) =>
      '$baseUrl/my-cards/${type.apiSlug}/$id/status';
  static String bumpLiveWork(int id) => '$baseUrl/my-cards/live-work/$id/bump';
  static String bumpCard(CardType type, int id) =>
      '$baseUrl/my-cards/${type.apiSlug}/$id/bump';
  static String deleteLiveWork(int id) => '$baseUrl/my-cards/live-work/$id';
  static String deleteCard(CardType type, int id) =>
      '$baseUrl/my-cards/${type.apiSlug}/$id';
  static String deleteCardMedia(int mediaId) => '$baseUrl/my-cards/media/$mediaId';
  static String businessItems(int businessCardId) =>
      '$baseUrl/my-cards/business/$businessCardId/items';
  static String businessItem(int businessCardId, int itemId) =>
      '$baseUrl/my-cards/business/$businessCardId/items/$itemId';
  static String businessPosts(int businessCardId) =>
      '$baseUrl/my-cards/business/$businessCardId/posts';
  static String businessPost(int businessCardId, int postId) =>
      '$baseUrl/my-cards/business/$businessCardId/posts/$postId';

  // Profile
  static const String profile = '$baseUrl/user/profile';
  static const String updateAvatar = '$baseUrl/user/avatar';
  static const String importGoogleAvatar = '$baseUrl/user/avatar/google';

  // Saved Cards / Bookmarks
  static const String savedCards = '$baseUrl/saved-cards';
  static const String toggleSavedCard = '$baseUrl/saved-cards/toggle';

  // Nexa Coins & Gift Cards
  static const String coinsSummary = '$baseUrl/coins/summary';
  static String coinGiftCards({String? search}) {
    final trimmed = search?.trim() ?? '';
    if (trimmed.isEmpty) return '$baseUrl/coins/gift-cards';
    return '$baseUrl/coins/gift-cards?search=${Uri.encodeQueryComponent(trimmed)}';
  }
  static String purchasedGiftCards({String? search}) {
    final trimmed = search?.trim() ?? '';
    if (trimmed.isEmpty) return '$baseUrl/coins/purchased-cards';
    return '$baseUrl/coins/purchased-cards?search=${Uri.encodeQueryComponent(trimmed)}';
  }
  static String redeemGiftCard(int id) => '$baseUrl/coins/gift-cards/$id/redeem';

  // Refer & Earn
  static const String referrals = '$baseUrl/referrals';
  static const String generateReferralCode = '$baseUrl/referrals/generate-code';

  // Subscriptions & Razorpay Checkout
  static const String subscriptions = '$baseUrl/subscriptions';
  static const String subscribeFree = '$baseUrl/subscriptions/subscribe';
  static const String initiateSubscription = '$baseUrl/subscriptions/initiate';
  static const String verifySubscription = '$baseUrl/subscriptions/verify';
  static const String subscriptionHistory = '$baseUrl/subscriptions/history';

  // Admin Announcements & Notices
  static const String pendingAnnouncement = '$baseUrl/announcements/pending';
  static String acknowledgeAnnouncement(int id) => '$baseUrl/announcements/$id/acknowledge';

  static String resolveWebUrl(String pathOrUrl) {
    final trimmed = pathOrUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '$_originUrl$trimmed';
    }
    return '$_originUrl/$trimmed';
  }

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

  // Helper to normalize relative image URLs to demo server storage
  static String fixImageUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    var formatted = url.trim();

    if (!formatted.startsWith('http://') && !formatted.startsWith('https://')) {
      if (formatted.startsWith('/')) {
        formatted = '$_originUrl$formatted';
      } else {
        formatted = '$storageUrl$formatted';
      }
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
