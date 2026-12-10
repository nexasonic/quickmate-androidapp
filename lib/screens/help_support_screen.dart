import 'package:flutter/material.dart';
import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../home_screen.dart';
import '../services/auth_service.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  static const List<String> _supportSubjects = [
    'General Inquiry',
    'Customer Support & Assistance',
    'Business & Partnerships',
    'Feedback & Suggestions',
    'Report an Issue',
  ];

  static const Map<String, String> _supportSubjectKeys = {
    'General Inquiry': 'support_subj_general',
    'Customer Support & Assistance': 'support_subj_customer',
    'Business & Partnerships': 'support_subj_business',
    'Feedback & Suggestions': 'support_subj_feedback',
    'Report an Issue': 'support_subj_issue',
  };

  static const List<String> _deletionReasons = [
    'No longer need QuickMate',
    'Found an alternative platform',
    'Privacy or data concerns',
    'Too many emails or notifications',
    'Technical issues or bugs',
    'Other',
  ];

  static const Map<String, String> _deletionReasonKeys = {
    'No longer need QuickMate': 'del_reason_no_longer_need',
    'Found an alternative platform': 'del_reason_alternative',
    'Privacy or data concerns': 'del_reason_privacy',
    'Too many emails or notifications': 'del_reason_emails',
    'Technical issues or bugs': 'del_reason_bugs',
    'Other': 'other',
  };

  List<Map<String, String>> _getFaqs(BuildContext context) => [
        {
          'question': context.tr('faq_q1'),
          'answer': context.tr('faq_a1'),
        },
        {
          'question': context.tr('faq_q2'),
          'answer': context.tr('faq_a2'),
        },
        {
          'question': context.tr('faq_q3'),
          'answer': context.tr('faq_a3'),
        },
        {
          'question': context.tr('faq_q4'),
          'answer': context.tr('faq_a4'),
        },
        {
          'question': context.tr('faq_q5'),
          'answer': context.tr('faq_a5'),
        },
      ];

  InputDecoration _modalInputDecoration(BuildContext context, Color accent, String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: AppTheme.textSecondary(context), fontSize: 13),
      filled: true,
      fillColor: AppTheme.inputFill(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppTheme.border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }

  Future<void> _openContactSupportModal() async {
    final user = AuthService.getStoredUser();
    final nameController = TextEditingController(text: user?.name ?? '');
    final emailController = TextEditingController(text: user?.email ?? '');
    final messageController = TextEditingController();

    String selectedSubject = _supportSubjects.first;
    bool isSending = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        final primaryDark = AppTheme.primary(dialogContext);

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Dialog(
              backgroundColor: AppTheme.surface(ctx),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: primaryDark.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.support_agent_rounded, color: primaryDark, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('contact_support'),
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary(ctx),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'support@nexasonic.com',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary(ctx),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: isSending ? null : () => Navigator.pop(dialogContext),
                            icon: Icon(Icons.close_rounded, color: AppTheme.textSecondary(ctx)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      if (errorMsg != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            errorMsg!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],

                      Text(
                        ctx.tr('your_name_req'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary(ctx)),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameController,
                        style: TextStyle(color: AppTheme.textPrimary(ctx), fontSize: 14),
                        decoration: _modalInputDecoration(ctx, primaryDark, ctx.tr('enter_your_name_hint')),
                      ),
                      const SizedBox(height: 12),

                      Text(
                        ctx.tr('your_email_req'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary(ctx)),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: TextStyle(color: AppTheme.textPrimary(ctx), fontSize: 14),
                        decoration: _modalInputDecoration(ctx, primaryDark, ctx.tr('enter_your_email_hint')),
                      ),
                      const SizedBox(height: 12),

                      Text(
                        ctx.tr('subject_reason_req'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary(ctx)),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedSubject,
                        dropdownColor: AppTheme.surface(ctx),
                        style: TextStyle(color: AppTheme.textPrimary(ctx), fontSize: 14),
                        decoration: _modalInputDecoration(ctx, primaryDark, ctx.tr('select_reason')),
                        isExpanded: true,
                        items: _supportSubjects
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  ctx.tr(_supportSubjectKeys[s] ?? s),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isSending
                            ? null
                            : (val) {
                                if (val != null) {
                                  setModalState(() => selectedSubject = val);
                                }
                              },
                      ),
                      const SizedBox(height: 12),

                      Text(
                        ctx.tr('message_req'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary(ctx)),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: messageController,
                        maxLines: 4,
                        style: TextStyle(color: AppTheme.textPrimary(ctx), fontSize: 14),
                        decoration: _modalInputDecoration(ctx, primaryDark, context.tr('describe_issue_hint')),
                      ),
                      const SizedBox(height: 18),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isSending ? null : () => Navigator.pop(dialogContext),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                side: BorderSide(color: AppTheme.border(ctx)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              child: Text(
                                context.tr('cancel'),
                                style: TextStyle(color: AppTheme.textPrimary(ctx), fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isSending
                                  ? null
                                  : () async {
                                      final name = nameController.text.trim();
                                      final email = emailController.text.trim();
                                      final message = messageController.text.trim();
                                      final emailOk = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

                                      if (name.isEmpty || !emailOk || message.isEmpty) {
                                        setModalState(() {
                                          errorMsg = ctx.tr('val_valid_name_email_msg');
                                        });
                                        return;
                                      }

                                      setModalState(() {
                                        isSending = true;
                                        errorMsg = null;
                                      });

                                      final res = await AuthService.submitContactSupport(
                                        name: name,
                                        email: email,
                                        subject: selectedSubject,
                                        message: message,
                                      );

                                      if (!ctx.mounted) return;
                                      if (res.success) {
                                        Navigator.pop(dialogContext);
                                        if (!mounted) return;
                                        AppDialogs.showToastModal(
                                          context,
                                          message: res.message.isNotEmpty
                                              ? res.message
                                              : context.tr('support_query_submitted'),
                                        );
                                      } else {
                                        setModalState(() {
                                          isSending = false;
                                          errorMsg = res.message.isNotEmpty
                                              ? res.message
                                              : ctx.tr('failed_send_support_msg');
                                        });
                                      }
                                    },
                              icon: isSending
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.send_rounded, color: Colors.white, size: 17),
                              label: Text(
                                isSending ? ctx.tr('sending') : ctx.tr('send_message'),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryDark,
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    Future.delayed(const Duration(milliseconds: 350), () {
      nameController.dispose();
      emailController.dispose();
      messageController.dispose();
    });
  }

  Future<void> _openDeleteAccountModal() async {
    final detailsController = TextEditingController();
    String selectedReason = _deletionReasons.first;
    bool confirmed = false;
    bool isDeleting = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Dialog(
              backgroundColor: AppTheme.surface(ctx),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.delete_forever_rounded, color: Color(0xFFEF4444), size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ctx.tr('delete_your_account_q'),
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary(ctx),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  ctx.tr('everything_deleted_warning'),
                                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(ctx)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: isDeleting ? null : () => Navigator.pop(dialogContext),
                            icon: Icon(Icons.close_rounded, color: AppTheme.textSecondary(ctx)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          ctx.tr('delete_account_full_warning'),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color: AppTheme.isDark(ctx) ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      if (errorMsg != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            errorMsg!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],

                      Text(
                        ctx.tr('reason_delete_account_req'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary(ctx)),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedReason,
                        dropdownColor: AppTheme.surface(ctx),
                        style: TextStyle(color: AppTheme.textPrimary(ctx), fontSize: 14),
                        decoration: _modalInputDecoration(ctx, const Color(0xFFEF4444), ctx.tr('select_reason')),
                        isExpanded: true,
                        items: _deletionReasons
                            .map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text(
                                  ctx.tr(_deletionReasonKeys[r] ?? r),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isDeleting
                            ? null
                            : (val) {
                                if (val != null) {
                                  setModalState(() => selectedReason = val);
                                }
                              },
                      ),
                      const SizedBox(height: 12),

                      Text(
                        ctx.tr('additional_details_optional'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary(ctx)),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: detailsController,
                        maxLines: 3,
                        style: TextStyle(color: AppTheme.textPrimary(ctx), fontSize: 14),
                        decoration: _modalInputDecoration(ctx, const Color(0xFFEF4444), ctx.tr('tell_us_why_leaving')),
                      ),
                      const SizedBox(height: 12),

                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: isDeleting ? null : () => setModalState(() => confirmed = !confirmed),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.inputFill(ctx),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.border(ctx)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: Checkbox(
                                  value: confirmed,
                                  activeColor: const Color(0xFFEF4444),
                                  onChanged: isDeleting
                                      ? null
                                      : (val) => setModalState(() => confirmed = val ?? false),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  ctx.tr('confirm_delete_checkbox'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textPrimary(ctx),
                                    height: 1.35,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isDeleting ? null : () => Navigator.pop(dialogContext),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                side: BorderSide(color: AppTheme.border(ctx)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              child: Text(
                                context.tr('cancel'),
                                style: TextStyle(color: AppTheme.textPrimary(ctx), fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: (!confirmed || isDeleting)
                                  ? null
                                  : () async {
                                      setModalState(() {
                                        isDeleting = true;
                                        errorMsg = null;
                                      });

                                      final res = await AuthService.deleteAccount(
                                        reason: selectedReason,
                                        details: detailsController.text,
                                      );

                                      if (!ctx.mounted) return;
                                      if (res.success) {
                                        Navigator.pop(dialogContext);
                                        if (!mounted) return;
                                        Navigator.pushAndRemoveUntil(
                                          context,
                                          MaterialPageRoute(builder: (_) => const HomeScreen()),
                                          (route) => false,
                                        );
                                          AppDialogs.showToastModal(
                                            context,
                                            message: res.message.isNotEmpty
                                                ? res.message
                                                : context.tr('account_permanently_deleted'),
                                          );
                                        } else {
                                          setModalState(() {
                                            isDeleting = false;
                                            errorMsg = res.message.isNotEmpty
                                                ? res.message
                                                : ctx.tr('could_not_delete_account');
                                          });
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEF4444),
                                  disabledBackgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.45),
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: isDeleting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Text(
                                        ctx.tr('delete_forever'),
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                      ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    Future.delayed(const Duration(milliseconds: 350), () {
      detailsController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final primaryDark = AppTheme.primary(context);
    final isLoggedIn = AuthService.isLoggedIn();

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.appBarBg(context),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.tr('help_support'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.delayed(const Duration(milliseconds: 400));
          if (mounted) setState(() {});
        },
        color: primaryDark,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // FAQs Section
              Text(
                context.tr('faq'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryDark,
                ),
              ),
              const SizedBox(height: 12),

              Container(
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.border(context)),
                ),
                child: Theme(
                  data: Theme.of(context).copyWith(
                    cardColor: AppTheme.surface(context),
                    dividerColor: Colors.transparent,
                  ),
                  child: ExpansionPanelList.radio(
                    elevation: 0,
                    expandedHeaderPadding: EdgeInsets.zero,
                    children: _getFaqs(context).map((faq) {
                      return ExpansionPanelRadio(
                        value: faq['question']!,
                        headerBuilder: (context, isExpanded) {
                          return ListTile(
                            title: Text(
                              faq['question']!,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                          );
                        },
                        body: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Text(
                            faq['answer']!,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary(context),
                              height: 1.4,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Contact Support Button Card
              Text(
                context.tr('contact_support'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryDark,
                ),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(color: AppTheme.border(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primaryDark.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.email_outlined, color: primaryDark, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr('have_question_prompt'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.tr('email_us_directly'),
                                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(context)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _openContactSupportModal,
                        icon: const Icon(Icons.support_agent_rounded, color: Colors.white, size: 19),
                        label: Text(
                          context.tr('contact_support'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryDark,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (isLoggedIn) ...[
                const SizedBox(height: 24),
                Text(
                  context.tr('account_management'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFEF4444),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface(context),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('delete_account'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary(context),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.tr('delete_account_desc'),
                                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(context)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: _openDeleteAccountModal,
                          icon: const Icon(Icons.delete_forever_rounded, color: Colors.white, size: 19),
                          label: Text(
                            context.tr('delete_account'),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEF4444),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
