import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/domain/sms/parsers/mpesa_tz_parser.dart';
import 'package:pesaflow/domain/sms/parsers/airtel_tz_parser.dart';
import 'package:pesaflow/domain/sms/parsers/mixx_parser.dart';
import 'package:pesaflow/domain/sms/parsers/halopesa_parser.dart';
import 'package:pesaflow/domain/sms/parsers/bank_base.dart';
import 'package:pesaflow/domain/sms/parsers/selcom_pesa_parser.dart';
import 'package:pesaflow/domain/sms/parsers/generic_fallback_parser.dart';
import 'package:pesaflow/domain/sms/provider_matcher.dart';
import 'package:pesaflow/domain/sms/sms_classifier.dart';
import 'package:pesaflow/domain/sms/parsers/sms_parser_interface.dart';

import 'fixtures/sms_corpus.dart';

void main() {
  final now = DateTime(2026, 5, 15, 14, 30);

  // ===========================================================================
  // Provider Matcher Tests
  // ===========================================================================
  group('ProviderMatcher', () {
    test('matches M-Pesa shortcodes', () {
      expect(ProviderMatcher.matchProvider('M-PESA'), 'M-Pesa_TZ');
      expect(ProviderMatcher.matchProvider('VODACOM'), 'M-Pesa_TZ');
      expect(ProviderMatcher.matchProvider('m-pesa'), 'M-Pesa_TZ');
      expect(ProviderMatcher.matchProvider('MPESA'), 'M-Pesa_TZ');
    });

    test('matches Airtel Money shortcodes', () {
      expect(ProviderMatcher.matchProvider('AIRTEL'), 'AirtelMoney_TZ');
      expect(ProviderMatcher.matchProvider('AIRTEL MONEY'), 'AirtelMoney_TZ');
      expect(ProviderMatcher.matchProvider('Airtel'), 'AirtelMoney_TZ');
    });

    test('matches Tigo/Mixx/Yas shortcodes', () {
      expect(ProviderMatcher.matchProvider('TIGO'), 'TigoPesa_TZ');
      expect(ProviderMatcher.matchProvider('MIXX'), 'TigoPesa_TZ');
      expect(ProviderMatcher.matchProvider('YAS'), 'TigoPesa_TZ');
      expect(ProviderMatcher.matchProvider('T-PESA'), 'TigoPesa_TZ');
    });

    test('matches Halopesa shortcodes', () {
      expect(ProviderMatcher.matchProvider('HALOPESA'), 'Halopesa_TZ');
      expect(ProviderMatcher.matchProvider('HALO'), 'Halopesa_TZ');
    });

    test('matches bank shortcodes', () {
      expect(ProviderMatcher.matchProvider('NMB'), 'NMB_Bank');
      expect(ProviderMatcher.matchProvider('CRDB'), 'CRDB_Bank');
      expect(ProviderMatcher.matchProvider('NBC'), 'NBC_Bank');
    });

    test('matches Selcom shortcodes', () {
      expect(ProviderMatcher.matchProvider('SELCOM'), 'SelcomPesa_TZ');
      expect(ProviderMatcher.matchProvider('SelcomPesa'), 'SelcomPesa_TZ');
    });

    test(
      'body-fallback: NMB card alert from a numeric shortcode routes to NMB',
      () {
        // "kadi inayoishia" (card ending) and the NMB care number identify the
        // sender; the message never says "NMB" or "akaunti inayoishia".
        final result = ProviderMatcher.matchProvider(
          '15200',
          body: 'Ndugu ELISHA GERSON NDUNDULU, umelipa TZS 30,000.00 kwa kadi inayoishia 9444 kwa NJOMBE FILLING STATION NJOMBE TZ, tarehe 15-DEC-2026 20:12:01. Kumb:101PPRD2634900ZO. Maulizo:0800002002',
        );
        expect(result, 'NMB_Bank');
      },
    );

    test(
      'body-fallback: NMB airtime alert from a numeric shortcode routes to NMB',
      () {
        // Fully English, no NMB marker except the "MshikoFasta" sign-off.
        final result = ProviderMatcher.matchProvider(
          '15200',
          body: 'Ref: 610TPUP2635000Gd. You have successfully purchased airtime of TZS 1,000 to 255675259341. Date: 16-12-2026 09:57:40. Teleza kidigatali na MshikoFasta',
        );
        expect(result, 'NMB_Bank');
      },
    );

    test('body-fallback cross-provider: Tigo SMS mentioning M-Pesa recipient routes to Tigo', () {
      // A Tigo SMS sent from a numeric shortcode, body mentions "M-Pesa" as
      // the recipient — should NOT route to M-Pesa_TZ.
      // The ownership signal "MIXX BY YAS" identifies it as Tigo.
      final result = ProviderMatcher.matchProvider(
        '15071',
        body: 'ABC123DF Confirmed. Tsh 150,000.00 sent to TIPS-Mixx By Yas for account 255763559341 on 3/6/26. Total fee Tsh3,500.00. Balance is Tsh2,561.00',
      );
      expect(result, 'TigoPesa_TZ');
    });

    test('body-fallback cross-provider: Tigo SMS mentioning Airtel receiver routes to Tigo', () {
      // Tigo SMS with "Airtel receiver" in the body — should route to Tigo,
      // not Airtel. The ownership signal "NEW MIXX BALANCE" identifies it.
      final result = ProviderMatcher.matchProvider(
        '15071',
        body: 'You have sent TSh 20,000 to Airtel receiver STEPHAN MWAKALASYA - 255787273486. Charges TSh 540. New Mixx balance is TSh 311,708.',
      );
      expect(result, 'TigoPesa_TZ');
    });

    test('body-fallback cross-provider: M-Pesa SMS from numeric shortcode routes correctly', () {
      // An M-Pesa SMS from a numeric shortcode — should route to M-Pesa.
      final result = ProviderMatcher.matchProvider(
        '15050',
        body: 'Z10DN636 Confirmed.You have received Tsh50,000 from FREDRICK KIMARO on 27/1/14 at 1:19 PM New M-PESA balance is Tsh214,676',
      );
      expect(result, 'M-Pesa_TZ');
    });

    test('body-fallback cross-provider: Tigo Cash-In from numeric shortcode routes to Tigo', () {
      final result = ProviderMatcher.matchProvider(
        '15055',
        body: 'Cash-In of TSh 143,000 from Agent - ELIZA NYONDO is successful. New balance is TSh 143,000.',
      );
      expect(result, 'TigoPesa_TZ');
    });

    test(
      'body-fallback: Tigo Bustisha loan from numeric shortcode routes to Tigo',
      () {
        final result = ProviderMatcher.matchProvider(
          '15099',
          body: 'You have successfully paid your Bustisha Balance by TSh 117,904.55. Your outstanding balance: TSh 8,330.60.',
        );
        expect(result, 'TigoPesa_TZ');
      },
    );
  });

  // ===========================================================================
  // M-Pesa Tanzania Parser Tests
  // ===========================================================================
  group('MpesaTzParser', () {
    final parser = MpesaTzParser();

    test('parses received money (income)', () {
      const sms =
          'Pesa zimewekwa Tsh 50,000.00 na John Doe tarehe 15/5/2026 saa 14:30. Rej: P65AB1C2D. Salio: Tsh 250,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 5000000); // 50,000.00 * 100
      expect(result.senderOrRecipient, 'John Doe');
      expect(result.reference, 'P65AB1C2D');
      expect(result.provider, 'M-Pesa_TZ');
      expect(result.balanceAfter, 25000000); // 250,000.00 * 100
    });

    test('parses sent money (expense)', () {
      const sms =
          'Umetuma Tsh 30,000.00 kwa Jane Doe tarehe 15/5/2026 saa 10:00. Rej: P65XYZ123. Salio: Tsh 220,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 3000000); // 30,000.00 * 100
      expect(result.senderOrRecipient, 'Jane Doe');
      expect(result.reference, 'P65XYZ123');
      expect(result.balanceAfter, 22000000); // 220,000.00 * 100
    });

    test('parses airtime purchase', () {
      const sms =
          'Umenunua airtime Tsh 5,000.00 kwa 0712345678 tarehe 15/5/2026. Rej: A65ABC. Salio: Tsh 215,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'airtime');
      expect(result.amount, 500000); // 5,000.00 * 100
      expect(result.reference, 'A65ABC');
      expect(result.balanceAfter, 21500000);
    });

    test('parses service fee', () {
      const sms =
          'Kodi ya kuhudumia Tsh 500.00 tarehe 15/5/2026. Salio: Tsh 214,500.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'fee');
      expect(result.amount, 50000); // 500.00 * 100
      expect(result.balanceAfter, 21450000);
    });

    test('returns null for unrecognized SMS', () {
      const sms = 'Habari! Jiunge na promo yetu ya wiki hii.';
      final result = parser.parse(sms, now);
      expect(result, isNull);
    });

    test('handles amounts without decimals', () {
      const sms =
          'Pesa zimewekwa Tsh 10,000 na Ali Hassan tarehe 15/5/2026 saa 09:00. Rej: PABC123. Salio: Tsh 60,000';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.amount, 1000000); // 10,000 * 100
      expect(result.balanceAfter, 6000000);
    });

    // === English-format tests (Vodacom Tanzania) ===

    test('ENGLISH: parses received money (income)', () {
      const sms =
          'Z10DN636 Confirmed.You have received Tsh50,000 from FREDRICK KIMARO on 27/1/14 at 1:19 PM New M-PESA balance is Tsh214,676';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 5000000); // 50,000 * 100
      expect(result.senderOrRecipient, 'FREDRICK KIMARO');
      expect(result.reference, 'Z10DN636');
      expect(result.provider, 'M-Pesa_TZ');
      expect(result.balanceAfter, 21467600); // 214,676 * 100
    });

    test('ENGLISH: parses sent money (expense)', () {
      const sms =
          'AB12CD34 Confirmed.You have sent Tsh30,000 to JANE DOE on 27/1/14 at 1:19 PM New M-PESA balance is Tsh184,676';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 3000000);
      expect(result.senderOrRecipient, 'JANE DOE');
      expect(result.reference, 'AB12CD34');
      expect(result.balanceAfter, 18467600);
    });

    test('ENGLISH: parses paid bills (expense)', () {
      const sms =
          'EF56GH78 Confirmed.You have paid Tsh100,000 to ZESA BILLS on 27/1/14 at 1:19 PM New M-PESA balance is Tsh79,676';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 10000000);
      expect(result.senderOrRecipient, 'ZESA BILLS');
      expect(result.reference, 'EF56GH78');
      expect(result.balanceAfter, 7967600);
    });

    test('ENGLISH: parses airtime purchase', () {
      const sms =
          'IJ90KL12 Confirmed.You have bought airtime of Tsh5,000 on 27/1/14 at 1:19 PM New M-PESA balance is Tsh74,676';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'airtime');
      expect(result.amount, 500000);
      expect(result.reference, 'IJ90KL12');
      expect(result.balanceAfter, 7467600);
    });

    test('ENGLISH: parses transaction fee', () {
      const sms =
          'Transaction cost Tsh500 on 27/1/14 at 1:19 PM New M-PESA balance is Tsh74,176';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'fee');
      expect(result.amount, 50000);
      expect(result.balanceAfter, 7417600);
    });

    test('Swahili format without tarehe', () {
      const sms =
          'Pesa zimewekwa Tsh 50,000.00 na John Doe. Rej: P65AB1C2D. Salio: Tsh 250,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 5000000);
      expect(result.senderOrRecipient, 'John Doe');
      expect(result.reference, 'P65AB1C2D');
      expect(result.balanceAfter, 25000000);
    });

    test('ENGLISH format with dashed dates', () {
      const sms =
          'Z10DN636 Confirmed.You have received Tsh50,000 from FREDRICK KIMARO on 2026-05-15 at 14:30 New M-PESA balance is Tsh214,676';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 5000000);
      expect(result.senderOrRecipient, 'FREDRICK KIMARO');
      expect(result.reference, 'Z10DN636');
      expect(result.balanceAfter, 21467600);
    });
  });

  // ===========================================================================
  // Airtel Money Tanzania Parser Tests
  // ===========================================================================
  group('AirtelTzParser', () {
    final parser = AirtelTzParser();

    test('parses received money', () {
      const sms =
          'Umepokea Tsh 45,000.00 kutoka kwa 0712345678. Rej: AT123456. Salio: Tsh 300,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 4500000);
      expect(result.senderOrRecipient, '0712345678');
      expect(result.reference, 'AT123456');
      expect(result.balanceAfter, 30000000);
    });

    test('parses sent money', () {
      const sms =
          'Umetuma Tsh 20,000.00 kwa 0765432198. Rej: AT654321. Salio: Tsh 280,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 2000000);
      expect(result.senderOrRecipient, '0765432198');
      expect(result.reference, 'AT654321');
      expect(result.balanceAfter, 28000000);
    });

    test('parses agent deposit', () {
      const sms =
          'Umeweka Tsh 100,000.00 kwenye Airtel Money. Salio: Tsh 380,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 10000000);
      expect(result.senderOrRecipient, 'Airtel Money Agent Deposit');
      expect(result.balanceAfter, 38000000);
    });

    test('returns null for unrecognized SMS', () {
      const sms = 'Airtel rewards! Pata data bure.';
      final result = parser.parse(sms, now);
      expect(result, isNull);
    });

    test('ENGLISH: parses received money', () {
      const sms =
          'You have received TZS 45,000.00 from 0712345678. TxnID: AT123456. Balance: TZS 300,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 4500000);
      expect(result.senderOrRecipient, '0712345678');
      expect(result.reference, 'AT123456');
      expect(result.balanceAfter, 30000000);
    });

    test('ENGLISH: parses sent money', () {
      const sms =
          'You have sent TZS 20,000.00 to 0765432198. TxnID: AT654321. Balance: TZS 280,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 2000000);
      expect(result.senderOrRecipient, '0765432198');
      expect(result.reference, 'AT654321');
      expect(result.balanceAfter, 28000000);
    });

    test('ENGLISH: parses agent deposit', () {
      const sms =
          'You have deposited TZS 100,000.00 to Airtel Money. Balance: TZS 380,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 10000000);
      expect(result.senderOrRecipient, 'Airtel Money Agent Deposit');
      expect(result.balanceAfter, 38000000);
    });

    test('extracts names in Swahili', () {
      const sms =
          'Umepokea Tsh 45,000.00 kutoka kwa JOHN DOE tarehe 15/05/2026. Rej: AT123456. Salio: Tsh 300,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.senderOrRecipient, 'JOHN DOE');
    });
  });

  // ===========================================================================
  // Tigo Pesa / Mixx Parser Tests
  // ===========================================================================
  group('MixxParser', () {
    final parser = MixxParser();

    test('parses received money', () {
      const sms =
          'Umepokea TZS 25,000.00 kutoka kwa 0712345678. Kumbukumbu: MX789012. Salio: TZS 150,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 2500000);
      expect(result.senderOrRecipient, '0712345678');
      expect(result.reference, 'MX789012');
      expect(result.provider, 'TigoPesa_TZ');
      expect(result.balanceAfter, 15000000);
    });

    test('parses sent money', () {
      const sms =
          'Umetuma TZS 15,000.00 kwa 0765432198. Kumbukumbu: MX210987. Salio: TZS 135,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 1500000);
      expect(result.reference, 'MX210987');
      expect(result.balanceAfter, 13500000);
    });

    test('parses bundle/package purchase', () {
      const sms = 'Ununuzi wa kifurushi TZS 3,000.00. Salio: TZS 132,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'airtime');
      expect(result.amount, 300000);
      expect(result.balanceAfter, 13200000);
    });

    // === English-format tests (Mixx by Yas) ===

    test('ENGLISH: parses sent money (expense)', () {
      const sms =
          'You have sent TSh 20,000 to Airtel receiver STEPHAN MWAKALASYA - 255787273486. Charges TSh 540. VAT TSh 82. New balance is TSh 311,708. TxnID: 26706282103620. 22/05/26 18:19 Please wait for confirmation.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 2000000);
      expect(
        result.senderOrRecipient,
        'Airtel receiver STEPHAN MWAKALASYA - 255787273486',
      );
      expect(result.reference, '26706282103620');
      expect(result.provider, 'TigoPesa_TZ');
      expect(result.balanceAfter, 31170800);
    });

    test('ENGLISH: parses cash-in (income)', () {
      const sms =
          'Cash-In of TSh 143,000 from Agent - ELIZA  NYONDO is successful. New balance is TSh 143,000. TxnId: 26694528075313. 22/05/26 15:48.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 14300000);
      expect(result.senderOrRecipient, 'Agent - ELIZA  NYONDO');
      expect(result.reference, '26694528075313');
      expect(result.provider, 'TigoPesa_TZ');
      expect(result.balanceAfter, 14300000);
    });

    test('ENGLISH: parses received money with TZS', () {
      const sms =
          'You have received TZS 25,000.00 from 0712345678. TxnID: MX789012. Balance: TZS 150,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 2500000);
      expect(result.senderOrRecipient, '0712345678');
      expect(result.reference, 'MX789012');
      expect(result.balanceAfter, 15000000);
    });

    test('extracts names in Swahili received', () {
      const sms =
          'Umepokea TZS 25,000.00 kutoka kwa JOHN DOE tarehe 15/05/2026. Kumbukumbu: MX789012. Salio: TZS 150,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.senderOrRecipient, 'JOHN DOE');
    });

    test('parses Malipo yamekamilika kwenda (Nivushe Plus)', () {
      const sms =
          'Malipo yamekamilika kwenda Nivushe Plus, Kiasi Tsh645,728. Salio jipya ni Tsh 47,272. Ada Tsh 0. VAT TSh 0. Kumbukumbu no.26394529507543. 21/05/26 16:25.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 64572800);
      expect(result.senderOrRecipient, 'Nivushe Plus');
      expect(result.reference, '26394529507543');
      expect(result.provider, 'TigoPesa_TZ');
      expect(result.balanceAfter, 4727200);
    });

    test('parses paid balance (Bustisha loan repayment)', () {
      const sms =
          'You have successfully paid your Bustisha Balance by TSh 117,904.55. Your outstanding balance: TSh 8,330.60. New balance: TSh 0. TxnID: 26794215512428. Loan ID: 202606081844181845670752806590. 10/06/26 10:38.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 11790455);
      expect(result.senderOrRecipient, 'Bustisha');
      expect(result.reference, '26794215512428');
      expect(result.provider, 'TigoPesa_TZ');
      expect(result.balanceAfter, isNull); // loan balance, not wallet balance
    });

    test('parses Malipo with Kumbukumbu no. reference', () {
      const sms =
          'Malipo yamekamilika kwenda Nivushe Plus, Kiasi Tsh645,728. Salio jipya ni Tsh 47,272. Ada Tsh 0. VAT TSh 0. Kumbukumbu no.26394529507543. 21/05/26 16:25.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.reference, '26394529507543');
    });

    // ── New Mixx By Yas patterns ──

    test('SWAHILI: parses Umehamisha (transfer sent)', () {
      const sms =
          'Umehamisha TZS 10,000 kwenda 0712345678. Kumbukumbu: MX789012. Salio: TZS 50,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 1000000);
      expect(result.senderOrRecipient, '0712345678');
      expect(result.reference, 'MX789012');
      expect(result.balanceAfter, 5000000);
    });

    test('SWAHILI: parses Umewekwa (deposit)', () {
      const sms =
          'Umewekwa TZS 50,000.00 na JOHN DOE. Kumbukumbu: MX789012. Salio: TZS 200,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 5000000);
      expect(result.senderOrRecipient, 'JOHN DOE');
      expect(result.reference, 'MX789012');
      expect(result.balanceAfter, 20000000);
    });

    test('SWAHILI: parses Zimewekwa (money deposited)', () {
      const sms =
          'Zimewekwa TZS 30,000.00 na 0712345678. Kumbukumbu: MX789012. Salio: TZS 180,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 3000000);
      expect(result.senderOrRecipient, '0712345678');
    });

    test('SWAHILI: parses Umenunua airtime (airtime purchase)', () {
      const sms = 'Umenunua airtime TZS 5,000. Salio: TZS 195,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'airtime');
      expect(result.amount, 500000);
      expect(result.balanceAfter, 19500000);
    });

    test('SWAHILI: parses Tumekutoa (fee deduction)', () {
      const sms =
          'Tumekutoa TZS 2,000 kwa ada ya huduma. Salio: TZS 198,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'fee');
      expect(result.amount, 200000);
      expect(result.senderOrRecipient, 'Tigo Pesa Service Fee');
      expect(result.balanceAfter, 19800000);
    });

    test('SWAHILI: parses Umekopeshwa (loan received)', () {
      const sms =
          'Umekopeshwa TZS 100,000. Maliza ndani ya siku 30. Rej: MX789012. Salio: TZS 200,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'loan');
      expect(result.amount, 10000000);
      expect(result.reference, 'MX789012');
      expect(result.balanceAfter, 20000000);
    });

    test('ENGLISH: Confirmed prefix received money', () {
      const sms =
          'ABC123DF Confirmed. You have received TZS 25,000.00 from JOHN DOE on 15/06/26. New balance is TZS 150,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 2500000);
      expect(result.senderOrRecipient, 'JOHN DOE');
      expect(result.reference, 'ABC123DF');
      expect(result.balanceAfter, 15000000);
    });

    test('ENGLISH: Confirmed prefix sent money (modern format)', () {
      const sms =
          'ABC123DF Confirmed. Tsh 150,000.00 sent to TIPS-Mixx By Yas for account 255763559341 on 3/6/26. Total fee Tsh 3,500. Balance is Tsh 2,561.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 15000000);
      expect(result.senderOrRecipient, 'TIPS-Mixx By Yas');
      expect(result.reference, 'ABC123DF');
    });

    test('ENGLISH: Confirmed prefix you have sent', () {
      const sms =
          'ABC123DF Confirmed. You have sent TSh 20,000 to STEPHAN MWAKALASYA on 3/6/26. New balance is TSh 311,708.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 2000000);
      expect(result.senderOrRecipient, 'STEPHAN MWAKALASYA');
      expect(result.balanceAfter, 31170800);
    });

    test('ENGLISH: parses You have paid (payment to merchant)', () {
      const sms =
          'You have paid TSh 30,000 to Merchant XYZ. New balance is TSh 120,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 3000000);
      expect(result.senderOrRecipient, 'Merchant XYZ');
      expect(result.balanceAfter, 12000000);
    });

    test('ENGLISH: parses credited with (wallet deposit)', () {
      const sms =
          'Your Mixx wallet has been credited with TZS 500,000.00 from 0712345678 on 15/06/26.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 50000000);
      expect(result.senderOrRecipient, '0712345678');
    });

    test('ENGLISH: parses withdrawal from agent', () {
      const sms =
          'Withdrawal of TSh 50,000 from Agent - JANE DOE is successful. New balance is TSh 100,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 5000000);
      expect(result.senderOrRecipient, 'Agent - JANE DOE');
      expect(result.balanceAfter, 10000000);
    });

    test('ENGLISH: Confirmed prefix airtime purchase', () {
      const sms =
          'ABC123DF Confirmed. You have bought airtime of TSh 5,000 on 15/06/26. New balance is TSh 195,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'airtime');
      expect(result.amount, 500000);
      expect(result.reference, 'ABC123DF');
      expect(result.balanceAfter, 19500000);
    });

    test('ENGLISH: Money sent successfully to (modern Mixx balance-first format)', () {
      const sms =
          'New Bal TSh 200. Money sent successfully to Sporty Bet, Biller Code: 190190, Ref No: 255675259341.Amt TSh 7,500, Total Charges TSh 300.(Fees TSh 0, Levy TSh 0), VAT TSh 46.TxnID: 26693868497442.11/07/26 20:32. The transaction has been submitted successfully..';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 750000);
      expect(result.senderOrRecipient, 'Sporty Bet');
      expect(result.reference, '26693868497442');
      expect(result.balanceAfter, 20000);
    });

    test('ENGLISH: parses Payment Successful to (bill/bet payment)', () {
      const sms =
          'Payment Successful to Sporty Bet PUSH, Amount TSh 25,000. New Balance TSh 370. Charges TSh 500. VAT TSh 76. TxnID: 26607196230775.26/08/26 19:12.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 2500000);
      expect(result.senderOrRecipient, 'Sporty Bet PUSH');
      expect(result.reference, '26607196230775');
      expect(result.provider, 'TigoPesa_TZ');
      expect(result.balanceAfter, 37000);
      expect(result.feeAmount, 50000); // Charges TSh 500 (no colon)
    });

    test('ENGLISH: Payment Successful without VAT', () {
      const sms =
          'Payment Successful to LUKU PREPAID, Amount TSh 10,000. New Balance TSh 5,200. Charges TSh 0. TxnID: 26712345678901.25/08/26 10:00.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 1000000);
      expect(result.senderOrRecipient, 'LUKU PREPAID');
      expect(result.reference, '26712345678901');
      expect(result.balanceAfter, 520000);
      expect(result.feeAmount, 0);
    });

    test('SWAHILI: parses Malipo yamefanikiwa (payment successful)', () {
      const sms =
          'Malipo yamefanikiwa kwenda Sporty Bet PUSH, Kiasi Tsh 25,000. Salio jipya ni Tsh 370. Ada Tsh 500. VAT TSh 76. Kumbukumbu no.26607196230775. 26/08/26 19:12.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 2500000);
      expect(result.senderOrRecipient, 'Sporty Bet PUSH');
      expect(result.reference, '26607196230775');
      expect(result.provider, 'TigoPesa_TZ');
      expect(result.balanceAfter, 37000);
      expect(result.feeAmount, 50000);
    });

    test('fee extraction works without colon (Charges TSh 540)', () {
      const sms =
          'You have sent TSh 20,000 to JOHN DOE. Charges TSh 540. New balance is TSh 311,708. TxnID: 26706282103620.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.feeAmount, 54000);
    });
  });

  // ===========================================================================
  // Halopesa Parser Tests
  // ===========================================================================
  group('HalopesaParser', () {
    final parser = HalopesaParser();

    test('parses received money', () {
      const sms =
          'Umepokea TZS 10,000.00 kutoka kwa 0621234567. Rej: HP12345. Salio: TZS 50,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 1000000);
      expect(result.reference, 'HP12345');
      expect(result.provider, 'Halopesa_TZ');
      expect(result.balanceAfter, 5000000);
    });

    test('parses sent money', () {
      const sms =
          'Umetuma TZS 5,000.00 kwa 0627654321. Rej: HP54321. Salio: TZS 45,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 500000);
      expect(result.reference, 'HP54321');
      expect(result.balanceAfter, 4500000);
    });

    test('ENGLISH: parses received money', () {
      const sms =
          'You have received TZS 10,000.00 from 0621234567. Ref: HP12345. Balance: TZS 50,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 1000000);
      expect(result.senderOrRecipient, '0621234567');
      expect(result.reference, 'HP12345');
      expect(result.balanceAfter, 5000000);
    });

    test('ENGLISH: parses sent money', () {
      const sms =
          'You have sent TZS 5,000.00 to 0627654321. Ref: HP54321. Balance: TZS 45,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 500000);
      expect(result.senderOrRecipient, '0627654321');
      expect(result.reference, 'HP54321');
      expect(result.balanceAfter, 4500000);
    });
  });

  // ===========================================================================
  // NMB Bank Parser Tests
  // ===========================================================================
  group('NmbBankParser', () {
    final parser = NmbBankParser();

    test('parses debit (POS/merchant payment)', () {
      const sms =
          'Tumekutoa TZS 150,000.00 kwa POS/MERCHANT/0123456789 tarehe 15/05/2026. Salio: TZS 1,250,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 15000000);
      expect(result.senderOrRecipient, 'POS/MERCHANT/0123456789');
      expect(result.provider, 'NMB_Bank');
      expect(result.balanceAfter, 125000000);
    });

    test('parses credit (salary deposit)', () {
      const sms =
          'Tumeongeza TZS 500,000.00 kutoka SALARY/MONTHLY tarehe 15/05/2026. Salio: TZS 1,750,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 50000000);
      expect(result.senderOrRecipient, 'SALARY/MONTHLY');
      expect(result.balanceAfter, 175000000);
    });

    test('parses fees (ATM withdrawal fee)', () {
      const sms =
          'Fees: TZS 1,000.00 kwa ATM WITHDRAWAL. Salio: TZS 1,249,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'fee');
      expect(result.amount, 100000);
      expect(result.senderOrRecipient, contains('ATM WITHDRAWAL'));
      expect(result.balanceAfter, 124900000);
    });

    test('parses card purchase (umelipa kwa kadi)', () {
      const sms =
          'Ndugu ELISHA GERSON NDUNDULU, umelipa TZS 30,000.00 kwa kadi inayoishia 9444 kwa NJOMBE FILLING STATION NJOMBE TZ, tarehe 15-DEC-2026 20:12:01. Kumb:101PPRD2634900ZO. Maulizo:0800002002';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 3000000);
      expect(result.senderOrRecipient, 'NJOMBE FILLING STATION NJOMBE TZ');
      expect(result.reference, 'NMB-101PPRD2634900ZO');
      expect(result.provider, 'NMB_Bank');
    });

    test('parses English airtime purchase', () {
      const sms =
          'Ref: 610TPUP2635000Gd. You have successfully purchased airtime of TZS 1,000 to 255675259341. Date: 16-12-2026 09:57:40. Teleza kidigatali na MshikoFasta';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'airtime');
      expect(result.amount, 100000);
      expect(result.senderOrRecipient, '255675259341');
      expect(result.reference, 'NMB-610TPUP2635000Gd');
      expect(result.provider, 'NMB_Bank');
    });

    test('parses deposit (umeweka variant, double spaces)', () {
      // Real NMB alert: "umeweka" (not "kimewekwa"), no "yako", and a comma
      // before the date. Double spaces appear after the name and the amount.
      const sms =
          'Ndugu ELISHA  NDUNDULU, umeweka TZS 2210000.00  kwenye akaunti inayoishia 1222, 2026-12-17 13:38:19. Kumb: 602AGPS2635100Dy. NMB Karibu Yako.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 221000000);
      expect(result.senderOrRecipient, 'Deposit');
      expect(result.reference, 'NMB-602AGPS2635100Dy');
      expect(result.provider, 'NMB_Bank');
    });

    test('parses credit (umepokea kutoka kwa variant)', () {
      const sms =
          'Ndugu ELISHA GERSON NDUNDULU, umepokea TZS 5,000,000.00 kwenye akaunti inayoishia 1222 kutoka kwa ALEX SAMWEL MAPUNDA, 27-AUG-2026 17:29:15. Kumb: 610FTIT262391237. NMB Karibu Yako.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 500000000);
      expect(result.senderOrRecipient, 'ALEX SAMWEL MAPUNDA');
      expect(result.reference, 'NMB-610FTIT262391237');
      expect(result.provider, 'NMB_Bank');
    });

    test('parses credit (umepokea direct deposit variant without sender)', () {
      const sms =
          'Ndugu ELISHA GERSON NDUNDULU, umepokea TZS 350,000.00 kwenye akaunti inayoishia 1222 tarehe 08-OCT-2026 20:49:15. Kumb: 101TPFT26281AHG6. NMB Karibu Yako.';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 35000000);
      expect(result.senderOrRecipient, 'Deposit');
      expect(result.reference, 'NMB-101TPFT26281AHG6');
      expect(result.provider, 'NMB_Bank');
    });

    test('parses debit (Kimetumwa) with fee in SMS body', () {
      const sms =
          'Kumb: GWX102246282556 Imethibitishwa.\nKiasi cha TSH334,500 kimetumwa kutoka katika akaunti inayoishia na 1222 kwenda ELISHA NDUNDULU 255763559341. Ada: TZS 2,000\nTarehe:10-06-2026 20:11:13. Salio: TZS 1,000,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 33450000);
      expect(result.senderOrRecipient, 'ELISHA NDUNDULU 255763559341');
      expect(result.feeAmount, 200000);
      expect(result.balanceAfter, 100000000);
    });

    test('parses debit (Kimetumwa) without fee in SMS body', () {
      const sms =
          'Kumb: GWX102246282556 Imethibitishwa.\nKiasi cha TSH334,500 kimetumwa kutoka katika akaunti inayoishia na 1222 kwenda ELISHA NDUNDULU 255763559341.\nTarehe:10-06-2026 20:11:13';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 33450000);
      expect(result.feeAmount, isNull);
    });
  });

  // ===========================================================================
  // CRDB Bank Parser Tests
  // ===========================================================================
  group('CrdbBankParser', () {
    final parser = CrdbBankParser();

    test('parses withdrawal (debit)', () {
      const sms =
          'CRDB: Withdrawal TZS 200,000.00 at ATM/Arusha. Available: TZS 800,000.00. Ref: CRDB123';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 20000000);
      expect(result.senderOrRecipient, 'ATM/Arusha');
      expect(result.reference, 'CRDB123');
      expect(result.provider, 'CRDB_Bank');
      expect(result.balanceAfter, 80000000);
    });

    test('parses deposit (credit)', () {
      const sms =
          'CRDB: Deposit TZS 1,000,000.00 from MPESA. Available: TZS 1,800,000.00. Ref: CRDB456';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 100000000);
      expect(result.senderOrRecipient, 'MPESA');
      expect(result.reference, 'CRDB456');
      expect(result.balanceAfter, 180000000);
    });
  });

  // ===========================================================================
  // NBC Bank Parser Tests
  // ===========================================================================
  group('NbcBankParser', () {
    final parser = NbcBankParser();

    test('parses debit (expense)', () {
      const sms =
          'NBC: TZS 50,000.00 debited from acct ****1234. Desc: AIRTIME. Bal: TZS 450,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 5000000);
      expect(result.senderOrRecipient, contains('AIRTIME'));
      expect(result.provider, 'NBC_Bank');
      expect(result.balanceAfter, 45000000);
    });

    test('parses credit (income)', () {
      const sms =
          'NBC: TZS 300,000.00 credited to acct ****1234. Desc: SALARY. Bal: TZS 750,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 30000000);
      expect(result.senderOrRecipient, contains('SALARY'));
      expect(result.balanceAfter, 75000000);
    });
  });

  // ===========================================================================
  // Selcom Pesa Parser Tests
  // ===========================================================================
  group('SelcomPesaParser', () {
    final parser = SelcomPesaParser();

    test('parses received money (income)', () {
      const sms =
          'Umepokea Tsh 50,000.00 kutoka kwa John Doe tarehe 15/5/2026 saa 14:30. Ref: S78AB1C2D. Salio: Tsh 100,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 5000000);
      expect(result.senderOrRecipient, 'John Doe');
      expect(result.reference, 'S78AB1C2D');
      expect(result.provider, 'SelcomPesa_TZ');
      expect(result.balanceAfter, 10000000);
    });

    test('parses sent money (expense)', () {
      const sms =
          'Umetuma Tsh 25,000.00 kwa Jane Doe tarehe 15/5/2026 saa 15:00. Ref: S78XYZ987. Salio: Tsh 75,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 2500000);
      expect(result.senderOrRecipient, 'Jane Doe');
      expect(result.reference, 'S78XYZ987');
      expect(result.balanceAfter, 7500000);
    });

    // === English-format tests (real Selcom Pesa) ===

    test('ENGLISH: parses received money (income)', () {
      const sms =
          '0517EQMYW Confirmed. You have received TZS 473,000.00 from ELISHA NDUNDULU - Mixx by Yas (255675259341) on 2026-05-17 17:57:46. Updated balance is TZS 477,319.85. Help 0800 714 888 / 0800 784 888';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 47300000);
      expect(
        result.senderOrRecipient,
        'ELISHA NDUNDULU - Mixx by Yas (255675259341)',
      );
      expect(result.reference, '0517EQMYW');
      expect(result.provider, 'SelcomPesa_TZ');
      expect(result.balanceAfter, 47731985);
    });

    test('ENGLISH: parses sent money (expense)', () {
      const sms =
          '0517EQN0Z Accepted. You have sent TZS 477,000.00 to PARTS AND COMPONENTS MBEYA - 19938686 on 2026-05-17 17:58:34. Charge is FREE. Transaction 13 of 150-Hello Mwezi. Updated balance is TZS 319.85. Help 0800 714 888 / 0800 784 888';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 47700000);
      expect(result.senderOrRecipient, 'PARTS AND COMPONENTS MBEYA - 19938686');
      expect(result.reference, '0517EQN0Z');
      expect(result.provider, 'SelcomPesa_TZ');
      expect(result.balanceAfter, 31985);
    });

    test('Swahili/Fallback: parses with special characters in sender name', () {
      const sms =
          'Tsh 50,000.00 credited from ELISHA NDUNDULU - Mixx by Yas (255675259341). Ref: S78AB1C2D. Balance: Tsh 100,000.00';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 5000000);
      expect(
        result.senderOrRecipient,
        'ELISHA NDUNDULU - Mixx by Yas (255675259341)',
      );
    });
  });

  // ===========================================================================
  // Edge Case & Cross-Parser Tests
  // ===========================================================================
  group('Edge Cases', () {
    test('all parsers return null for empty string', () {
      expect(MpesaTzParser().parse('', now), isNull);
      expect(AirtelTzParser().parse('', now), isNull);
      expect(MixxParser().parse('', now), isNull);
      expect(HalopesaParser().parse('', now), isNull);
      expect(NmbBankParser().parse('', now), isNull);
      expect(CrdbBankParser().parse('', now), isNull);
      expect(NbcBankParser().parse('', now), isNull);
      expect(SelcomPesaParser().parse('', now), isNull);
    });

    test('all parsers return null for promotional messages', () {
      const promo =
          'Congratulations! You have won a free iPhone! Click here to claim.';
      expect(MpesaTzParser().parse(promo, now), isNull);
      expect(AirtelTzParser().parse(promo, now), isNull);
      expect(MixxParser().parse(promo, now), isNull);
      expect(HalopesaParser().parse(promo, now), isNull);
      expect(NmbBankParser().parse(promo, now), isNull);
      expect(CrdbBankParser().parse(promo, now), isNull);
      expect(NbcBankParser().parse(promo, now), isNull);
      expect(SelcomPesaParser().parse(promo, now), isNull);
    });

    test('all parsers and classifier reject messages with promotional links', () {
      const promoWithLink =
          '0911RMX93 Imethibitishwa. Umepokea TZS 2,500.00 kutoka kwa ELISHA NDUNDULU - Selcom (0763559341) tarehe 2026-09-11 08:33:42. Umechoshwa na Makato Makubwa? Pakua Selcom Pesa na uokoe fedha zako kwa kujiunga na Mabando ya Miamala, kuanzia TZS 1000 tu, kwa miamala 7 BURE kwa siku! Pakua sasa https://get.selcompesa.app Kwa msaada 0800714888';

      expect(SmsClassifier.hasPromotionalLink(promoWithLink), isTrue);
      final classification = SmsClassifier.classify(promoWithLink);
      expect(classification.isPromo, isTrue);
      expect(classification.isTransaction, isFalse);

      expect(SelcomPesaParser().parse(promoWithLink, now), isNull);
      expect(MpesaTzParser().parse(promoWithLink, now), isNull);
      expect(AirtelTzParser().parse(promoWithLink, now), isNull);
      expect(MixxParser().parse(promoWithLink, now), isNull);
      expect(HalopesaParser().parse(promoWithLink, now), isNull);
      expect(NmbBankParser().parse(promoWithLink, now), isNull);
      expect(CrdbBankParser().parse(promoWithLink, now), isNull);
      expect(NbcBankParser().parse(promoWithLink, now), isNull);
      expect(
        const GenericFallbackParser(provider: 'SelcomPesa_TZ')
            .parse(promoWithLink, now),
        isNull,
      );
    });

    test('generic fallback handles a card purchase with a Kumb: reference', () {
      // Neither "umelipa" nor the short "Kumb:" label was recognised before:
      // the type lookup found no keyword and the reference lookup only knew
      // "Kumbukumbu", so the message was rejected twice over.
      const sms =
          'Umelipa TZS 30,000.00 kwa kadi inayoishia 9444 kwa NJOMBE FILLING STATION, tarehe 15-DEC-2026. Kumb:101PPRD2634900ZO';
      final result = const GenericFallbackParser(provider: 'NMB_Bank')
          .parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'expense');
      expect(result.amount, 3000000);
      expect(result.reference, '101PPRD2634900ZO');
    });

    test('generic fallback handles an umeweka deposit', () {
      const sms =
          'Ndugu ELISHA  NDUNDULU, umeweka TZS 2210000.00  kwenye akaunti inayoishia 1222, 2026-12-17 13:38:19. Kumb: 602AGPS2635100Dy. NMB Karibu Yako.';
      final result = const GenericFallbackParser(provider: 'NMB_Bank')
          .parse(sms, now);

      expect(result, isNotNull);
      expect(result!.type, 'income');
      expect(result.amount, 221000000);
      expect(result.reference, '602AGPS2635100Dy');
    });

    test('M-Pesa parser handles large amounts correctly', () {
      const sms =
          'Pesa zimewekwa Tsh 5,500,000.00 na Corporate Ltd tarehe 15/5/2026 saa 14:30. Rej: PBIG999. Salio: Tsh 6,000,000.00';
      final result = MpesaTzParser().parse(sms, now);

      expect(result, isNotNull);
      expect(result!.amount, 550000000); // 5,500,000.00 * 100
      expect(result.balanceAfter, 600000000);
    });

    test('amounts stored as integer cents avoid floating-point errors', () {
      // 15.25 TZS should be exactly 1525 cents
      final parser = MpesaTzParser();
      // Test the internal parsing through a constructed SMS
      const sms =
          'Kodi ya kuhudumia Tsh 15.25 tarehe 15/5/2026. Salio: Tsh 999.75';
      final result = parser.parse(sms, now);

      expect(result, isNotNull);
      expect(result!.amount, 1525);
      expect(result.balanceAfter, 99975);
    });
  });

  // ===========================================================================
  // Corpus-driven regression tests
  // ===========================================================================
  group('SmsCorpus', () {
    /// Maps provider strings to their parsers.
    SmsParser parserFor(String provider) {
      switch (provider) {
        case 'M-Pesa_TZ':
          return MpesaTzParser();
        case 'AirtelMoney_TZ':
          return AirtelTzParser();
        case 'TigoPesa_TZ':
          return MixxParser();
        case 'Halopesa_TZ':
          return HalopesaParser();
        case 'NMB_Bank':
          return NmbBankParser();
        case 'CRDB_Bank':
          return CrdbBankParser();
        case 'NBC_Bank':
          return NbcBankParser();
        case 'SelcomPesa_TZ':
          return SelcomPesaParser();
        default:
          throw ArgumentError('Unknown provider: $provider');
      }
    }

    for (final entry in smsCorpus) {
      test(entry.label, () {
        final provider = ProviderMatcher.matchProvider(
          entry.sender,
          body: entry.body,
        );

        if (entry.expect.expectsNull) {
          if (provider == null) {
            return; // unrecognized sender = null, correct
          }
          final parser = parserFor(provider);
          expect(
            parser.parse(entry.body, entry.timestamp),
            isNull,
            reason: 'Expected null for "${entry.label}"',
          );
          return;
        }

        expect(
          provider,
          isNotNull,
          reason:
              'No provider matched sender "${entry.sender}" for "${entry.label}"',
        );
        final parser = parserFor(provider!);
        final result = parser.parse(entry.body, entry.timestamp);

        expect(
          result,
          isNotNull,
          reason: 'Parser returned null for "${entry.label}"',
        );
        if (result == null) return;

        if (entry.expect.amount != null) {
          expect(
            result.amount,
            entry.expect.amount,
            reason: 'amount mismatch for "${entry.label}"',
          );
        }
        if (entry.expect.type != null) {
          expect(
            result.type,
            entry.expect.type,
            reason: 'type mismatch for "${entry.label}"',
          );
        }
        if (entry.expect.senderOrRecipient != null) {
          expect(
            result.senderOrRecipient,
            entry.expect.senderOrRecipient,
            reason: 'senderOrRecipient mismatch for "${entry.label}"',
          );
        }
        if (entry.expect.reference != null) {
          expect(
            result.reference,
            entry.expect.reference,
            reason: 'reference mismatch for "${entry.label}"',
          );
        }
        if (entry.expect.balanceAfter != null) {
          expect(
            result.balanceAfter,
            entry.expect.balanceAfter,
            reason: 'balanceAfter mismatch for "${entry.label}"',
          );
        }
      });
    }
  });
}
