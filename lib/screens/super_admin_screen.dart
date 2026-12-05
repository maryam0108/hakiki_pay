import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_theme.dart';
import '../widgets/verification_logs_section.dart';

class SuperAdminScreen extends StatefulWidget {
  final bool embedded;

  const SuperAdminScreen({super.key, this.embedded = false});

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _overview;
  String _merchantSearch = '';

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  Future<void> _loadOverview() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Supabase.instance.client.rpc('get_super_admin_overview');
      if (mounted) {
        setState(() => _overview = Map<String, dynamic>.from(res as Map));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateMerchantSub(
    String userId,
    String plan,
    String status,
    int days,
  ) async {
    try {
      await Supabase.instance.client.rpc(
        'admin_update_merchant_subscription',
        params: {
          '_merchant_user_id': userId,
          '_plan': plan,
          '_status': status,
          '_days_to_extend': days,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated merchant subscription to $status ($plan)')),
        );
      }
      await _loadOverview();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Action failed: $e')),
        );
      }
    }
  }

  void _openMerchantLogs({
    String? merchantId,
    required String title,
    String? subtitle,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MerchantLogsDetailScreen(
          merchantId: merchantId,
          title: title,
          subtitle: subtitle,
        ),
      ),
    );
  }

  Widget _buildKpi(String label, String value) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.mutedFg)),
              const SizedBox(height: 6),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        ),
      );
    }

    final merchants = (_overview?['merchants'] as List?) ?? [];

    return RefreshIndicator(
      onRefresh: _loadOverview,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              _buildKpi('Total Merchants', '${_overview?['total_merchants'] ?? 0}'),
              const SizedBox(width: 10),
              _buildKpi('Active Plans', '${_overview?['active_merchants'] ?? 0}'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildKpi('Verified Payments', '${_overview?['total_verified_tx'] ?? 0}'),
              const SizedBox(width: 10),
              _buildKpi('Verified Volume', 'TZS ${_overview?['total_verified_volume'] ?? 0}'),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'INTEGRATED MERCHANTS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              color: AppTheme.mutedFg,
            ),
          ),
          const SizedBox(height: 10),
          if (merchants.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text('No merchants configured yet.', style: TextStyle(color: AppTheme.mutedFg)),
                ),
              ),
            ),
          ...merchants.map((raw) {
            final m = Map<String, dynamic>.from(raw as Map);
            final isActive = m['subscription_status'] == 'active';
            final rawExpires = m['subscription_expires_at']?.toString() ?? '';
            final expires = rawExpires.length >= 10 ? rawExpires.substring(0, 10) : rawExpires;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${m['business_name']} • Lipa #${m['lipa_namba']}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppTheme.emerald.withValues(alpha: 0.15)
                                  : Colors.redAccent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${m['subscription_plan']} • ${m['subscription_status']}'.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isActive ? AppTheme.emerald : Colors.redAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${m['email']} • Recipient: ${m['recipient_name']}',
                        style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Verified: ${m['verified_count']} tx (TZS ${m['verified_volume']}) • SMS Synced: ${m['sms_count']} • Expires: $expires',
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: AppTheme.steel1,
                        ),
                      ),
                      const Divider(height: 22, color: AppTheme.border),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => _updateMerchantSub(
                              m['user_id'].toString(),
                              'monthly',
                              'active',
                              30,
                            ),
                            child: const Text('+30d Monthly', style: TextStyle(fontSize: 12)),
                          ),
                          const SizedBox(width: 8),
                          if (isActive)
                            TextButton(
                              onPressed: () => _updateMerchantSub(
                                m['user_id'].toString(),
                                m['subscription_plan'].toString(),
                                'suspended',
                                0,
                              ),
                              child: const Text(
                                'Suspend',
                                style: TextStyle(color: Colors.redAccent, fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMerchantLogsDirectoryTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        ),
      );
    }

    final currentUid = Supabase.instance.client.auth.currentUser?.id;
    final allMerchants = ((_overview?['merchants'] as List?) ?? [])
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .toList();

    final query = _merchantSearch.trim().toLowerCase();
    final filtered = query.isEmpty
        ? allMerchants
        : allMerchants.where((m) {
            final biz = (m['business_name'] ?? '').toString().toLowerCase();
            final recip = (m['recipient_name'] ?? '').toString().toLowerCase();
            final lipa = (m['lipa_namba'] ?? '').toString().toLowerCase();
            return biz.contains(query) || recip.contains(query) || lipa.contains(query);
          }).toList();

    return RefreshIndicator(
      onRefresh: _loadOverview,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            onChanged: (v) => setState(() => _merchantSearch = v),
            decoration: const InputDecoration(
              hintText: 'Search by business, merchant name, or Lipa #...',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          // Combined All-Merchants Feed shortcut
          Card(
            child: ListTile(
              leading: Container(
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: AppTheme.emerald.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.layers_rounded, color: AppTheme.emerald, size: 20),
              ),
              title: const Text(
                'All Merchants (Combined Feed)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'View verification logs across all ${allMerchants.length} merchants',
                style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.mutedFg),
              onTap: () => _openMerchantLogs(
                merchantId: null,
                title: 'All Merchant Logs',
                subtitle: 'Combined platform feed',
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'SELECT A MERCHANT TO VIEW LOGS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              color: AppTheme.mutedFg,
            ),
          ),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No matching merchants found.',
                    style: TextStyle(color: AppTheme.mutedFg, fontSize: 13),
                  ),
                ),
              ),
            ),
          ...filtered.map((m) {
            final uid = m['user_id']?.toString() ?? '';
            final isMe = uid == currentUid;
            final business = (m['business_name'] ?? 'My Business').toString();
            final recipient = (m['recipient_name'] ?? '').toString();
            final lipa = (m['lipa_namba'] ?? '').toString();

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.secondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: const Icon(Icons.storefront_rounded, color: AppTheme.steel1, size: 19),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          business,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                      if (isMe)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.emerald.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text(
                            'YOU',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.emerald,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          recipient,
                          style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lipa #$lipa • ${m['sms_count'] ?? 0} SMS • ${m['verified_count'] ?? 0} verified',
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: AppTheme.steel1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.mutedFg),
                  onTap: () => _openMerchantLogs(
                    merchantId: uid,
                    title: business,
                    subtitle: '$recipient • Lipa #$lipa',
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabBar = const TabBar(
      indicatorColor: AppTheme.emerald,
      labelColor: AppTheme.emerald,
      unselectedLabelColor: AppTheme.mutedFg,
      tabs: [
        Tab(text: 'Overview'),
        Tab(text: 'Verification Logs'),
      ],
    );

    final tabViews = TabBarView(
      children: [
        _buildOverviewTab(),
        _buildMerchantLogsDirectoryTab(),
      ],
    );

    if (widget.embedded) {
      return DefaultTabController(
        length: 2,
        child: Column(
          children: [
            Material(
              color: AppTheme.background,
              child: tabBar,
            ),
            Expanded(child: tabViews),
          ],
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Super Admin'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadOverview,
            ),
          ],
          bottom: tabBar,
        ),
        body: tabViews,
      ),
    );
  }
}

class MerchantLogsDetailScreen extends StatelessWidget {
  final String? merchantId;
  final String title;
  final String? subtitle;

  const MerchantLogsDetailScreen({
    super.key,
    required this.merchantId,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(
                subtitle!,
                style: const TextStyle(fontSize: 11, color: AppTheme.mutedFg),
              ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: VerificationLogsSection(
          isSuperAdminView: true,
          filterMerchantId: merchantId,
          titleOverride: merchantId == null ? 'ALL MERCHANT LOGS' : 'MERCHANT LOGS',
        ),
      ),
    );
  }
}