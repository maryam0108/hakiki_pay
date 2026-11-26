class ErrorHelper {
  static String getFriendlyMessage(dynamic error) {
    if (error == null) return 'An unexpected error occurred. Please try again.';
    
    final errStr = error.toString().toLowerCase();

    // Auth & Login errors
    if (errStr.contains('invalid login credentials') || errStr.contains('invalid grant')) {
      return 'Incorrect email or password. Please check your details.';
    }
    if (errStr.contains('user already registered')) {
      return 'An account with this email already exists. Try signing in instead.';
    }
    if (errStr.contains('password should be at least')) {
      return 'Password must be at least 6 characters long.';
    }
    if (errStr.contains('email not confirmed')) {
      return 'Please verify your email address before signing in.';
    }

    // Subscription, Config & API Key errors
    if (errStr.contains('subscription_inactive') ||
        errStr.contains('subscription expired') ||
        errStr.contains('subscription is inactive')) {
      return 'Your HakikiPay subscription has expired or is inactive. Please renew to continue.';
    }
    if (errStr.contains('invalid_api_key') || errStr.contains('invalid hakikipay api key')) {
      return 'Invalid API Key. Copy your exact hk_live_... key from Merchant Configuration.';
    }
    if (errStr.contains('merchant_not_configured') ||
        errStr.contains('please configure your lipa namba')) {
      return 'Please set up your Lipa Namba and Recipient Name in settings first.';
    }

    // Payment Verification failure codes
    if (errStr.contains('amount_mismatch')) {
      return 'Amount mismatch: the received Selcom SMS amount did not match the checkout amount.';
    }
    if (errStr.contains('payer_mismatch')) {
      return 'Payer mismatch: the sender phone or name in the SMS did not match the checkout payer identifier.';
    }
    if (errStr.contains('verification_timeout')) {
      return 'Verification timed out after 15 minutes with no matching Selcom SMS received.';
    }
    
    // Network & Connection errors
    if (errStr.contains('socketexception') || errStr.contains('network is unreachable') || errStr.contains('connection refused')) {
      return 'Network connection error. Please check your internet connection.';
    }

    // Default clean fallback
    return 'Something went wrong. Please try again later.';
  }
}