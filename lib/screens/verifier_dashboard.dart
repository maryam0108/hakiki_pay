// Dedicated dashboard managing the real-time listener, 15s cron sweep, manual paste dialog, and bottom navigation

import 'dart:async';
import 'dart:io' show Platform;
import 'package:another_telephony/telephony.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_theme.dart';
import '../services/background_sms_handler.dart';
import '../services/selcom_parser.dart';
import '../widgets/verification_logs_section.dart';
import 'developer_guide_screen.dart';
import 'merchant_config_screen.dart';
import 'super_admin_screen.dart';

class VerifierDashboard extends StatefulWidget {
  const VerifierDashboard({super.key});

  @override
  State<VerifierDashboard> createState() => _VerifierDashboardState();
}

class _VerifierDashboardState extends State<VerifierDashboard> {
  final Telephony? telephony = Platform.isAndroid ? Telephony.instance : null;
  Timer? _cronTimer;
  bool _isSyncing = false;
  bool _listenerActive = false;
  DateTime? _lastSweepAt;
  bool _isSuperAdmin = false;
  int _logRefreshTick = 0;
  int _currentTab = 0;
  final GlobalKey<DeveloperGuideScreenState> _guideScreenKey = GlobalKey<DeveloperGuideScreenState>();

  Map<String, dynamic>? _merchantProfile;
  bool _loadingProfile = true;

  String get _configuredLipa => _merchantProfile?['lipa_namba']?.toString() ?? '';
  String get _configuredRecipient => _merchantProfile?['recipient_name']?.toString() ?? '';
  String get _businessName => _merchantProfile?['business_name']?.toString() ?? 'Unconfigured';

  @override
  void initState() {
    super.initState();
    _initDashboard();
  }

  @override
  void dispose() {
    _cronTimer?.cancel();
    super.dispose();
  }

  void _refreshLogs() {
    if (mounted) setState(() => _logRefreshTick++);
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 3)),
    );
  }

  Future<void> _saveLocalLog({
    required String source,
    required String outcome,
    required String summary,
    required String message,
    String? errorCode,
    String? hint,
    String? rawSms,
    SelcomPaymentSms? parsed,
  }) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      await Supabase.instance.client.from('verification_logs').insert({
        'merchant_id': user.id,
        'merchant_lipa_namba': _configuredLipa,
        'business_name': _businessName,
        'source': source,
        'outcome': outcome,
        'error_code': errorCode,
        'summary': summary,
        'message': message,
        'hint': hint,
        'raw_sms_body': rawSms,
        'parsed_amount': parsed?.amount,
        'parsed_reference': parsed?.reference,
        'parsed_sender_name': parsed?.senderName,
        'parsed_sender_phone': parsed?.rawPhone,
        'parsed_channel': parsed?.channel,
      });
      _refreshLogs();
    } catch (_) {}
  }

  Future<void> _initDashboard() async {
    await _loadMerchantProfile();
    if (Platform.isAndroid) {
      await _initAndroidSmsListeners();
    } else {
      _showToast('iOS Mode: Use Paste SMS to test or verify.');
    }
  }

  Future<void> _loadMerchantProfile() async {
    setState(() => _loadingProfile = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      // 1. Attempt to claim super admin (promotes the first user automatically)
      try {
        await Supabase.instance.client.rpc('claim_super_admin');
      } catch (_) {}

      // 2. Check if current user has super_admin role
      final adminCheck = await Supabase.instance.client.rpc('has_role', params: {
        '_user_id': user.id,
        '_role': 'super_admin',
      });
      if (mounted) setState(() => _isSuperAdmin = adminCheck == true);

      // 3. Load merchant profile data
      final data = await Supabase.instance.client
          .from('merchant_profiles')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (data != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('merchant_lipa_namba', data['lipa_namba'] ?? '');
        await prefs.setString('merchant_recipient_name', data['recipient_name'] ?? '');
        if (mounted) setState(() => _merchantProfile = data);
      }
    } catch (e) {
      _showToast('Profile load warning: $e');
    } finally {
      if (mounted) setState(() => _loadingProfile = false);
      _refreshLogs();
    }
  }

  void _handleConfigSaved(Map<String, dynamic> updated) {
    setState(() {
      _merchantProfile = updated;
      _currentTab = 0;
    });
    if (Platform.isAndroid) _sweepInbox();
    _refreshLogs();
  }

  Future<void> _initAndroidSmsListeners() async {
    final granted = await telephony?.requestPhoneAndSmsPermissions ?? false;
    if (!granted) {
      _showToast('SMS Permissions denied. Grant SMS permissions in Android Settings.');
      return;
    }

    telephony!.listenIncomingSms(
      onNewMessage: (SmsMessage message) {
        _processSms(message.address, message.body, source: 'LIVE');
      },
      onBackgroundMessage: backgroundSmsHandler,
    );

    setState(() => _listenerActive = true);
    _showToast('✅ Listening for "Selcom" & "Selcom Pesa" SMS.');

    await _sweepInbox();
    _cronTimer = Timer.periodic(const Duration(seconds: 15), (_) => _sweepInbox());
  }

  Future<void> _sweepInbox() async {
    if (!Platform.isAndroid || _isSyncing || telephony == null) return;
    if (_configuredLipa.isEmpty) return;

    setState(() => _isSyncing = true);
    try {
      final messages = await telephony!.getInboxSms(
        columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );

      for (final msg in messages.take(30)) {
        await _processSms(msg.address, msg.body, source: 'CRON');
      }
      if (mounted) setState(() => _lastSweepAt = DateTime.now());
    } catch (e) {
      _showToast('Sweep error: $e');
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _processSms(String? sender, String? body, {required String source}) async {
    if (_configuredLipa.isEmpty) {
      if (source == 'MANUAL') {
        _showToast('Configure your Lipa Namba in Config before verifying.');
      }
      return;
    }

    final parsed = SelcomPaymentSms.tryParse(sender, body);
    if (parsed == null) {
      if (source == 'MANUAL') {
        await _saveLocalLog(
          source: source,
          outcome: 'ignored',
          errorCode: 'PARSE_FAILED',
          summary: 'Could not parse pasted SMS',
          message: 'The pasted text did not match the multi-line "Selcom Pay" format (with TZS amount & TransID) or single-line "Selcom Pesa" format.',
          hint: 'Copy the Sample Test SMS from the Developer Guide without deleting the Selcom Pay, TZS, or TransID lines.',
          rawSms: body,
        );
      }
      return;
    }

    if (!parsed.matchesMerchant(
      configuredLipaNamba: _configuredLipa,
      configuredRecipientName: _configuredRecipient,
    )) {
      if (source == 'MANUAL') {
        await _saveLocalLog(
          source: source,
          outcome: 'ignored',
          errorCode: 'MERCHANT_MISMATCH',
          summary: 'Ignored SMS: Lipa Namba or Recipient mismatch',
          message:
              'SMS Merchant# "${parsed.merchantNumber ?? "?"}" vs configured "$_configuredLipa" | '
              'Recipient "${parsed.recipientName ?? "?"}" vs configured "$_configuredRecipient".',
          hint: 'Confirm both Lipa Namba and Line 2 Recipient Name in your SMS match your Merchant Configuration.',
          rawSms: body,
          parsed: parsed,
        );
      }
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final syncedRefs = prefs.getStringList('synced_refs') ?? [];

    if (source == 'CRON' && syncedRefs.contains(parsed.reference)) {
      return;
    }

    try {
      final result = await Supabase.instance.client.rpc(
        'record_and_match_selcom_sms',
        params: {
          '_reference': parsed.reference,
          '_selcom_ref': parsed.selcomRef,
          '_amount': parsed.amount,
          '_sender_name': parsed.senderName,
          '_channel': parsed.channel,
          '_sender_phone': parsed.rawPhone,
          '_phone_prefix3': parsed.phonePrefix3,
          '_phone_last4': parsed.phoneLast4,
          '_tx_timestamp': parsed.transactionTime,
          '_source': source,
          '_raw_sms': body,
        },
      );

      final isConfigError = result is Map &&
          (result['error_code'] == 'MERCHANT_NOT_CONFIGURED' ||
              result['error_code'] == 'UNAUTHENTICATED');

      if (!isConfigError && !syncedRefs.contains(parsed.reference)) {
        syncedRefs.add(parsed.reference);
        await prefs.setStringList('synced_refs', syncedRefs);
      }

      _refreshLogs();
    } catch (e) {
      await _saveLocalLog(
        source: source,
        outcome: 'error',
        errorCode: 'SYNC_ERROR',
        summary: 'Sync error (${parsed.reference})',
        message: e.toString(),
        hint: 'Check your internet connection and tap Sweep Now to retry.',
        rawSms: body,
        parsed: parsed,
      );
    }
  }

  Future<void> _showManualPasteDialog() async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Test / Paste Selcom SMS'),
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'Paste a Selcom Pay or Selcom Pesa SMS here...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = ctrl.text;
              Navigator.pop(ctx);
              _processSms('Selcom', text, source: 'MANUAL');
            },
            child: const Text('Parse & Verify'),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    final hasConfig = _configuredLipa.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_loadingProfile && !hasConfig)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.amber),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Set up your Selcom Lipa Namba & Recipient Name to start verifying transactions.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => setState(() => _currentTab = 2),
                    child: const Text('Configure'),
                  ),
                ],
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.circle,
                              size: 10,
                              color: (_listenerActive && hasConfig)
                                  ? AppTheme.emerald
                                  : Colors.amber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                hasConfig
                                    ? '$_businessName • Lipa #$_configuredLipa'
                                    : 'Awaiting Merchant Setup',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _currentTab = 2),
                        child: const Text(
                          'Edit',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.steel1,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (hasConfig) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Recipient: $_configuredRecipient',
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        color: AppTheme.mutedFg,
                      ),
                    ),
                  ],
                  if (Platform.isAndroid) ...[
                    const Divider(height: 22, color: AppTheme.border),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _lastSweepAt != null
                                ? 'Last sweep: ${_lastSweepAt!.toLocal().toString().substring(11, 19)}'
                                : '15s inbox cron active',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.mutedFg,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: (_isSyncing || !hasConfig) ? null : _sweepInbox,
                          icon: const Icon(Icons.sync_rounded, size: 16),
                          label: Text(_isSyncing ? 'Scanning...' : 'Sweep Now'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: VerificationLogsSection(
              isSuperAdminView: false,
              refreshTrigger: _logRefreshTick,
            ),
          ),
        ],
      ),
    );
  }

  String _appBarTitle() {
    switch (_currentTab) {
      case 1:
        return 'Integration & Testing Guide';
      case 2:
        return 'Merchant Config';
      case 3:
        return 'Super Admin';
      default:
        return 'HakikiPay';
    }
  }

  @override
  Widget build(BuildContext context) {
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      const NavigationDestination(
        icon: Icon(Icons.menu_book_outlined),
        selectedIcon: Icon(Icons.menu_book_rounded),
        label: 'Guide',
      ),
      const NavigationDestination(
        icon: Icon(Icons.tune_outlined),
        selectedIcon: Icon(Icons.tune_rounded),
        label: 'Config',
      ),
      if (_isSuperAdmin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings_rounded),
          label: 'Admin',
        ),
    ];

    final activeIndex =
        _currentTab >= destinations.length ? 0 : _currentTab;

    Widget currentBody;
    switch (activeIndex) {
      case 1:
        currentBody = DeveloperGuideScreen(
          key: _guideScreenKey,
          merchantProfile: _merchantProfile,
          embedded: true,
        );
        break;
      case 2:
        currentBody = MerchantConfigScreen(
          key: ValueKey(_merchantProfile?['updated_at'] ?? 'config'),
          initialProfile: _merchantProfile,
          embedded: true,
          onSaved: _handleConfigSaved,
          onOpenGuide: () => setState(() => _currentTab = 1),
        );
        break;
      case 3:
        currentBody = const SuperAdminScreen(embedded: true);
        break;
      default:
        currentBody = _buildHomeTab();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _appBarTitle(),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (activeIndex == 0)
            TextButton.icon(
              onPressed: _showManualPasteDialog,
              icon: const Icon(Icons.paste_rounded, size: 17),
              label: const Text('Test SMS', style: TextStyle(fontSize: 12)),
            ),
          if (activeIndex == 1)
            IconButton(
              icon: const Icon(Icons.share_rounded, size: 20),
              tooltip: 'Copy Full Guide to Share',
              onPressed: () => _guideScreenKey.currentState?.copyFullGuide(),
            ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20),
            tooltip: 'Sign out',
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: currentBody,
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: AppTheme.card,
          indicatorColor: AppTheme.emerald.withValues(alpha: 0.16),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              size: 22,
              color: selected ? AppTheme.emerald : AppTheme.mutedFg,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.emerald : AppTheme.mutedFg,
            );
          }),
        ),
        child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.border)),
          ),
          child: NavigationBar(
            height: 66,
            selectedIndex: activeIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (idx) => setState(() => _currentTab = idx),
            destinations: destinations,
          ),
        ),
      ),
    );
  }
}