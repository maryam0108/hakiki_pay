import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_theme.dart';

typedef VerificationLog = Map<String, dynamic>;
enum LogDatePreset { today, last7Days, last30Days, all, custom }

class VerificationLogsSection extends StatefulWidget {
  final bool isSuperAdminView;
  final String? filterMerchantId;
  final String? titleOverride;
  final int refreshTrigger;

  const VerificationLogsSection({
    super.key,
    this.isSuperAdminView = false,
    this.filterMerchantId,
    this.titleOverride,
    this.refreshTrigger = 0,
  });

  @override
  State<VerificationLogsSection> createState() =>
      _VerificationLogsSectionState();
}

class _VerificationLogsSectionState extends State<VerificationLogsSection> {
  List<VerificationLog> _logs = [];
  bool _loading = true;
  String? _loadError;

  LogDatePreset _datePreset = LogDatePreset.today;
  DateTimeRange? _customRange;
  String _selectedOutcome = 'all';

  @override
  void initState() {
    super.initState();
    _fetchLogs();
  }

  @override
  void didUpdateWidget(covariant VerificationLogsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger ||
        oldWidget.filterMerchantId != widget.filterMerchantId) {
      _fetchLogs();
    }
  }

  ({DateTime? startUtc, DateTime? endUtc}) _resolveDateBounds() {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    switch (_datePreset) {
      case LogDatePreset.today:
        return (startUtc: startOfToday.toUtc(), endUtc: endOfToday.toUtc());
      case LogDatePreset.last7Days:
        return (
          startUtc: startOfToday.subtract(const Duration(days: 6)).toUtc(),
          endUtc: endOfToday.toUtc(),
        );
      case LogDatePreset.last30Days:
        return (
          startUtc: startOfToday.subtract(const Duration(days: 29)).toUtc(),
          endUtc: endOfToday.toUtc(),
        );
      case LogDatePreset.custom:
        final range = _customRange;
        if (range == null) return (startUtc: null, endUtc: null);
        final start = DateTime(
          range.start.year,
          range.start.month,
          range.start.day,
        );
        final end = DateTime(
          range.end.year,
          range.end.month,
          range.end.day,
          23,
          59,
          59,
          999,
        );
        return (startUtc: start.toUtc(), endUtc: end.toUtc());
      case LogDatePreset.all:
        return (startUtc: null, endUtc: null);
    }
  }

  Future<void> _fetchLogs() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final client = Supabase.instance.client;
      var query = client.from('verification_logs').select();

      if (widget.filterMerchantId != null &&
          widget.filterMerchantId!.isNotEmpty) {
        query = query.eq('merchant_id', widget.filterMerchantId!);
      } else if (!widget.isSuperAdminView) {
        final uid = client.auth.currentUser?.id;
        if (uid == null) {
          if (mounted) setState(() => _loading = false);
          return;
        }
        query = query.eq('merchant_id', uid);
      }

      if (_selectedOutcome != 'all') {
        query = query.eq('outcome', _selectedOutcome);
      }

      final bounds = _resolveDateBounds();
      if (bounds.startUtc != null) {
        query = query.gte('created_at', bounds.startUtc!.toIso8601String());
      }
      if (bounds.endUtc != null) {
        query = query.lte('created_at', bounds.endUtc!.toIso8601String());
      }

      final rows = await query.order('created_at', ascending: false).limit(200);
      if (mounted) {
        setState(() {
          _logs = [
            for (final row in rows) VerificationLog.from(row),
          ];
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 6)),
            end: now,
          ),
      builder: (context, child) {
        final base = Theme.of(context);
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: AppTheme.emerald,
              onPrimary: AppTheme.background,
              surface: AppTheme.card,
              onSurface: AppTheme.foreground,
            ),
          ),
          child: child!,
        );
      },
    );

    if (!mounted || picked == null) return;
    setState(() {
      _customRange = picked;
      _datePreset = LogDatePreset.custom;
    });
    _fetchLogs();
  }

  String _formatTimestamp(String? iso) {
    if (iso == null) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final sec = dt.second.toString().padLeft(2, '0');
    return '$dd/$mm $hh:$min:$sec';
  }

  String _formatShortDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd/$mm';
  }

  Color _outcomeColor(String outcome) {
    switch (outcome) {
      case 'verified':
        return AppTheme.emerald;
      case 'failed':
      case 'error':
        return Colors.redAccent;
      case 'ignored':
      case 'duplicate':
        return Colors.amber;
      case 'synced':
        return AppTheme.steel1;
      default:
        return AppTheme.mutedFg;
    }
  }

  IconData _outcomeIcon(String outcome) {
    switch (outcome) {
      case 'verified':
        return Icons.check_circle_rounded;
      case 'failed':
      case 'error':
        return Icons.cancel_rounded;
      case 'ignored':
        return Icons.warning_amber_rounded;
      case 'duplicate':
        return Icons.repeat_rounded;
      case 'synced':
        return Icons.move_to_inbox_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }

  void _openLogDetails(VerificationLog log) {
    final outcome = (log['outcome'] ?? 'info').toString();
    final color = _outcomeColor(outcome);
    final rawSms = log['raw_sms_body']?.toString();
    final hint = log['hint']?.toString();
    final errorCode = log['error_code']?.toString();
    final businessName = log['business_name']?.toString() ?? '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          expand: false,
          builder: (context, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(_outcomeIcon(outcome), color: color, size: 22),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: color.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        outcome.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.secondary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        (log['source'] ?? 'LIVE').toString(),
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppTheme.mutedFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _formatTimestamp(log['created_at']?.toString()),
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: AppTheme.mutedFg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  (log['summary'] ?? '').toString(),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (widget.isSuperAdminView && businessName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Merchant: $businessName • Lipa #${log['merchant_lipa_namba'] ?? '-'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.steel1,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                _detailBox(
                  title: errorCode != null && errorCode.isNotEmpty
                      ? 'DETAILS ($errorCode)'
                      : 'DETAILS',
                  body: (log['message'] ?? '').toString(),
                ),
                if (hint != null && hint.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _detailBox(
                    title: 'WHAT TO DO NEXT',
                    body: hint,
                    accentColor: Colors.amber,
                  ),
                ],
                if (log['parsed_reference'] != null ||
                    log['parsed_amount'] != null) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'PARSED PAYMENT FIELDS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: AppTheme.mutedFg,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      children: [
                        if (log['parsed_amount'] != null)
                          _kvRow('Amount', 'TZS ${log['parsed_amount']}'),
                        if (log['parsed_reference'] != null)
                          _kvRow('TransID', log['parsed_reference'].toString()),
                        if (log['parsed_sender_name'] != null)
                          _kvRow(
                            'Payer Name',
                            log['parsed_sender_name'].toString(),
                          ),
                        if (log['parsed_sender_phone'] != null &&
                            log['parsed_sender_phone'].toString().isNotEmpty)
                          _kvRow(
                            'Payer Phone',
                            log['parsed_sender_phone'].toString(),
                          ),
                        if (log['parsed_channel'] != null)
                          _kvRow('Channel', log['parsed_channel'].toString()),
                      ],
                    ),
                  ),
                ],
                if (rawSms != null && rawSms.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'PARSED SMS MESSAGE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: AppTheme.mutedFg,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: rawSms));
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text('SMS copied to clipboard'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 14),
                        label: const Text(
                          'Copy SMS',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: SelectableText(
                      rawSms,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.45,
                        color: AppTheme.foreground,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _detailBox({
    required String title,
    required String body,
    Color? accentColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accentColor != null
            ? accentColor.withValues(alpha: 0.08)
            : AppTheme.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accentColor != null
              ? accentColor.withValues(alpha: 0.35)
              : AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: accentColor ?? AppTheme.mutedFg,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            body,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: AppTheme.foreground,
            ),
          ),
        ],
      ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateChip(
    String label,
    LogDatePreset preset, {
    VoidCallback? onTap,
  }) {
    final selected = _datePreset == preset;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selectedColor: AppTheme.primary,
      labelStyle: TextStyle(
        color: selected ? AppTheme.primaryFg : AppTheme.foreground,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) {
        if (onTap != null) {
          onTap();
        } else {
          setState(() => _datePreset = preset);
          _fetchLogs();
        }
      },
    );
  }

  Widget _buildLogBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Could not load logs: $_loadError',
            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_logs.isEmpty) {
      return const Center(
        child: Text(
          'No verification logs for this filter.',
          style: TextStyle(color: AppTheme.mutedFg, fontSize: 13),
        ),
      );
    }

    final showMerchantBadge =
        widget.isSuperAdminView && widget.filterMerchantId == null;

    return ListView.separated(
      padding: const EdgeInsets.all(10),
      itemCount: _logs.length,
      separatorBuilder: (context, index) =>
          const Divider(height: 10, color: AppTheme.border),
      itemBuilder: (context, idx) {
        final log = _logs[idx];
        final outcome = (log['outcome'] ?? 'info').toString();
        final color = _outcomeColor(outcome);
        final hasSms = log['raw_sms_body']?.toString().trim().isNotEmpty ?? false;
        final businessName = log['business_name']?.toString() ?? '';

        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _openLogDetails(log),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_outcomeIcon(outcome), size: 15, color: color),
                    const SizedBox(width: 6),
                    Text(
                      outcome.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '[${log['source'] ?? 'LIVE'}]',
                      style: const TextStyle(
                        fontSize: 10,
                        fontFamily: 'monospace',
                        color: AppTheme.mutedFg,
                      ),
                    ),
                    if (showMerchantBadge && businessName.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '• $businessName',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.steel1,
                          ),
                        ),
                      ),
                    ] else
                      const Spacer(),
                    Text(
                      _formatTimestamp(log['created_at']?.toString()),
                      style: const TextStyle(
                        fontSize: 10,
                        fontFamily: 'monospace',
                        color: AppTheme.mutedFg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  (log['summary'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  (log['message'] ?? '').toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.mutedFg,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (hasSms)
                      const Text(
                        'SMS attached • ',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.steel1,
                        ),
                      ),
                    const Text(
                      'Tap for full details',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.mutedFg,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final customLabel =
        _datePreset == LogDatePreset.custom && _customRange != null
            ? '${_formatShortDate(_customRange!.start)}–${_formatShortDate(_customRange!.end)}'
            : 'Date';

    final heading = widget.titleOverride ??
        (widget.isSuperAdminView
            ? 'ALL MERCHANT LOGS'
            : 'VERIFICATION LOG HISTORY');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                heading,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  letterSpacing: 1.1,
                  color: AppTheme.mutedFg,
                ),
              ),
            ),
            Row(
              children: [
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedOutcome,
                    isDense: true,
                    dropdownColor: AppTheme.card,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.foreground,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text('All statuses'),
                      ),
                      DropdownMenuItem(
                        value: 'verified',
                        child: Text('Verified'),
                      ),
                      DropdownMenuItem(
                        value: 'synced',
                        child: Text('Synced'),
                      ),
                      DropdownMenuItem(
                        value: 'failed',
                        child: Text('Failed'),
                      ),
                      DropdownMenuItem(
                        value: 'duplicate',
                        child: Text('Duplicate'),
                      ),
                      DropdownMenuItem(
                        value: 'ignored',
                        child: Text('Ignored'),
                      ),
                      DropdownMenuItem(
                        value: 'error',
                        child: Text('Error'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _selectedOutcome = value);
                      _fetchLogs();
                    },
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  tooltip: 'Refresh logs',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _fetchLogs,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _dateChip('Today', LogDatePreset.today),
              const SizedBox(width: 6),
              _dateChip('7 Days', LogDatePreset.last7Days),
              const SizedBox(width: 6),
              _dateChip('30 Days', LogDatePreset.last30Days),
              const SizedBox(width: 6),
              _dateChip('All', LogDatePreset.all),
              const SizedBox(width: 6),
              _dateChip(
                customLabel,
                LogDatePreset.custom,
                onTap: _pickCustomDateRange,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: _buildLogBody(),
          ),
        ),
      ],
    );
  }
}