import 'dart:developer' as developer;

import '../../models/sms_parsed.dart';
import '../sms_classifier.dart';
import 'amount_helper.dart';
import 'sms_parser_interface.dart';

class NmbBankParser implements SmsParser {
  String _extractReference(String text) {
    // New format: "Kumb: GWX102246282556 Imethibitishwa."
    final kumbRegex = RegExp(r'Kumb:\s*(\w+)', caseSensitive: false);
    final kumbMatch = kumbRegex.firstMatch(text);
    if (kumbMatch != null) return 'NMB-${kumbMatch.group(1)}';

    // Old format: "Ref: ABC123"
    final refRegex = RegExp(r'Ref:\s*([A-Za-z0-9]+)', caseSensitive: false);
    final refMatch = refRegex.firstMatch(text);
    if (refMatch != null) return 'NMB-${refMatch.group(1)}';

    return 'NMB-REF-UNKNOWN';
  }

  int? _extractFee(String text) {
    // "Ada: TZS 2,000" or "Ada ya EFT: TZS 2,000"
    final adaRegex = RegExp(
      r'Ada(?:\s+ya\s+\w+)?:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final adaMatch = adaRegex.firstMatch(text);
    if (adaMatch != null) {
      return parseAmount(adaMatch.group(1) ?? '');
    }

    // "Fee: TZS 2,000" or "Fee TSh 2,000"
    final feeRegex = RegExp(
      r'Fee\s*:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final feeMatch = feeRegex.firstMatch(text);
    if (feeMatch != null) {
      return parseAmount(feeMatch.group(1) ?? '');
    }

    // "Charges: TZS 2,000" or "Charges TSh 2,000"
    final chargesRegex = RegExp(
      r'Charges?\s*:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final chargesMatch = chargesRegex.firstMatch(text);
    if (chargesMatch != null) {
      return parseAmount(chargesMatch.group(1) ?? '');
    }

    // "Kodi: TZS 2,000"
    final kodiRegex = RegExp(
      r'Kodi\s*:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final kodiMatch = kodiRegex.firstMatch(text);
    if (kodiMatch != null) {
      return parseAmount(kodiMatch.group(1) ?? '');
    }

    return null;
  }

  int? _extractBalance(String text) {
    // Swahili: Salio: TZS X
    final swaRegex = RegExp(
      r'Salio:\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)',
      caseSensitive: false,
    );
    final swaMatch = swaRegex.firstMatch(text);
    if (swaMatch != null) {
      return parseAmount(swaMatch.group(1) ?? '');
    }

    // English: Balance/Bal/Available: TZS X
    final engRegex = RegExp(
      r'(?:Balance|Bal|Available):\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)',
      caseSensitive: false,
    );
    final engMatch = engRegex.firstMatch(text);
    if (engMatch != null) {
      return parseAmount(engMatch.group(1) ?? '');
    }
    return null;
  }

  @override
  SmsParsed? parse(String rawSmsBody, DateTime timestamp) {
    final text = rawSmsBody.trim();
    if (SmsClassifier.hasPromotionalLink(text)) return null;

    try {
      // ── New format patterns ──
      // Real-world NMB Tanzania SMS uses these templates (as of 2026):

      // 1. Debit (expense) — "Kimetumwa" (sent)
      // "Kumb: GWX102246282556 Imethibitishwa.\nKiasi cha TSH334,500 kimetumwa kutoka katika akaunti inayoishia na 1222 kwenda ELISHA NDUNDULU 255763559341.\nTarehe:10-06-2026 20:11:13. Teleza Kidigitali na Mshiko Fasta"
      var match = RegExp(
        r'Kiasi\s+cha\s+(?:TSH|TZS)\s*([\d,]+)\s+kimetumwa\s+kutoka\s+katika\s+akaunti\s+inayoishia\s+na\s+\d+\s+kwenda\s+(.+?)(?:\.\s|\.$|$)',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final recipient = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);
        // Extract fee from SMS body; fallback to NMB EFT outward tariff
        final fee = _extractFee(text);

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: recipient,
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
          feeAmount: fee,
        );
      }

      // 2. Credit (income) — "Kimewekwa" (deposited)
      // "Kiasi cha TZS 335000 kimewekwa kwenye akaunti yako inayoishia na 11222 tarehe 10-06-2026. Kama hutambui muamala huu piga 0800002002. NMB Karibu yako"
      match = RegExp(
        r'Kiasi\s+cha\s+(?:TSH|TZS)\s*([\d,]+)\s+kimewekwa\s+kwenye\s+akaunti\s+yako\s+inayoishia\s+na?\s*\d+',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: 'Deposit',
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 3b. Credit (income) — "umepokea" variant with sender ("kutoka kwa")
      // "Ndugu ELISHA GERSON NDUNDULU, umepokea TZS 5,000,000.00 kwenye akaunti inayoishia 1222 kutoka kwa ALEX SAMWEL MAPUNDA, 27-AUG-2026 17:29:15. Kumb: 610FTIT262391237. NMB Karibu Yako."
      match = RegExp(
        r'umepokea\s+(?:TSH|TZS)\s*([\d,]+(?:\.\d+)?)\s+kwenye\s+akaunti\s+inayoishia\s+(?:na\s+)?\d+\s+kutoka\s+kwa\s+(.+?)(?:,\s*\d{1,2}[-\s]|\.\s*\d{1,2}[-\s]|tarehe|\.$|$)',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final senderName = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: senderName,
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 3c. Credit (income) — "umepokea" variant without sender (direct deposit / transfer)
      // "Ndugu ELISHA GERSON NDUNDULU, umepokea TZS 350,000.00 kwenye akaunti inayoishia 1222 tarehe 08-OCT-2026 20:49:15. Kumb: 101TPFT26281AHG6. NMB Karibu Yako."
      match = RegExp(
        r'umepokea\s+(?:TSH|TZS)\s*([\d,]+(?:\.\d+)?)\s+kwenye\s+akaunti\s+inayoishia\s+(?:na\s+)?\d+',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: 'Deposit',
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 3. Credit (income) — "Umepokea" (received from person)
      // "Umepokea kiasi cha TZS 8500 kwenye akaunti yako inayoishia 11222 kutoka  5525102063444 ELISHA NDUNDULU Tar 09.06.2026 11:04:55. NMB Karibu yako"
      match = RegExp(
        r'Umepokea\s+kiasi\s+cha\s+(?:TSH|TZS)\s*([\d,]+)\s+kwenye\s+akaunti\s+yako\s+inayoishia\s+\d+\s+kutoka\s+(\d+)\s+(.+?)\s+Tar',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final senderPhone = match.group(2) ?? '';
        final senderName = (match.group(3) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: '$senderName $senderPhone',
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 3d. Credit (income) — "umeweka" variant (cash/cheque deposit)
      // "Ndugu ELISHA  NDUNDULU, umeweka TZS 2210000.00  kwenye akaunti inayoishia 1222, 2026-12-17 13:38:19. Kumb: 602AGPS2635100Dy. NMB Karibu Yako."
      match = RegExp(
        r'umeweka\s+(?:TSH|TZS)\s*([\d,]+(?:\.\d+)?)\s+kwenye\s+akaunti\s+inayoishia\s+(?:na\s+)?\d+',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: 'Deposit',
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 3e. Card purchase — "umelipa ... kwa kadi inayoishia 9444 kwa <merchant>"
      // "Ndugu ELISHA GERSON NDUNDULU, umelipa TZS 30,000.00 kwa kadi inayoishia 9444 kwa NJOMBE FILLING STATION NJOMBE TZ, tarehe 15-DEC-2026 20:12:01. Kumb:101PPRD2634900ZO. Maulizo:0800002002"
      match = RegExp(
        r'umelipa\s+(?:TSH|TZS)\s*([\d,]+(?:\.\d+)?)\s+kwa\s+kadi\s+inayoishia\s+\d+\s+kwa\s+(.+?)(?:,\s*tarehe|\s+tarehe|\.\s*Kumb|\.$|$)',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final merchant = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: merchant,
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
          feeAmount: _extractFee(text),
        );
      }

      // 3f. Airtime purchase (English) — "purchased airtime of TZS 1,000 to <phone>"
      // "Ref: 610TPUP2635000Gd. You have successfully purchased airtime of TZS 1,000 to 255675259341. Date: 16-12-2026 09:57:40. Teleza kidigatali na MshikoFasta"
      match = RegExp(
        r'purchased\s+airtime\s+of\s+(?:TSH|TZS)\s*([\d,]+(?:\.\d+)?)\s+to\s+(\+?\d{9,13})',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final recipient = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'airtime',
          senderOrRecipient: recipient,
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // ── Fallback: old format patterns (may still be used by some NMB channels) ──

      // 4. Old Debit — "Tumekutoa"
      // "Tumekutoa TZS 150,000.00 kwa POS/MERCHANT/0123456789 tarehe 15/05/2026. Salio: TZS 1,250,000.00"
      match = RegExp(
        r'Tumekutoa\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+kwa\s+(.+?)\s+tarehe',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final merchant = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        // Try extracting fee from SMS body first; fall back to tiered tariff
        int? posFee = _extractFee(text);
        if (posFee == null) {
          final lowerMerchant = merchant.toLowerCase();
          if (lowerMerchant.contains('pos') ||
              lowerMerchant.contains('atm') ||
              lowerMerchant.contains('withdrawal') ||
              lowerMerchant.contains('wakala') ||
              lowerMerchant.contains('agent')) {
            if (amt <= 19999) {
              posFee = 1100;
            } else if (amt <= 39999) {
              posFee = 1400;
            } else if (amt <= 99999) {
              posFee = 1600;
            } else if (amt <= 199999) {
              posFee = 1800;
            } else if (amt <= 299999) {
              posFee = 2200;
            } else if (amt <= 399999) {
              posFee = 2400;
            } else if (amt <= 499999) {
              posFee = 2700;
            } else if (amt <= 599999) {
              posFee = 2800;
            } else if (amt <= 799999) {
              posFee = 3000;
            } else {
              posFee = 4000;
            }
          }
        }

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: merchant,
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
          feeAmount: posFee,
        );
      }

      // 5. Old Credit — "Tumeongeza"
      // "Tumeongeza TZS 500,000.00 kutoka SALARY/MONTHLY tarehe 15/05/2026. Salio: TZS 1,750,000.00"
      match = RegExp(
        r'Tumeongeza\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+kutoka\s+(.+?)\s+tarehe',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final source = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: source,
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 6. Old Fees — "Fees:"
      // "Fees: TZS 1,000.00 kwa ATM WITHDRAWAL. Salio: TZS 1,249,000.00"
      match = RegExp(
        r'Fees:\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+kwa\s+(.+?)\.',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final desc = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'fee',
          senderOrRecipient: 'NMB Fee: $desc',
          reference: ref,
          provider: 'NMB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }
    } catch (e) {
      developer.log('NmbBankParser error: $e', name: 'Parser');
    }

    return null;
  }
}

class CrdbBankParser implements SmsParser {
  String _extractReference(String text) {
    final regex = RegExp(r'Ref:\s*([A-Za-z0-9]+)', caseSensitive: false);
    final match = regex.firstMatch(text);
    return match?.group(1) ?? 'CRDB-REF-UNKNOWN';
  }

  int? _extractBalance(String text) {
    final regex = RegExp(
      r'(?:Available|Balance|Bal):\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)',
      caseSensitive: false,
    );
    final match = regex.firstMatch(text);
    if (match != null) {
      return parseAmount(match.group(1) ?? '');
    }
    return null;
  }

  @override
  SmsParsed? parse(String rawSmsBody, DateTime timestamp) {
    final text = rawSmsBody.trim();
    if (SmsClassifier.hasPromotionalLink(text)) return null;

    try {
      // 1. Check for Withdrawal (Debit)
      // Example: "CRDB: Withdrawal TZS 200,000.00 at ATM/Arusha. Available: TZS 800,000.00. Ref: CRDB123"
      final debitRegex = RegExp(
        r'CRDB:\s*Withdrawal\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+at\s+(.+?)\.',
        caseSensitive: false,
      );
      var match = debitRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final merchant = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: merchant,
          reference: ref,
          provider: 'CRDB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 2. Check for Deposit (Credit)
      // Example: "CRDB: Deposit TZS 1,000,000.00 from MPESA. Available: TZS 1,800,000.00. Ref: CRDB456"
      final creditRegex = RegExp(
        r'CRDB:\s*Deposit\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+from\s+(.+?)\.',
        caseSensitive: false,
      );
      match = creditRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final source = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: source,
          reference: ref,
          provider: 'CRDB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 3. Transfer Sent (Expense)
      // "CRDB: Your transfer of TZS 200,000.00 to JOHN DOE has been processed. Available: TZS 600,000.00. Ref: CRDB789"
      final transferSentRegex = RegExp(
        r'CRDB:\s*(?:Your\s+)?transfer\s+of\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+to\s+(.+?)\s+has\s+been\s+processed',
        caseSensitive: false,
      );
      match = transferSentRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final recipient = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: recipient,
          reference: ref,
          provider: 'CRDB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 4. Bill Payment (Expense)
      // "CRDB: You have paid TANESCO for TZS 85,000.00. Available: TZS 515,000.00. Ref: CRDB101"
      final billPaymentRegex = RegExp(
        r'CRDB:\s*You\s+have\s+paid\s+(.+?)\s+for\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)',
        caseSensitive: false,
      );
      match = billPaymentRegex.firstMatch(text);
      if (match != null) {
        final biller = (match.group(1) ?? '').trim();
        final amt = parseAmount(match.group(2) ?? '');
        if (amt <= 0) return null;
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: biller,
          reference: ref,
          provider: 'CRDB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 5. Fee / Charges (Fee)
      // "CRDB: Your account has been charged TZS 1,500.00 for EFT OUTWARD. Available: TZS 513,500.00. Ref: CRDB202"
      final feeRegex = RegExp(
        r'CRDB:\s*(?:Your\s+account\s+has\s+been\s+)?charged\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+for\s+(.+?)\.?\s*(?:Available|Ref|$)',
        caseSensitive: false,
      );
      match = feeRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final desc = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'fee',
          senderOrRecipient: 'CRDB Fee: $desc',
          reference: ref,
          provider: 'CRDB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 6. Salary / Employer Credit (Income)
      // "CRDB: Salary credited: TZS 1,200,000.00 from TELLA LTD. Available: TZS 1,800,000.00. Ref: CRDB303"
      final salaryCreditRegex = RegExp(
        r'CRDB:\s*(?:Salary\s+credited|Salary\s+credit)[:\s]+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+from\s+(.+?)\.?\s*(?:Available|Ref|$)',
        caseSensitive: false,
      );
      match = salaryCreditRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final employer = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: employer,
          reference: ref,
          provider: 'CRDB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 7. Standing Order / Direct Debit (Expense)
      // "CRDB: Standing order of TZS 250,000.00 to ACME INSURANCE has been processed. Available: TZS 265,000.00. Ref: CRDB404"
      final standingOrderRegex = RegExp(
        r'CRDB:\s*Standing\s+order\s+of\s+(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+to\s+(.+?)\s+has\s+been\s+processed',
        caseSensitive: false,
      );
      match = standingOrderRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final recipient = (match.group(2) ?? '').trim();
        final ref = _extractReference(text);
        final bal = _extractBalance(text);

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: recipient,
          reference: ref,
          provider: 'CRDB_Bank',
          balanceAfter: bal,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }
    } catch (e) {
      developer.log('CrdbBankParser error: $e', name: 'Parser');
    }

    return null;
  }
}

class NbcBankParser implements SmsParser {
  String _extractReference(String text) {
    final regex = RegExp(r'Ref:\s*([A-Za-z0-9]+)', caseSensitive: false);
    final match = regex.firstMatch(text);
    return match?.group(1) ?? 'NBC-REF-UNKNOWN';
  }

  int? _extractFee(String text) {
    final adaRegex = RegExp(
      r'Ada(?:\s+ya\s+\w+)?:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final adaMatch = adaRegex.firstMatch(text);
    if (adaMatch != null) {
      return parseAmount(adaMatch.group(1) ?? '');
    }

    final feeRegex = RegExp(
      r'Fee\s*:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final feeMatch = feeRegex.firstMatch(text);
    if (feeMatch != null) {
      return parseAmount(feeMatch.group(1) ?? '');
    }

    final chargesRegex = RegExp(
      r'Charges?\s*:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final chargesMatch = chargesRegex.firstMatch(text);
    if (chargesMatch != null) {
      return parseAmount(chargesMatch.group(1) ?? '');
    }

    final kodiRegex = RegExp(
      r'Kodi\s*:?\s*(?:TZS|Tsh)?\s*([\d,]+)',
      caseSensitive: false,
    );
    final kodiMatch = kodiRegex.firstMatch(text);
    if (kodiMatch != null) {
      return parseAmount(kodiMatch.group(1) ?? '');
    }

    return null;
  }

  @override
  SmsParsed? parse(String rawSmsBody, DateTime timestamp) {
    final text = rawSmsBody.trim();
    if (SmsClassifier.hasPromotionalLink(text)) return null;

    try {
      // 1. Check for Debited
      // Example: "NBC: TZS 50,000.00 debited from acct ****1234. Desc: AIRTIME. Bal: TZS 450,000.00"
      final debitRegex = RegExp(
        r'NBC:\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+debited\s+from\s+acct\s+(.+?)\.\s*Desc:\s*(.+?)\.\s*Bal:\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)',
        caseSensitive: false,
      );
      var match = debitRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final acct = (match.group(2) ?? '').trim();
        final desc = (match.group(3) ?? '').trim();
        final bal = parseAmount(match.group(4) ?? '');
        final ref = _extractReference(text);
        final fee = _extractFee(text);
        final dateStr =
            '${timestamp.day.toString().padLeft(2, '0')}'
            '${timestamp.month.toString().padLeft(2, '0')}'
            '${timestamp.year}';
        final timeStr =
            '${timestamp.hour.toString().padLeft(2, '0')}'
            '${timestamp.minute.toString().padLeft(2, '0')}'
            '${timestamp.second.toString().padLeft(2, '0')}';

        return SmsParsed(
          amount: amt,
          type: 'expense',
          senderOrRecipient: '$desc (Acct: $acct)',
          reference: ref.isEmpty || ref == 'NBC-REF-UNKNOWN'
              ? 'NBC-$dateStr-$timeStr-$amt'
              : ref,
          provider: 'NBC_Bank',
          balanceAfter: bal,
          feeAmount: fee,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }

      // 2. Check for Credited
      // Example: "NBC: TZS 300,000.00 credited to acct ****1234. Desc: SALARY. Bal: TZS 750,000.00"
      final creditRegex = RegExp(
        r'NBC:\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)\s+credited\s+to\s+acct\s+(.+?)\.\s*Desc:\s*(.+?)\.\s*Bal:\s*(?:TZS|Tsh)?\s*([\d,]+(?:\.[\d]{2})?)',
        caseSensitive: false,
      );
      match = creditRegex.firstMatch(text);
      if (match != null) {
        final amt = parseAmount(match.group(1) ?? '');
        if (amt <= 0) return null;
        final acct = (match.group(2) ?? '').trim();
        final desc = (match.group(3) ?? '').trim();
        final bal = parseAmount(match.group(4) ?? '');
        final ref = _extractReference(text);
        final fee = _extractFee(text);
        final dateStr =
            '${timestamp.day.toString().padLeft(2, '0')}'
            '${timestamp.month.toString().padLeft(2, '0')}'
            '${timestamp.year}';
        final timeStr =
            '${timestamp.hour.toString().padLeft(2, '0')}'
            '${timestamp.minute.toString().padLeft(2, '0')}'
            '${timestamp.second.toString().padLeft(2, '0')}';

        return SmsParsed(
          amount: amt,
          type: 'income',
          senderOrRecipient: '$desc (Acct: $acct)',
          reference: ref.isEmpty || ref == 'NBC-REF-UNKNOWN'
              ? 'NBC-$dateStr-$timeStr-$amt'
              : ref,
          provider: 'NBC_Bank',
          balanceAfter: bal,
          feeAmount: fee,
          timestamp: timestamp,
          rawSmsBody: text,
        );
      }
    } catch (e) {
      developer.log('NbcBankParser error: $e', name: 'Parser');
    }

    return null;
  }
}
