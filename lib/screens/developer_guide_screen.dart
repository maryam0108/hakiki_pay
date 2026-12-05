import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_theme.dart';
import '../config/supabase_config.dart';

class DeveloperGuideScreen extends StatefulWidget {
  final Map<String, dynamic>? merchantProfile;
  final bool embedded;

  const DeveloperGuideScreen({super.key, this.merchantProfile, this.embedded = false});

  @override
  State<DeveloperGuideScreen> createState() => _DeveloperGuideScreenState();
}

class _DeveloperGuideScreenState extends State<DeveloperGuideScreen> {
  String _selectedLang = 'JavaScript';
  final List<String> _languages = ['JavaScript', 'cURL', 'Python', 'PHP'];

  String get _rpcBaseUrl {
    final cleanBase = SupabaseConfig.url.replaceAll(RegExp(r'/$'), '');
    return '$cleanBase/rest/v1/rpc';
  }

  String get _gatewayKey => SupabaseConfig.anonKey;

  String get _merchantApiKey =>
      widget.merchantProfile?['api_key']?.toString() ?? 'hk_live_YOUR_API_KEY';

  String get _lipaNamba =>
      widget.merchantProfile?['lipa_namba']?.toString() ?? '70000000';

  String get _recipientName =>
      widget.merchantProfile?['recipient_name']?.toString() ??
      'YOUR REGISTERED ACCOUNT NAME';

  bool get _hasProfile =>
      widget.merchantProfile != null &&
      (widget.merchantProfile?['api_key']?.toString().isNotEmpty ?? false);

  /// Personalized with the merchant's own Lipa Namba & Account Name,
  /// using a strictly generic placeholder customer phone & name.
String get _formattedNowForSelcom {
    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final yyyy = now.year.toString();
    final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final hh = hour12.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    final amPm = now.hour >= 12 ? 'PM' : 'AM';
    return '$dd/$mm/$yyyy $hh:$min $amPm';
  }

  String get _sampleTestSms => '''Selcom Pay
$_recipientName
Merchant# $_lipaNamba
TZS 1,000.00
TransID 503-SAMPLE123456
Ref 1967000001
Channel TanQR (M-Pesa)
Payer SAMPLE CUSTOMER (0700***3456)
$_formattedNowForSelcom''';

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard')),
    );
  }

  String _startVerificationSnippet() {
    final url = '$_rpcBaseUrl/start_payment_verification';
    switch (_selectedLang) {
      case 'JavaScript':
        return '''// Rename this function freely to fit your app (e.g. initiateOrderPayment)
async function startPaymentVerification(amount, payerIdentifier, orderId) {
  const res = await fetch("$url", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "apikey": "$_gatewayKey"
    },
    body: JSON.stringify({
      _api_key: "$_merchantApiKey",
      _source_type: "order",
      _amount: amount,                    // Whole-number TZS integer, e.g. 1000
      _payer_identifier: payerIdentifier, // Phone, 2+ word bank name, or TransID
      _external_user_id: orderId,         // Optional: your order/user ID
      _external_user_email: "customer@example.com" // Optional
    })
  });

  return await res.json();
  // Returns:
  // {
  //   "id": "transaction-uuid" | null,
  //   "status": "pending" | "verified" | "failed",
  //   "payment_reference": "selcom-trans-id" | null,
  //   "verified_at": "ISO-timestamp" | null,
  //   "error_code": "<ERROR_CODE>" | null, // Populated only when status === "failed"
  //   "message": "Human-readable status or failure reason",
  //   "hint": "How to fix the issue" | null
  // }
}''';

      case 'Python':
        return '''import requests

# Rename this function freely to fit your app (e.g. initiate_order_payment)
def start_payment_verification(amount, payer_identifier, order_id=None):
    res = requests.post(
        "$url",
        headers={
            "Content-Type": "application/json",
            "apikey": "$_gatewayKey",
        },
        json={
            "_api_key": "$_merchantApiKey",
            "_source_type": "order",
            "_amount": amount,                    # Whole-number TZS integer, e.g. 1000
            "_payer_identifier": payer_identifier, # Phone, bank name, or TransID
            "_external_user_id": order_id,         # Optional
            "_external_user_email": "customer@example.com", # Optional
        },
    )
    return res.json()
    # Returns:
    # {
    #   "id": "transaction-uuid" | None,
    #   "status": "pending" | "verified" | "failed",
    #   "payment_reference": "selcom-trans-id" | None,
    #   "verified_at": "ISO-timestamp" | None,
    #   "error_code": "<ERROR_CODE>" | None,
    #   "message": "Human-readable status or failure reason",
    #   "hint": "How to fix the issue" | None
    # }''';

      case 'PHP':
        return '''// Rename this function freely to fit your app (e.g. initiateOrderPayment)
function startPaymentVerification(\$amount, \$payerIdentifier, \$orderId = null) {
    \$ch = curl_init("$url");
    curl_setopt_array(\$ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_HTTPHEADER => [
            "Content-Type: application/json",
            "apikey: $_gatewayKey"
        ],
        CURLOPT_POSTFIELDS => json_encode([
            "_api_key" => "$_merchantApiKey",
            "_source_type" => "order",
            "_amount" => \$amount,                 // Whole-number TZS integer
            "_payer_identifier" => \$payerIdentifier, // e.g. "0700123456"
            "_external_user_id" => \$orderId,      // Optional
            "_external_user_email" => "customer@example.com" // Optional
        ])
    ]);
    return json_decode(curl_exec(\$ch), true);
    // Returns:
    // [
    //   "id" => "transaction-uuid" | null,
    //   "status" => "pending" | "verified" | "failed",
    //   "payment_reference" => "selcom-trans-id" | null,
    //   "verified_at" => "ISO-timestamp" | null,
    //   "error_code" => "<ERROR_CODE>" | null,
    //   "message" => "Human-readable status or failure reason",
    //   "hint" => "How to fix the issue" | null
    // ]
}''';

      case 'cURL':
      default:
        return '''curl -X POST "$url" \\
  -H "Content-Type: application/json" \\
  -H "apikey: $_gatewayKey" \\
  -d '{
    "_api_key": "$_merchantApiKey",
    "_source_type": "order",
    "_amount": 1000,
    "_payer_identifier": "0700123456",
    "_external_user_id": "order_001",
    "_external_user_email": "customer@example.com"
  }' ''';
    }
  }

  String _checkStatusSnippet() {
    final url = '$_rpcBaseUrl/get_payment_status';
    switch (_selectedLang) {
      case 'JavaScript':
        return '''// Poll every 3-5 seconds until status is "verified" OR "failed"
async function getPaymentStatus(transactionId) {
  const res = await fetch("$url", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "apikey": "$_gatewayKey"
    },
    body: JSON.stringify({
      _api_key: "$_merchantApiKey",
      _transaction_id: transactionId
    })
  });

  return await res.json();
  // Returns:
  // {
  //   "id": "transaction-uuid",
  //   "status": "pending" | "verified" | "failed",
  //   "payment_reference": "selcom-trans-id" | null, // Set when verified
  //   "verified_at": "ISO-timestamp" | null,         // Set when verified
  //   "failed_at": "ISO-timestamp" | null,           // Set when failed
  //   "error_code": "<ERROR_CODE>" | null,           // Set when failed (see Error Codes below)
  //   "message": "Human-readable status or failure reason",
  //   "hint": "How to fix the issue" | null          // Set when failed
  // }
}''';

      case 'Python':
        return '''import requests

# Poll every 3-5 seconds until status is "verified" OR "failed"
def get_payment_status(transaction_id):
    res = requests.post(
        "$url",
        headers={
            "Content-Type": "application/json",
            "apikey": "$_gatewayKey",
        },
        json={
            "_api_key": "$_merchantApiKey",
            "_transaction_id": transaction_id,
        },
    )
    return res.json()
    # Returns:
    # {
    #   "id": "transaction-uuid",
    #   "status": "pending" | "verified" | "failed",
    #   "payment_reference": "selcom-trans-id" | None, # Set when verified
    #   "verified_at": "ISO-timestamp" | None,
    #   "failed_at": "ISO-timestamp" | None,
    #   "error_code": "<ERROR_CODE>" | None,           # Set when failed (see Error Codes below)
    #   "message": "Human-readable status or failure reason",
    #   "hint": "How to fix the issue" | None
    # }''';

      case 'PHP':
        return '''// Poll every 3-5 seconds until status is "verified" OR "failed"
function getPaymentStatus(\$transactionId) {
    \$ch = curl_init("$url");
    curl_setopt_array(\$ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_HTTPHEADER => [
            "Content-Type: application/json",
            "apikey: $_gatewayKey"
        ],
        CURLOPT_POSTFIELDS => json_encode([
            "_api_key" => "$_merchantApiKey",
            "_transaction_id" => \$transactionId
        ])
    ]);
    return json_decode(curl_exec(\$ch), true);
    // Returns:
    // [
    //   "id" => "transaction-uuid",
    //   "status" => "pending" | "verified" | "failed",
    //   "payment_reference" => "selcom-trans-id" | null, // Set when verified
    //   "verified_at" => "ISO-timestamp" | null,
    //   "failed_at" => "ISO-timestamp" | null,
    //   "error_code" => "<ERROR_CODE>" | null,           // Set when failed (see Error Codes below)
    //   "message" => "Human-readable status or failure reason",
    //   "hint" => "How to fix the issue" | null
    // ]
}''';

      case 'cURL':
      default:
        return '''curl -X POST "$url" \\
  -H "Content-Type: application/json" \\
  -H "apikey: $_gatewayKey" \\
  -d '{
    "_api_key": "$_merchantApiKey",
    "_transaction_id": "PASTE_TRANSACTION_ID_HERE"
  }' ''';
    }
  }

  String _buildFullShareableGuide() {
    return '''=== HAKIKIPAY MERCHANT INTEGRATION GUIDE ===

HOW IT WORKS
1. Your app displays your Selcom Lipa Namba (#$_lipaNamba - $_recipientName) and the order total.
2. Customer pays via M-Pesa, Mixx by Yas, Airtel Money, or Bank, then enters their phone number, bank name, or receipt ref in your app.
3. Your backend calls POST /start_payment_verification. HakikiPay returns a transaction "id" and "status" ("pending", "verified", or "failed").
4. Your Android phone running HakikiPay reads the incoming Selcom SMS and marks the transaction "verified" (or "failed" with an exact error_code, message, and hint if details do not match).
5. Your backend polls POST /get_payment_status every 3-5 seconds and stops once status is "verified" or "failed".

YOUR CREDENTIALS
1. Base URL (Where you send requests):
   $_rpcBaseUrl
2. Gateway Header (Put in HTTP Header "apikey" on every call):
   $_gatewayKey
3. Merchant Secret Key (Put in JSON body as "_api_key" on every call — keep on backend only):
   $_merchantApiKey

ENDPOINT 1: START VERIFICATION
POST $_rpcBaseUrl/start_payment_verification
Headers:
  Content-Type: application/json
  apikey: $_gatewayKey
Body:
{
  "_api_key": "$_merchantApiKey",
  "_source_type": "order",
  "_amount": 1000,
  "_payer_identifier": "0700123456",
  "_external_user_id": "order_001",
  "_external_user_email": "customer@example.com"
}

ENDPOINT 2: CHECK PAYMENT STATUS
POST $_rpcBaseUrl/get_payment_status
Headers:
  Content-Type: application/json
  apikey: $_gatewayKey
Body:
{
  "_api_key": "$_merchantApiKey",
  "_transaction_id": "<id_from_endpoint_1>"
}

STANDARD RESPONSE FORMAT (Both Endpoints)
{
  "id": "<transaction-uuid-or-null>",
  "status": "pending" | "verified" | "failed",
  "payment_reference": "<selcom-trans-id-or-null>",
  "verified_at": "<timestamp-or-null>",
  "failed_at": "<timestamp-or-null>",
  "error_code": "<ERROR_CODE-or-null>",
  "message": "<human-readable-status-or-failure-reason>",
  "hint": "<actionable-fix-instruction-or-null>"
}

STATUSES & FAILURE CODES
- pending  : Waiting for matching Selcom SMS (keep polling).
- verified : Payment matched! Unlock the order and save payment_reference.
- failed   : Stop polling and inspect error_code, message, and hint:
    * INVALID_API_KEY         : _api_key does not match your Merchant Secret Key.
    * SUBSCRIPTION_INACTIVE   : Merchant subscription expired or suspended.
    * INVALID_AMOUNT          : _amount must be a positive whole-number TZS integer.
    * INVALID_PAYER_IDENTIFIER: _payer_identifier is missing or too short.
    * TRANSACTION_NOT_FOUND   : _transaction_id does not belong to your _api_key.
    * AMOUNT_MISMATCH         : SMS payer matched, but SMS TZS amount differed from _amount.
    * PAYER_MISMATCH          : SMS amount matched, but sender phone/name differed from _payer_identifier.
    * AMOUNT_AND_PAYER_MISMATCH: Both the SMS TZS amount and sender phone/name differed from the pending checkout.
    * VERIFICATION_TIMEOUT    : No matching Selcom SMS received within 15 minutes.

MANUAL TEST SMS (Paste inside HakikiPay App Dashboard)
$_sampleTestSms
''';
  }

  Widget _sectionHeader(String badge, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppTheme.secondary,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppTheme.border),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppTheme.steel1,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _credentialBlock({
    required String title,
    required String whereUsed,
    required String explanation,
    required String value,
    required String copyLabel,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.secondary,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  whereUsed,
                  style: const TextStyle(fontSize: 10, color: AppTheme.steel1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            explanation,
            style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg, height: 1.4),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: AppTheme.steel1,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _copy(value, copyLabel),
                  child: const Icon(Icons.copy_rounded, size: 17, color: AppTheme.foreground),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _codeBlock(String title, String code) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppTheme.border)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    softWrap: true,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mutedFg,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: () => _copy(code, title),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.copy_rounded, size: 14, color: AppTheme.steel1),
                      SizedBox(width: 4),
                      Text('Copy', style: TextStyle(fontSize: 11, color: AppTheme.steel1)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              code,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                height: 1.45,
                color: AppTheme.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paramItem(String name, String type, String desc, {Color? nameColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: nameColor ?? AppTheme.emerald,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '($type) — $desc',
              style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepRow(String number, String title, String detail) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: AppTheme.secondary,
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(color: AppTheme.emerald, fontWeight: FontWeight.w700)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, color: AppTheme.mutedFg, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        if (widget.embedded)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () =>
                    _copy(_buildFullShareableGuide(), 'Integration & Testing Guide'),
                icon: const Icon(Icons.share_rounded, size: 16),
                label: const Text(
                  'Copy Full Guide',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),

        if (!_hasProfile)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: const Text(
              'Save your Lipa Namba in Merchant Configuration first so your real API Key and personalized test SMS auto-fill below.',
              style: TextStyle(fontSize: 12, color: Colors.amber),
            ),
          ),

        // =====================================================================
        // OVERVIEW: PLAIN-ENGLISH EXPLANATION FIRST
        // =====================================================================
        _sectionHeader('OVERVIEW', 'How HakikiPay Works With Your App'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HakikiPay connects your Selcom Lipa Namba SMS alerts directly to your website or mobile app so customer payments verify automatically.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.foreground,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                _stepRow(
                  '1',
                  'Customer pays your Lipa Namba',
                  'Your app shows your Lipa Namba (#$_lipaNamba) and order amount. The customer sends money via M-Pesa, Mixx by Yas, Airtel Money, or Bank.',
                ),
                _stepRow(
                  '2',
                  'Your app asks HakikiPay to watch for the payment',
                  'The customer enters their phone number, bank account name, or receipt reference in your app. Your backend sends that info + exact amount to HakikiPay.',
                ),
                _stepRow(
                  '3',
                  'This Android app reads your Selcom SMS',
                  'When Selcom sends the confirmation SMS to your phone, HakikiPay automatically parses it and matches the amount and payer.',
                ),
                _stepRow(
                  '4',
                  'Your app receives Verified or Failed automatically',
                  'Your backend polls status every few seconds. It unlocks the order on "verified", or displays the exact error reason on "failed".',
                ),
                const Divider(height: 22, color: AppTheme.border),
                const Text(
                  'What HakikiPay gives you:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                _bulletPoint(
                  '3 connection credentials (Base URL, Gateway Header, Merchant Secret Key).',
                ),
                _bulletPoint(
                  '2 simple API endpoints: one to start verification, one to check status.',
                ),
                _bulletPoint(
                  '3 clear statuses ("pending", "verified", or "failed") with exact error codes, human-readable reasons, and fix hints whenever a check fails.',
                ),
                const SizedBox(height: 10),
                const Text(
                  'What your app must send to HakikiPay:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                _bulletPoint(
                  'Your Merchant Secret Key (_api_key) so we know the payment belongs to you.',
                ),
                _bulletPoint(
                  'The exact expected amount in TZS (_amount, whole numbers only).',
                ),
                _bulletPoint(
                  'The customer identifier (_payer_identifier): phone number, 2+ word bank name, or Selcom TransID/Ref.',
                ),
                _bulletPoint(
                  'A short label (_source_type) describing what they bought (e.g. "order", "ticket", "subscription").',
                ),
              ],
            ),
          ),
        ),

        // =====================================================================
        // STEP 1: CONNECTION CREDENTIALS
        // =====================================================================
        _sectionHeader('STEP 1', 'Your 3 Connection Credentials'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Every time your app talks to HakikiPay (both when starting verification AND when checking payment status), it uses all 3 values below from your backend server:',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedFg,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                _credentialBlock(
                  title: '1. Base URL',
                  whereUsed: 'Request URL',
                  explanation:
                      'The server address where your backend sends POST requests. Add /start_payment_verification or /get_payment_status to the end of this URL.',
                  value: _rpcBaseUrl,
                  copyLabel: 'Base URL',
                ),
                _credentialBlock(
                  title: '2. Gateway Header (apikey)',
                  whereUsed: 'HTTP Header',
                  explanation:
                      'The public front-door key that lets your request reach the HakikiPay server. Always include it as an HTTP header named "apikey" on every call.',
                  value: _gatewayKey,
                  copyLabel: 'Gateway Header',
                ),
                _credentialBlock(
                  title: '3. Merchant Secret Key (_api_key)',
                  whereUsed: 'JSON Body',
                  explanation:
                      'Your private account key linked to Lipa Namba #$_lipaNamba. Put this inside the JSON body on every call. Keep it strictly on your backend server — never expose it in public browser/mobile code.',
                  value: _merchantApiKey,
                  copyLabel: 'Merchant Secret Key',
                ),
              ],
            ),
          ),
        ),

        // =====================================================================
        // STEP 2 & 3: CODE SNIPPETS
        // =====================================================================
        const SizedBox(height: 18),
        const Text(
          'CHOOSE YOUR BACKEND LANGUAGE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.0,
            color: AppTheme.mutedFg,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _languages.map((lang) {
            final selected = _selectedLang == lang;
            return ChoiceChip(
              label: Text(lang, style: const TextStyle(fontSize: 12)),
              selected: selected,
              selectedColor: AppTheme.primary,
              labelStyle: TextStyle(
                color: selected ? AppTheme.primaryFg : AppTheme.foreground,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => setState(() => _selectedLang = lang),
            );
          }).toList(),
        ),

        _sectionHeader('STEP 2', 'Start Payment Verification (At Checkout)'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Call this from your backend the moment the customer clicks "I Have Paid". Name the function in your own code however you prefer (e.g., startPaymentVerification, initiateOrderPayment, or createPaymentIntent).',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedFg,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                _paramItem(
                  '_api_key',
                  'required',
                  'Your secret hk_live_... Merchant Key.',
                ),
                _paramItem(
                  '_amount',
                  'required, integer',
                  'Exact TZS amount expected (no commas or decimals, e.g. 1000).',
                ),
                _paramItem(
                  '_payer_identifier',
                  'required',
                  'Customer phone (e.g. "0700123456"), bank name (2+ words), or TransID/Ref.',
                ),
                _paramItem(
                  '_source_type',
                  'required',
                  'Any short category label for your records (e.g. "order", "booking", "ticket").',
                ),
                _paramItem(
                  '_external_user_id',
                  'optional',
                  'Your app\'s order ID or customer ID.',
                ),
                _paramItem(
                  '_external_user_email',
                  'optional',
                  'Customer email for your logs.',
                ),
                _codeBlock(
                  'POST /start_payment_verification ($_selectedLang)',
                  _startVerificationSnippet(),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Fast-path tip: If the Selcom SMS arrived before the customer clicked Verify, this call immediately returns {"status": "verified"} — unlock their order right away!',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.emerald,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),

        _sectionHeader('STEP 3', 'Check Payment Status (Until Verified or Failed)'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'If Step 2 returns {"status": "pending"}, save the returned "id" and poll this endpoint every 3–5 seconds until status changes to "verified" OR "failed":',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedFg,
                    height: 1.4,
                  ),
                ),
                _codeBlock(
                  'POST /get_payment_status ($_selectedLang)',
                  _checkStatusSnippet(),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Bonus endpoint: POST /list_merchant_transactions with {"_api_key": "..."} returns your latest 200 transactions for your admin dashboard.',
                  style: TextStyle(fontSize: 11.5, color: AppTheme.mutedFg),
                ),
              ],
            ),
          ),
        ),

        // =====================================================================
        // STATUSES & DESCRIPTIVE ERROR HANDLING
        // =====================================================================
        _sectionHeader('STATUSES', 'Handling Pending, Verified & Failed Responses'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Always stop polling once status is "verified" or "failed". Every failed response includes error_code, message (what went wrong), and hint (how to fix it):',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedFg,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                _paramItem(
                  'pending',
                  'keep polling',
                  'Waiting for the matching Selcom SMS to arrive on your phone.',
                  nameColor: Colors.amber,
                ),
                _paramItem(
                  'verified',
                  'unlock order',
                  'Lipa Namba, exact amount, and payer matched. Save payment_reference.',
                  nameColor: AppTheme.emerald,
                ),
                _paramItem(
                  'failed',
                  'stop & inspect',
                  'Verification failed. Read error_code, message, and hint.',
                  nameColor: Colors.redAccent,
                ),
                const Divider(height: 20, color: AppTheme.border),
                const Text(
                  'Error Codes & How to Fix Them:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                _paramItem(
                  'INVALID_API_KEY',
                  'auth',
                  '_api_key does not match your Merchant Secret Key in Configuration.',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'SUBSCRIPTION_INACTIVE',
                  'billing',
                  'Merchant trial or subscription has expired or been suspended.',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'INVALID_AMOUNT',
                  'input',
                  '_amount must be a positive whole-number TZS integer (e.g. 60000).',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'INVALID_PAYER_IDENTIFIER',
                  'input',
                  '_payer_identifier was empty or shorter than 3 characters.',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'TRANSACTION_NOT_FOUND',
                  'lookup',
                  '_transaction_id does not exist for your _api_key.',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'AMOUNT_MISMATCH',
                  'sms mismatch',
                  'Payer matched, but the SMS TZS amount differed from _amount.',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'PAYER_MISMATCH',
                  'sms mismatch',
                  'Amount matched, but SMS phone/name differed from _payer_identifier.',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'AMOUNT_AND_PAYER_MISMATCH',
                  'sms mismatch',
                  'Both the SMS TZS amount and sender phone/name differed from the pending checkout.',
                  nameColor: Colors.redAccent,
                ),
                _paramItem(
                  'VERIFICATION_TIMEOUT',
                  'expired',
                  'No matching Selcom SMS arrived within 15 minutes.',
                  nameColor: Colors.redAccent,
                ),
              ],
            ),
          ),
        ),

        // =====================================================================
        // STEP 4: MANUAL TESTING
        // =====================================================================
        _sectionHeader('STEP 4', 'How to Test Manually (No Real Money)'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Before sending real money, simulate a full checkout using the Paste SMS tool built into this app:',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedFg,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                _stepRow(
                  '1',
                  'Start a test checkout in your app',
                  'Trigger /start_payment_verification from your app with your checkout _amount and _payer_identifier (phone number, 2+ word bank account name, or TransID/Ref).',
                ),
                _stepRow(
                  '2',
                  'Copy the sample SMS below & replace the sample values',
                  'Your Lipa Namba (#$_lipaNamba), Registered Name ($_recipientName), and today\'s live date/time are already filled in.',
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'IMPORTANT — REPLACE THESE SAMPLE VALUES TO MATCH YOUR APP CHECKOUT:',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.amber,
                          letterSpacing: 0.4,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.foreground,
                            height: 1.45,
                          ),
                          children: [
                            TextSpan(
                              text: '• Amount (TZS 1,000.00): ',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text:
                                  'Change 1,000.00 to the exact checkout amount sent in _amount (e.g. TZS 2,500.00).\n',
                            ),
                            TextSpan(
                              text:
                                  '• Payer Name / Phone (SAMPLE CUSTOMER (0700***3456)): ',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text:
                                  'Replace with the real bank account name, masked phone number (first 4 & last 4 digits), or TransID/Ref that your app passed in _payer_identifier.\n',
                            ),
                            TextSpan(
                              text:
                                  '• TransID & Ref (503-SAMPLE123456 / 1967000001): ',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text:
                                  'Change the last digits on every new test so it is not flagged as a Duplicate.',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _stepRow(
                  '3',
                  'Paste & verify on the Dashboard',
                  'Go to the Dashboard tab, tap the Paste SMS button, paste your edited SMS, and tap "Parse & Verify".',
                ),
                _stepRow(
                  '4',
                  'Inspect the result',
                  'The Verification Log will record VERIFIED (or FAILED with exact mismatch details if amount/payer differed). Tap any log entry to view full details and the raw SMS.',
                ),
                _codeBlock(
                  'Sample Test SMS (Edit Amount, Payer/Phone & TransID before pasting)',
                  _sampleTestSms,
                ),
              ],
            ),
          ),
        ),

        // =====================================================================
        // STEP 5: GO LIVE (ANDROID 13–16 & SAMSUNG AUTO BLOCKER)
        // =====================================================================
        _sectionHeader('STEP 5', 'Go Live: Real-Time SMS Verification'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Once manual testing succeeds, prepare the Android phone that receives your Selcom Lipa Namba SMS messages:',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedFg,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                _stepRow(
                  '1',
                  'Unlock Restricted SMS Permissions (Android 13–16)',
                  'If SMS permission is greyed out, long-press HakikiPay → App info → tap the 3-dot menu (top right) or scroll to the bottom → tap "Allow restricted settings", confirm your PIN, then open Permissions → SMS → Allow.',
                ),
                _stepRow(
                  '2',
                  'Check Android 16 Advanced Protection / Samsung Auto Blocker',
                  'If installing updates is blocked on Android 16 or Samsung One UI, temporarily turn off Security & privacy → Advanced Protection (or Auto Blocker on Samsung), install the update, then turn protection right back on.',
                ),
                _stepRow(
                  '3',
                  'Set Battery Usage to Unrestricted',
                  'Open Phone Settings → Apps → HakikiPay → Battery → select "Unrestricted" so the phone listens for incoming Selcom SMS messages even when the screen is locked.',
                ),
                _stepRow(
                  '4',
                  'Run one small live transaction',
                  'Trigger a real checkout in your app for TZS 100–200, send that exact amount to Lipa Namba #$_lipaNamba from your mobile money wallet, and watch HakikiPay verify and unlock it automatically within seconds.',
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Integration & Testing Guide'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded, size: 20),
            tooltip: 'Copy Full Guide to Share',
            onPressed: () =>
                _copy(_buildFullShareableGuide(), 'Full integration guide'),
          ),
        ],
      ),
      body: content,
    );
  }
}