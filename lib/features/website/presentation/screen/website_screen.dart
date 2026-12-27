import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jan_ghani_final/core/routes/accountant_router.dart';
import 'package:jan_ghani_final/features/accountant/authentication/domain/entities/accountant_user_entity.dart';
import 'package:jan_ghani_final/features/accountant/authentication/presentation/providers/accoutant_session_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/website_content.dart';
import '../../data/website_strings.dart';
import '../widget/installment_section.dart';
import '../widget/website_login_dialog.dart';
import '../widget/website_sections.dart';

/// Jan Ghani public website (static) — URL: `/`
///
/// Koi backend / form submit nahi: installment calculator browser mein
/// hisaab karta hai, "Contact" WhatsApp / phone kholta hai (website_content.dart).
/// Khulte hi (logged out ho to) login popup aata hai — accountant / customer
/// apne account mein ja sakein. Popup band karke website dekh sakte hain.
/// Language (English / اردو / پښتو) navbar se badalti hai aur browser mein
/// yaad rehti hai; Urdu / Pashto par poora page right-to-left.
class WebsiteScreen extends ConsumerStatefulWidget {
  const WebsiteScreen({super.key});

  @override
  ConsumerState<WebsiteScreen> createState() => _WebsiteScreenState();
}

class _WebsiteScreenState extends ConsumerState<WebsiteScreen> {
  final _scrollCtrl = ScrollController();
  final _sectionKeys = {
    for (final s in WebsiteSection.values) s: GlobalKey(),
  };
  bool _dialogOpen = false;
  bool _scrolled = false;
  WebsiteLang _lang = WebsiteLang.ur;

  static const _langKey = 'website_lang';

  static bool get _hasWhatsApp => WebsiteContent.whatsapp.isNotEmpty;
  static bool get _hasPhone => WebsiteContent.phone.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      final scrolled = _scrollCtrl.offset > 8;
      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(currentUserProvider) == null) _openLogin();
    });
    _loadLang();
  }

  Future<void> _loadLang() async {
    final saved = (await SharedPreferences.getInstance()).getString(_langKey);
    final lang = WebsiteLang.values.where((l) => l.name == saved).firstOrNull;
    if (lang != null && mounted) setState(() => _lang = lang);
  }

  Future<void> _setLang(WebsiteLang lang) async {
    setState(() => _lang = lang);
    await (await SharedPreferences.getInstance())
        .setString(_langKey, lang.name);
  }

  /// Urdu ke liye Nastaliq (asli Urdu khat), Pashto ke liye Naskh.
  /// Poppins mein Arabic-script huroof nahi hote.
  ThemeData _theme(BuildContext context) {
    final theme = Theme.of(context);
    if (!_lang.rtl) return theme;
    final urdu = _lang == WebsiteLang.ur;
    TextTheme font(TextTheme t) => urdu
        ? _withHeight(GoogleFonts.notoNastaliqUrduTextTheme(t), 1.9)
        : GoogleFonts.notoNaskhArabicTextTheme(t);
    return theme.copyWith(
      textTheme: font(theme.textTheme),
      primaryTextTheme: font(theme.primaryTextTheme),
    );
  }

  /// Nastaliq ke lambay ascenders/descenders ke liye extra line height.
  TextTheme _withHeight(TextTheme t, double h) => t.copyWith(
        displayLarge: t.displayLarge?.copyWith(height: h),
        displayMedium: t.displayMedium?.copyWith(height: h),
        displaySmall: t.displaySmall?.copyWith(height: h),
        headlineLarge: t.headlineLarge?.copyWith(height: h),
        headlineMedium: t.headlineMedium?.copyWith(height: h),
        headlineSmall: t.headlineSmall?.copyWith(height: h),
        titleLarge: t.titleLarge?.copyWith(height: h),
        titleMedium: t.titleMedium?.copyWith(height: h),
        titleSmall: t.titleSmall?.copyWith(height: h),
        bodyLarge: t.bodyLarge?.copyWith(height: h),
        bodyMedium: t.bodyMedium?.copyWith(height: h),
        bodySmall: t.bodySmall?.copyWith(height: h),
        labelLarge: t.labelLarge?.copyWith(height: h),
        labelMedium: t.labelMedium?.copyWith(height: h),
        labelSmall: t.labelSmall?.copyWith(height: h),
      );

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _openLogin() async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    await showWebsiteLoginDialog(context);
    _dialogOpen = false;
  }

  void _goToAccount(AccountantUserEntity user) =>
      context.go(accountantHomeFor(user, mode: ref.read(sessionProvider).mode));

  void _scrollTo(WebsiteSection section) {
    final ctx = _sectionKeys[section]!.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
    );
  }

  void _openWhatsApp([String? message]) {
    launchUrl(
      Uri.https('wa.me', '/${WebsiteContent.whatsapp}',
          message == null ? null : {'text': message}),
      mode: LaunchMode.externalApplication,
    );
  }

  void _call() => launchUrl(Uri(scheme: 'tel', path: WebsiteContent.phone));

  /// WhatsApp → warna phone call.
  void _contact([String? message]) {
    if (_hasWhatsApp) {
      _openWhatsApp(message);
    } else if (_hasPhone) {
      _call();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Popup se login hua → popup band, seedha account mein.
    ref.listen<AccountantUserEntity?>(currentUserProvider, (prev, next) {
      if (prev != null || next == null) return;
      if (_dialogOpen) Navigator.of(context, rootNavigator: true).pop();
      _goToAccount(next);
    });

    final user = ref.watch(currentUserProvider);
    final onAccount = user == null ? _openLogin : () => _goToAccount(user);
    final t = _lang.text;
    final accountLabel = user == null ? t.login : t.myAccount;
    final mobile = MediaQuery.of(context).size.width < 900;

    return WebsiteLocale(
      lang: _lang,
      onChanged: _setLang,
      child: Directionality(
        textDirection: _lang.direction,
        child: Theme(
          data: _theme(context),
          child: _page(user, accountLabel, onAccount, mobile),
        ),
      ),
    );
  }

  Widget _page(AccountantUserEntity? user, String accountLabel,
      VoidCallback onAccount, bool mobile) {
    return Scaffold(
      backgroundColor: WebsiteColors.page,
      endDrawer: mobile
          ? WebsiteDrawer(
              accountLabel: accountLabel,
              onAccount: onAccount,
              onSection: _scrollTo,
            )
          : null,
      body: Column(
        children: [
          WebsiteNavBar(
            mobile: mobile,
            scrolled: _scrolled,
            accountLabel: accountLabel,
            onAccount: onAccount,
            onSection: _scrollTo,
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollCtrl,
              child: Column(
                children: [
                  HeroSection(
                    key: _sectionKeys[WebsiteSection.home],
                    mobile: mobile,
                    onInstallments: () =>
                        _scrollTo(WebsiteSection.installments),
                    onContact: _contact,
                  ),
                  InstallmentSection(
                    key: _sectionKeys[WebsiteSection.installments],
                    mobile: mobile,
                    onContact: _contact,
                    onGetInstallment: _contact,
                  ),
                  BranchesSection(
                    key: _sectionKeys[WebsiteSection.branches],
                    mobile: mobile,
                    onContact: _contact,
                  ),
                  WebsiteFooter(mobile: mobile, onSection: _scrollTo),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
