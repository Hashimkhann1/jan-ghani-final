import 'package:flutter/foundation.dart';
import 'package:postgres/postgres.dart';

import '../../../../core/service/db/db_service.dart';

const kDefaultFooterNote = '1) NO WARRANTY WITHOUT ORIGINAL INVOICE.\n'
    '2) DAMAGED OR BURNT ITEMS HAVE NO WARRANTY.';

/// Receipt ki customization. Default values = purani receipt jaisi.
class InvoiceSettings {
  /// Khaali = branch info wala naam / address / phone.
  final String storeName;
  final String headerNote;
  final String address;
  final String phone;
  final String footerNote;
  final String thankYou;
  final bool showCashier;
  final bool showCustomer;
  final bool showDiscount;
  final bool showBalance;
  final bool showSoftwareCredit;
  final String cashierLabel;
  /// Khaali = jo user login hai us ka naam.
  final String cashierName;
  /// true = cashier line receipt ke neeche, warna upar invoice info mein.
  final bool cashierAtBottom;
  final String creditTitle;
  final String creditText;
  /// Logo (PNG) base64 mein. Khaali = logo nahi.
  final String logo;
  final int logoSize;
  /// QR code ka link / text. Khaali = QR nahi.
  final String qrData;
  final String qrCaption;
  final int qrSize;

  const InvoiceSettings({
    this.storeName          = '',
    this.headerNote         = '',
    this.address            = '',
    this.phone              = '',
    this.footerNote         = kDefaultFooterNote,
    this.thankYou           = '',
    this.showCashier        = true,
    this.showCustomer       = true,
    this.showDiscount       = true,
    this.showBalance        = true,
    this.showSoftwareCredit = true,
    this.cashierLabel       = 'CASHIER:',
    this.cashierName        = '',
    this.cashierAtBottom    = false,
    this.creditTitle        = 'SOFTWARE BY',
    this.creditText         = 'www.janghani.com',
    this.logo               = '',
    this.logoSize           = 50,
    this.qrData             = '',
    this.qrCaption          = '',
    this.qrSize             = 70,
  });

  factory InvoiceSettings.fromMap(Map<String, dynamic> m) => InvoiceSettings(
        storeName:          m['store_name'] as String,
        headerNote:         m['header_note'] as String,
        address:            m['address'] as String,
        phone:              m['phone'] as String,
        footerNote:         m['footer_note'] as String,
        thankYou:           m['thank_you'] as String,
        showCashier:        m['show_cashier'] as bool,
        showCustomer:       m['show_customer'] as bool,
        showDiscount:       m['show_discount'] as bool,
        showBalance:        m['show_balance'] as bool,
        showSoftwareCredit: m['show_software_credit'] as bool,
        // Nayi columns: migration se pehle bhi purani settings load hon.
        cashierLabel:       m['cashier_label'] as String? ?? 'CASHIER:',
        cashierName:        m['cashier_name'] as String? ?? '',
        cashierAtBottom:    m['cashier_at_bottom'] as bool? ?? false,
        creditTitle:        m['credit_title'] as String? ?? 'SOFTWARE BY',
        creditText:         m['credit_text'] as String? ?? 'www.janghani.com',
        logo:               m['logo'] as String? ?? '',
        logoSize:           m['logo_size'] as int? ?? 50,
        qrData:             m['qr_data'] as String? ?? '',
        qrCaption:          m['qr_caption'] as String? ?? '',
        qrSize:             m['qr_size'] as int? ?? 70,
      );

  Map<String, dynamic> toMap() => {
        'store_name':           storeName,
        'header_note':          headerNote,
        'address':              address,
        'phone':                phone,
        'footer_note':          footerNote,
        'thank_you':            thankYou,
        'show_cashier':         showCashier,
        'show_customer':        showCustomer,
        'show_discount':        showDiscount,
        'show_balance':         showBalance,
        'show_software_credit': showSoftwareCredit,
        'cashier_label':        cashierLabel,
        'cashier_name':         cashierName,
        'cashier_at_bottom':    cashierAtBottom,
        'credit_title':         creditTitle,
        'credit_text':          creditText,
        'logo':                 logo,
        'logo_size':            logoSize,
        'qr_data':              qrData,
        'qr_caption':           qrCaption,
        'qr_size':              qrSize,
      };
}

class InvoiceSettingsDatasource {
  /// Row na ho to default. DB error (jaise table na bani ho) throw hota hai.
  Future<InvoiceSettings> load(String storeId) async {
    final conn = await DataBaseService.getConnection();
    final rows = await conn.execute(
      Sql.named('SELECT * FROM public.branch_invoice_settings '
          'WHERE store_id = @storeId'),
      parameters: {'storeId': storeId},
    );
    return rows.isEmpty
        ? const InvoiceSettings()
        : InvoiceSettings.fromMap(rows.first.toColumnMap());
  }

  /// Print ke waqt: kisi bhi masle par default, taake receipt rukay nahi.
  Future<InvoiceSettings> loadOrDefault(String storeId) async {
    try {
      return await load(storeId).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('Invoice settings load nahi huin, default use: $e');
      return const InvoiceSettings();
    }
  }

  Future<void> save(String storeId, InvoiceSettings s) async {
    final conn = await DataBaseService.getConnection();
    final values = s.toMap();
    final cols = values.keys.toList();
    await conn.execute(
      Sql.named('''
        INSERT INTO public.branch_invoice_settings
          (store_id, ${cols.join(', ')}, updated_at)
        VALUES
          (@store_id, ${cols.map((c) => '@$c').join(', ')}, NOW())
        ON CONFLICT (store_id) DO UPDATE SET
          ${cols.map((c) => '$c = EXCLUDED.$c').join(', ')},
          updated_at = NOW()
      '''),
      parameters: {'store_id': storeId, ...values},
    );
  }
}
