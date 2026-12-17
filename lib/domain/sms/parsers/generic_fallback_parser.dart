import 'dart:developer' as developer;

import '../../models/sms_parsed.dart';
import '../sms_classifier.dart';
import 'amount_helper.dart';
import 'sms_parser_interface.dart';

class GenericFallbackParser implements SmsParser {
  final String provider;

  const GenericFallbackParser({required this.provider});

  @override
  SmsParsed? parse(String rawSmsBody, DateTime timestamp) {
    final text = rawSmsBody.trim();
    if (text.isEmpty) return null;
    if (SmsClassifier.hasPromotionalLink(text)) return null;

    try {
      // NOTE: The SmsClassifier is NOT called here. The SmsProcessor already
      // runs the classifier before invoking this fallback parser. Running it
      // a second time would be redundant and wasteful.

      final amount = _extractFirstAmount(text);
      if (amount == 0) {
        developer.log(
          'GenericFallbackParser: could not extract amount from "$text"',
          name: 'Parser',
        );
        return null;
      }

      final type = _determineType(text);
      if (type == null) {
        developer.log(
          'GenericFallbackParser: no transaction keywords in "$text"',
          name: 'Parser',
        );
        return null;
      }

      // Require a real transaction reference pattern.
      // If the SMS has no recognisable reference, it is almost certainly not
      // a transaction receipt — reject it to prevent promo false positives.
      final ref = _extractAnyReference(text);
      if (ref == null) {
        developer.log(
          'GenericFallbackParser: no transaction reference found — rejecting "$text"',
          name: 'Parser',
        );
        return null;
      }

      final counterparty = _extractCounterparty(text, type);

      final bal = _extractAnyBalance(text);

      return SmsParsed(
        amount: amount,
        type: type,
        senderOrRecipient: counterparty,
        reference: ref,
        provider: provider,
        balanceAfter: bal,
        timestamp: timestamp,
        rawSmsBody: text,
      );
    } catch (e) {
      developer.log('GenericFallbackParser error: $e', name: 'Parser');
      return null;
    }
  }

  static int _extractFirstAmount(String text) {
    // Pattern 1: currency prefix (Tsh, TZS, etc.)
    final prefixRegex = RegExp(
      r'(?:Tsh|TZS|TSh|Tshs)\s*([\d,]+(?:\.\d{2})?)',
      caseSensitive: false,
    );
    // Pattern 2: amount followed by /= suffix (Tanzanian notation, e.g. "5,000/=")
    // Separate from the prefix pattern because /= appears AFTER the amount.
    final slashEqRegex = RegExp(r'([\d,]+(?:\.\d{2})?)\/=');
    final match = prefixRegex.firstMatch(text) ?? slashEqRegex.firstMatch(text);
    if (match == null) return 0;
    final val = match.group(1);
    if (val == null) return 0;
    final numeric = val.replaceAll(',', '');
    final parsed = double.tryParse(numeric);
    if (parsed != null && parsed > 0) {
      return (parsed * 100).round();
    }
    return 0;
  }

  static String? _determineType(String text) {
    final lower = text.toLowerCase();
    const loanWords = ['loan', 'mkopo', 'kopeshwa', 'kopa', 'borrowed'];
    // Removed 'credit' and 'deposit' — too generic, match promo text.
    const incomeWords = [
      'umepokea',
      'umeweka',
      'umepewa',
      'zimewekwa',
      'received',
      'tumeongeza',
      'payment from',
      'cash-in',
      'cash in',
    ];
    // Removed 'fee', 'charges', 'bought' — too generic, match promo text.
    const expenseWords = [
      'umetuma',
      'sent',
      'paid',
      'umelipa',
      'malipo',
      'payment to',
      'payment successful',
      'deducted',
      'purchase',
      'withdrawal',
      'withdraw',
      'airtime',
      'kadi',
      'tumekutoa',
    ];

    // Check loan first — most specific, prevents "received a loan" from being income.
    for (final w in loanWords) {
      if (lower.contains(w)) return 'loan';
    }
    for (final w in incomeWords) {
      if (lower.contains(w)) return 'income';
    }
    for (final w in expenseWords) {
      if (lower.contains(w)) return 'expense';
    }

    // No transaction keywords found — likely an ad or promo, not a real transaction.
    return null;
  }

  /// Extracts a transaction reference from the SMS text.
  /// Returns `null` if no recognisable reference pattern is found — this
  /// signals that the SMS is likely not a transaction receipt.
  ///
  /// When a reference IS found, it is returned as-is (carrier-assigned).
  /// We no longer generate random UUIDs as fallback references because they
  /// defeat deduplication across inbox re-scans.
  static String? _extractAnyReference(String text) {
    // Pattern 1: Explicit labelled reference (English + Swahili)
    final labelledRegex = RegExp(
      r'(?:Rej|Ref|TxnID|TxnId|Transaction|Kumbukumbu|Kumb|Marejeleo|Rejeleo|Namba)[:\s]+([A-Za-z0-9]+)',
      caseSensitive: false,
    );
    final labelledMatch = labelledRegex.firstMatch(text);
    if (labelledMatch != null) return labelledMatch.group(1);

    // Pattern 2: Reference code before "Confirmed." (English + Swahili)
    final confirmedRegex = RegExp(
      r'([A-Za-z0-9]{6,})\s+(?:[Cc]onfirmed|[Ii]methibitishwa)',
    );
    final confirmedMatch = confirmedRegex.firstMatch(text);
    if (confirmedMatch != null) return confirmedMatch.group(1);

    // No recognisable reference — signal that this is likely not a receipt.
    return null;
  }

  static String _extractCounterparty(String text, String type) {
    final pattern = type == 'income'
        ? RegExp(
            r'\b(?:from|kutoka(?:\s+kwa)?)\s+([A-Za-z0-9\s_\-\(\)\+]+?)(?:\.|\s+tarehe|\s+on|\s+Ref|\s+Updated balance|\s+Salio|\s+Balance|$)',
            caseSensitive: false,
          )
        : RegExp(
            r'\b(?:to|kwa|kwenda)\s+([A-Za-z0-9\s_\-\(\)\+]+?)(?:\.|\s+tarehe|\s+on|\s+Ref|\s+Updated balance|\s+Salio|\s+Balance|$)',
            caseSensitive: false,
          );
    final match = pattern.firstMatch(text);
    if (match != null) {
      final name = match.group(1)?.trim();
      if (name != null && name.isNotEmpty && name.length < 60) return name;
    }
    return 'Unknown';
  }

  static int? _extractAnyBalance(String text) {
    // Require a balance keyword before the number to avoid picking up the transaction amount
    final regex = RegExp(
      r'(?:Salio|Balance|New balance|Bal)[:\s]*(?:Tsh|TZS|TSh)?\s*([\d,]+(?:\.\d{2})?)',
      caseSensitive: false,
    );
    final match = regex.firstMatch(text);
    if (match != null) {
      return parseAmount(match.group(1) ?? '');
    }
    return null;
  }
}
