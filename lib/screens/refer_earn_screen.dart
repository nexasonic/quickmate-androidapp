import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../login_screen.dart';
import '../models/coin_models.dart';
import '../services/auth_service.dart';
import '../services/referral_service.dart';

class ReferEarnScreen extends StatefulWidget {
  const ReferEarnScreen({super.key});

  @override
  State<ReferEarnScreen> createState() => _ReferEarnScreenState();
}

class _ReferEarnScreenState extends State<ReferEarnScreen> {
  bool _isLoading = true;
  bool _isGenerating = false;
  bool _isSharing = false;
  ReferralDashboardData? _data;

  @override
  void initState() {
    super.initState();
    if (AuthService.isLoggedIn()) {
      _loadDashboard();
    } else {
      _isLoading = false;
    }
  }

  Future<void> _loadDashboard() async {
    setState(() => _isLoading = true);
    final res = await ReferralService.fetchDashboard();
    if (!mounted) return;
    setState(() {
      _data = res;
      _isLoading = false;
    });
  }

  Future<void> _generateCode() async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    final res = await ReferralService.generateCode();
    if (!mounted) return;
    setState(() => _isGenerating = false);

    if (res.success) {
      await _loadDashboard();
      if (!mounted) return;
      AppDialogs.showToastModal(
        context,
        message: context.tr('referral_code_created'),
      );
    } else {
      AppDialogs.showToastModal(
        context,
        message: res.message,
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
    }
  }

  void _copyValue(String value, String message) {
    Clipboard.setData(ClipboardData(text: value));
    AppDialogs.showToastModal(context, message: message);
  }

  Future<void> _shareInvite(
    BuildContext originContext,
    String code,
    String? link,
  ) async {
    if (_isSharing) return;
    Rect? shareOrigin;
    final renderObject = originContext.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize && renderObject.size.width > 0) {
      shareOrigin = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    }

    setState(() => _isSharing = true);
    try {
      await ReferralService.shareReferralInvite(
        code: code,
        link: link,
        sharePositionOrigin: shareOrigin,
      );
    } catch (_) {
      if (!mounted) return;
      AppDialogs.showToastModal(
        context,
        message: context.tr('unable_to_share'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  Widget _buildGuestPromptScreen() {
    final primaryDark = AppTheme.primary(context);
    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.appBarBg(context),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.tr('refer_and_earn'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppTheme.isDark(context)
                      ? const Color(0xFF134E4A)
                      : const Color(0xFFE6F4F1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.group_add_outlined, size: 54, color: primaryDark),
              ),
              const SizedBox(height: 20),
              Text(
                context.tr('sign_in_required'),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('sign_in_refer_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppTheme.textSecondary(context)),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryDark,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  final ok = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                  if (ok == true && mounted) {
                    _loadDashboard();
                  }
                },
                child: Text(context.tr('login')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService.isLoggedIn()) {
      return _buildGuestPromptScreen();
    }

    final isDark = AppTheme.isDark(context);
    final primaryDark = AppTheme.primary(context);
    final rules = _data?.rules ?? const CoinRules();
    final code = _data?.referralCode;
    final link = _data?.referralLink;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.appBarBg(context),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.tr('refer_and_earn'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        color: primaryDark,
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: primaryDark))
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildCodeCard(context, isDark, code, link, rules),
                    if (code != null) ...[
                      const SizedBox(height: 16),
                      _buildSharePosterCard(context, code, link),
                    ],
                    const SizedBox(height: 16),
                    _buildMilestonesCard(context, rules),
                    const SizedBox(height: 16),
                    _buildStatsRow(context),
                    const SizedBox(height: 16),
                    _buildReferralsList(context),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildCodeCard(
    BuildContext context,
    bool isDark,
    String? code,
    String? link,
    CoinRules rules,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF042F2E), const Color(0xFF0F172A)]
              : [const Color(0xFF064E3B), const Color(0xFF0D9488)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('invite_friends_earn'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.trParams('refer_earn_banner_desc', {
              'firstCard': '${rules.referralFirstCardRewardCoins}',
              'verified': '${rules.referralVerifiedRewardCoins}',
            }),
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 16),
          if (code == null)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF064E3B),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _isGenerating ? null : _generateCode,
                icon: _isGenerating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded),
                label: Text(
                  context.tr('create_referral_code'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('your_referral_code'),
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        SelectableText(
                          code,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF064E3B),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _copyValue(
                      code,
                      context.trParams('referral_code_copied', {'code': code}),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text(context.tr('copy'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: Builder(
                builder: (btnCtx) => ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF064E3B),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _isSharing ? null : () => _shareInvite(btnCtx, code, link),
                  icon: _isSharing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF064E3B)),
                        )
                      : const Icon(Icons.share_rounded, size: 18),
                  label: Text(
                    context.tr('share_invite'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _copyValue(
                  ReferralService.resolveReferralLink(code, link),
                  context.tr('referral_link_copied'),
                ),
                icon: const Icon(Icons.link_rounded, size: 18),
                label: Text(context.tr('copy_invite_link')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSharePosterCard(
    BuildContext context,
    String code,
    String? link,
  ) {
    final primaryDark = AppTheme.primary(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.image_outlined, size: 18, color: primaryDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('share_invite_poster'),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Image.asset(
                ReferralService.referCoverAssetPath,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('share_poster_desc'),
            style: TextStyle(
              fontSize: 12.5,
              color: AppTheme.textSecondary(context),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Builder(
              builder: (btnCtx) => ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryDark,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isSharing ? null : () => _shareInvite(btnCtx, code, link),
                icon: const Icon(Icons.share_rounded, size: 18),
                label: Text(
                  context.tr('share_cover_and_link'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMilestonesCard(BuildContext context, CoinRules rules) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('how_it_works'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 12),
          _milestoneStep(
            context,
            '1',
            context.tr('refer_step1_title'),
            context.tr('refer_step1_desc'),
          ),
          const SizedBox(height: 10),
          _milestoneStep(
            context,
            '2',
            context.trParams('refer_step2_title', {
              'coins': '${rules.referralFirstCardRewardCoins}',
            }),
            context.trParams('refer_step2_desc', {
              'coins': '${rules.referralFirstCardRewardCoins}',
            }),
          ),
          const SizedBox(height: 10),
          _milestoneStep(
            context,
            '3',
            context.trParams('refer_step3_title', {
              'verifiedCoins': '${rules.referralVerifiedRewardCoins}',
            }),
            context.trParams('refer_step3_desc', {
              'verifiedCoins': '${rules.referralVerifiedRewardCoins}',
              'userCoins': '${rules.verificationRewardCoins}',
            }),
          ),
        ],
      ),
    );
  }

  Widget _milestoneStep(BuildContext context, String step, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: AppTheme.primary(context),
          child: Text(
            step,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(BuildContext context) {
    final invited = _data?.totalInvited ?? 0;
    final firstCards = _data?.firstCardCount ?? 0;
    final verified = _data?.verifiedCount ?? 0;
    final earned = _data?.totalCoinsEarned ?? 0;

    return Row(
      children: [
        _statBox(context, context.tr('invited'), '$invited'),
        const SizedBox(width: 8),
        _statBox(context, context.tr('cards_posted'), '$firstCards'),
        const SizedBox(width: 8),
        _statBox(context, context.tr('kyc_verified'), '$verified'),
        const SizedBox(width: 8),
        _statBox(context, context.tr('earned'), '$earned'),
      ],
    );
  }

  Widget _statBox(BuildContext context, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border(context)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary(context),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(fontSize: 10.5, color: AppTheme.textSecondary(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReferralsList(BuildContext context) {
    final list = _data?.referrals ?? [];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('your_referrals'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  context.tr('no_referrals_yet'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary(context)),
                ),
              ),
            )
          else
            Column(
              children: list.map((item) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.background(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.border(context)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppTheme.primary(context).withValues(alpha: 0.15),
                        child: Text(
                          item.referredUserName.isNotEmpty
                              ? item.referredUserName[0].toUpperCase()
                              : 'U',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.referredUserName,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _milestoneChip(
                                  item.firstCardRewarded
                                      ? context.trParams('first_card_coins_badge', {
                                          'coins': '${item.firstCardCoinsAwarded}',
                                        })
                                      : context.tr('pending_card'),
                                  item.firstCardRewarded,
                                ),
                                _milestoneChip(
                                  item.verifiedRewarded
                                      ? context.trParams('kyc_coins_badge', {
                                          'coins': '${item.verifiedCoinsAwarded}',
                                        })
                                      : context.tr('pending_kyc'),
                                  item.verifiedRewarded,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '+${item.totalCoins}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppTheme.primary(context),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _milestoneChip(String label, bool done) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFDCFCE7) : Colors.grey.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: done ? const Color(0xFF166534) : Colors.grey.shade600,
        ),
      ),
    );
  }
}
