// lib/core/service/print/print_service.dart

import 'dart:convert';

import 'package:jan_ghani_final/core/widget/responsive.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../config/store_config.dart';

import '../../../features/branch/printer_settings/data/invoice_settings.dart';

import '../../../features/branch/sale_invoice/data/model/sale_invoice_model.dart';
import '../../../features/branch/sale_invoice/data/model/sale_return_model.dart';

/// Receipt print karo. Desktop (Windows/Mac): seedha thermal printer par.
/// Phone: Android/iOS direct print nahi karte, is liye system ka print
/// dialog khulta hai.
Future<void> sendToThermal({
  required LayoutCallback onLayout,
  required String name,
}) async {
  if (isMobilePlatform) {
    await Printing.layoutPdf(onLayout: onLayout, name: name);
    return;
  }
  final printer = await ThermalPrintService.getThermalPrinter();
  await Printing.directPrintPdf(
      printer: printer, onLayout: onLayout, name: name);
}

class ThermalPrintService {
  static const double _paperWidth = 72 * PdfPageFormat.mm;


  /// Config ke "printer_name" se printer dhoondta hai (naam ka hissa, case-insensitive).
  /// "printer_name" config mein na ho to purana behaviour: 'blackcopper', warna default/pehla printer.
  /// Printer na mile to printer ke naam ke saath clear error throw karta hai.
  static Future<Printer> getThermalPrinter() async {
    final wanted = StoreConfig.printerName;
    final printers = await Printing.listPrinters();
    for (final p in printers) {
      debugPrint('🖨️ Printer: ${p.name} | Default: ${p.isDefault}');
    }
    if (printers.isEmpty) {
      throw Exception(
          'Koi printer installed nahi mila. Printer "$wanted" Windows mein install karo.');
    }
    for (final p in printers) {
      if (p.name.toLowerCase().contains(wanted.toLowerCase())) return p;
    }
    if (StoreConfig.printerNameConfigured) {
      final names = printers.map((p) => p.name).join(', ');
      throw Exception(
          'Printer "$wanted" nahi mila. Installed printers: $names. '
          'Printer ka naam config ke "printer_name" se match karo.');
    }
    return printers.firstWhere((p) => p.isDefault, orElse: () => printers.first);
  }

  // ═══════════════════════════════════════════════════════════
  // SALE INVOICE
  // ═══════════════════════════════════════════════════════════
  // [storeId] = login user ki branch; Printer Settings isi par save hoti hain.
  static Future<void> printSaleInvoice({
    required String storeId,
    required String storeName,
    required String branchAddress,
    required String branchPhone,
    required String invoiceNo,
    required DateTime date,
    required String? customerName,
    required List<CartItem> items,
    required double totalAmount,
    required double totalDiscount,
    required double grandTotal,
    required List<PaymentEntry> payments,
    required String cashierName,
    String? customerId,
    double? returnAmount,
    double? previousBalance,
    double? paidAmount,
    double? currentBalance,
    String? notes,
    String? holdLabel,
    // Printer Settings preview: [settings] bina save wali, [output] ko PDF
    // milti hai aur printer par kuch nahi jata.
    InvoiceSettings? settings,
    Future<void> Function(Uint8List pdf)? output,
  }) async {
    final cfg = settings ??
        await InvoiceSettingsDatasource().loadOrDefault(storeId);
    if (!cfg.showBalance) {
      previousBalance = null;
      currentBalance = null;
    }
    final doc = pw.Document();
    final dateFmt = DateFormat('dd/MM/yyyy');
    final timeFmt = DateFormat('hh:mm a');

    final hasCustomer = customerName != null && customerName.isNotEmpty;
    final isCreditSale = payments.any(
          (p) => p.method.toLowerCase() == 'credit' && p.amount > 0.01,
    );

    final cashPaid = payments
        .where((p) => p.method.toLowerCase() == 'cash' && p.amount > 0.01)
        .fold(0.0, (sum, p) => sum + p.amount);
    final cardPaid = payments
        .where((p) => p.method.toLowerCase() == 'card' && p.amount > 0.01)
        .fold(0.0, (sum, p) => sum + p.amount);
    final totalCashCard = cashPaid + cardPaid;

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat(
        _paperWidth,
        double.infinity,
        marginTop: 3 * PdfPageFormat.mm,
        marginBottom: 3 * PdfPageFormat.mm,
        marginLeft: 3 * PdfPageFormat.mm,
        marginRight: 3 * PdfPageFormat.mm,
      ),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // ── Store Header ───────────────────────────────────
          ..._header(cfg, storeName, branchAddress, branchPhone),
          pw.SizedBox(height: 3),
          _dashedLine(),

          // ── Invoice Info ───────────────────────────────────
          _infoRow('INVOICE:', invoiceNo),
          if (holdLabel != null && holdLabel.isNotEmpty)
            _infoRowBold('HOLD:', holdLabel.toUpperCase()),
          if (cfg.showCustomer)
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('CUSTOMER:', style: const pw.TextStyle(fontSize: 8)),
              pw.SizedBox(width: 4),
              pw.Expanded(
                child: pw.Text(
                  hasCustomer
                      ? customerName!.toUpperCase()
                      : 'WALK IN CUSTOMER',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 1.5),
          if (cfg.showCashier && !cfg.cashierAtBottom)
            _cashierRow(cfg, cashierName),
          _infoRow('DATE:',
              '${dateFmt.format(date)}  ${timeFmt.format(date)}'),
          pw.SizedBox(height: 3),
          _dashedLine(),

          // ── Items Header ───────────────────────────────────
          _itemsHeader(cfg.showDiscount),
          _thinDashedLine(),

          // ── Items ──────────────────────────────────────────
          ...items.asMap().entries.map(
              (e) => _itemRow(e.value, e.key + 1, cfg.showDiscount)),
          pw.SizedBox(height: 2),
          _dashedLine(),

          // ══════════════════════════════════════════════════
          // SCENARIO 1: Walk-in
          // ══════════════════════════════════════════════════
          if (!hasCustomer) ...[
            _infoRow('SUB TOTAL:', _fmt(totalAmount)),
            if (totalDiscount > 0)
              _infoRow('TOTAL DISCOUNT:', '-${_fmt(totalDiscount)}'),
            pw.SizedBox(height: 1),
            _infoRowBold('NET TOTAL:', _fmt(grandTotal)),
            pw.SizedBox(height: 3),
            _dashedLine(),
            ...payments
                .where((p) => p.amount > 0)
                .map((p) => _infoRow(_payLabel(p.method), _fmt(p.amount))),
            if (returnAmount != null && returnAmount > 0.01)
              _infoRow('RETURN:', _fmt(returnAmount)),
          ],

          // ══════════════════════════════════════════════════
          // SCENARIO 2: Full Credit
          // ══════════════════════════════════════════════════
          if (hasCustomer && isCreditSale && totalCashCard < 0.01) ...[
            _infoRow('SUB TOTAL:', _fmt(totalAmount)),
            if (totalDiscount > 0)
              _infoRow('TOTAL DISCOUNT:', '-${_fmt(totalDiscount)}'),
            if (previousBalance != null && previousBalance > 0.01)
              _infoRowColored(
                  'PREVIOUS BAL:', _fmt(previousBalance), PdfColors.black),
            pw.SizedBox(height: 1),
            _infoRowBold('NET AMOUNT:', _fmt(grandTotal)),
            pw.SizedBox(height: 3),
            _dashedLine(),
            ...payments
                .where((p) => p.amount > 0)
                .map((p) => _infoRow(_payLabel(p.method), _fmt(p.amount))),
            if (currentBalance != null) ...[
              pw.SizedBox(height: 3),
              _dashedLine(),
            ],
            if (currentBalance != null)
              _infoRowColoredBold(
                  'CURRENT BAL:', _fmt(currentBalance), PdfColors.black),
          ],

          // ══════════════════════════════════════════════════
          // SCENARIO 3: Partial Payment
          // ══════════════════════════════════════════════════
          if (hasCustomer && isCreditSale && totalCashCard > 0.01) ...[
            _infoRow('SUB TOTAL:', _fmt(totalAmount)),
            if (totalDiscount > 0)
              _infoRow('TOTAL DISCOUNT:', '-${_fmt(totalDiscount)}'),
            if (previousBalance != null && previousBalance > 0.01)
              _infoRowColored(
                  'PREVIOUS BAL:', _fmt(previousBalance), PdfColors.black),
            pw.SizedBox(height: 1),
            _infoRowBold('NET AMOUNT:', _fmt(grandTotal)),
            pw.SizedBox(height: 3),
            _dashedLine(),
            ...payments
                .where((p) => p.amount > 0)
                .map((p) => _infoRow(_payLabel(p.method), _fmt(p.amount))),
            if ((paidAmount ?? 0) > 0.01 || currentBalance != null) ...[
              pw.SizedBox(height: 3),
              _dashedLine(),
            ],
            if (paidAmount != null && paidAmount > 0.01)
              _infoRowColored(
                  'PAY AMOUNT:', _fmt(paidAmount), PdfColors.green800),
            if (currentBalance != null)
              _infoRowColoredBold(
                  'CURRENT BAL:', _fmt(currentBalance), PdfColors.black),
          ],

          // ══════════════════════════════════════════════════
          // SCENARIO 4: Customer — Pure Cash/Card
          // ══════════════════════════════════════════════════
          if (hasCustomer && !isCreditSale) ...[
            _infoRow('SUB TOTAL:', _fmt(totalAmount)),
            if (totalDiscount > 0)
              _infoRow('TOTAL DISCOUNT:', '-${_fmt(totalDiscount)}'),
            if (previousBalance != null && previousBalance > 0.01)
              _infoRowColored(
                  'PREVIOUS BAL:', _fmt(previousBalance), PdfColors.black),
            pw.SizedBox(height: 1),
            _infoRowBold('NET AMOUNT:', _fmt(grandTotal)),
            pw.SizedBox(height: 3),
            _dashedLine(),
            ...payments
                .where((p) => p.amount > 0)
                .map((p) => _infoRow(_payLabel(p.method), _fmt(p.amount))),
            if (returnAmount != null && returnAmount > 0.01)
              _infoRow('RETURN:', _fmt(returnAmount)),
            if ((paidAmount ?? 0) > 0.01 || currentBalance != null) ...[
              pw.SizedBox(height: 3),
              _dashedLine(),
            ],
            if (paidAmount != null && paidAmount > 0.01)
              _infoRowColored(
                  'PAY AMOUNT:', _fmt(paidAmount), PdfColors.green800),
            if (currentBalance != null && currentBalance > 0.01)
              _infoRowColoredBold(
                  'CURRENT BAL:', _fmt(currentBalance), PdfColors.black),
          ],

          pw.SizedBox(height: 3),
          _dashedLine(),

          // ── Credit Note ────────────────────────────────────
          if (isCreditSale) ...[
            pw.SizedBox(height: 3),
            pw.Center(
              child: pw.Text(
                '*** CREDIT / UDHAR SALE ***',
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 2),
            _dashedLine(),
          ],

          if (notes != null && notes.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              'NOTE:',
              style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              notes,
              style: const pw.TextStyle(fontSize: 7.5),
            ),
            pw.SizedBox(height: 3),
          ],

          // ── Footer ─────────────────────────────────────────
          pw.SizedBox(height: 2),
          if (cfg.showCashier && cfg.cashierAtBottom) ...[
            _cashierRow(cfg, cashierName),
            pw.SizedBox(height: 4),
          ],
          ..._footer(cfg),
          pw.SizedBox(height: 8),
        ],
      ),
    ));

    if (output != null) {
      await output(await doc.save());
      return;
    }

    try {
      await sendToThermal(
        onLayout: (_) async => doc.save(),
        name: 'Invoice_$invoiceNo',
      );
      debugPrint('✅ Print OK');
    } catch (e) {
      debugPrint('❌ Print failed: $e');
    }
  }

  // ═══════════════════════════════════════════════════════════
  // SALE RETURN
  // ═══════════════════════════════════════════════════════════
  static Future<void> printSaleReturn({
    required String storeId,
    required String cashierName,
    required String storeName,
    required String branchAddress,
    required String branchPhone,
    required String returnNo,
    required DateTime date,
    required String? customerName,
    required List<ReturnCartItem> items,
    required double totalAmount,
    required double totalDiscount,
    required double grandTotal,
    required List<PaymentEntry> payments,
    required String refundType,
    double? previousBalance,
    double? paidAmount,
    double? currentBalance,
  }) async {
    final cfg =
        await InvoiceSettingsDatasource().loadOrDefault(storeId);
    if (!cfg.showBalance) {
      previousBalance = null;
      currentBalance = null;
    }
    final doc = pw.Document();
    final dateFmt = DateFormat('dd/MM/yyyy');
    final timeFmt = DateFormat('hh:mm a');
    final hasCustomer = customerName != null && customerName.isNotEmpty;

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat(
        _paperWidth,
        double.infinity,
        marginTop: 3 * PdfPageFormat.mm,
        marginBottom: 3 * PdfPageFormat.mm,
        marginLeft: 3 * PdfPageFormat.mm,
        marginRight: 3 * PdfPageFormat.mm,
      ),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          ..._header(cfg, storeName, branchAddress, branchPhone),
          pw.SizedBox(height: 3),
          _dashedLine(),
          _infoRow('RETURN NO:', returnNo),
          if (cfg.showCustomer)
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('CUSTOMER:', style: const pw.TextStyle(fontSize: 8)),
              pw.SizedBox(width: 4),
              pw.Expanded(
                child: pw.Text(
                  hasCustomer ? customerName!.toUpperCase() : 'WALK IN',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 1.5),
          if (cfg.showCashier && !cfg.cashierAtBottom)
            _cashierRow(cfg, cashierName),
          _infoRow('DATE:',
              '${dateFmt.format(date)}  ${timeFmt.format(date)}'),
          pw.SizedBox(height: 3),
          _dashedLine(),
          _itemsHeader(cfg.showDiscount),
          _thinDashedLine(),
          ...items.asMap().entries.map(
              (e) => _returnItemRow(e.value, e.key + 1, cfg.showDiscount)),
          pw.SizedBox(height: 2),
          _dashedLine(),
          _infoRow('SUB TOTAL:', _fmt(totalAmount)),
          if (totalDiscount > 0)
            _infoRow('TOTAL DISCOUNT:', '-${_fmt(totalDiscount)}'),
          if (hasCustomer && previousBalance != null && previousBalance > 0.01)
            _infoRowColored(
                'PREVIOUS BAL:', _fmt(previousBalance), PdfColors.black),
          pw.SizedBox(height: 1),
          _infoRowBold('REFUND AMT:', _fmt(grandTotal)),
          pw.SizedBox(height: 3),
          _dashedLine(),
          ...payments
              .where((p) => p.amount > 0)
              .map((p) => _infoRow(_payLabel(p.method), _fmt(p.amount))),
          if (hasCustomer) ...[
            if ((paidAmount ?? 0) > 0.01 || currentBalance != null) ...[
              pw.SizedBox(height: 3),
              _dashedLine(),
            ],
            if (paidAmount != null && paidAmount > 0.01)
              _infoRowColored(
                  'PAY AMOUNT:', _fmt(paidAmount), PdfColors.green800),
            if (currentBalance != null)
              _infoRowColoredBold(
                  'CURRENT BAL:', _fmt(currentBalance), PdfColors.black),
          ],
          pw.SizedBox(height: 3),
          _dashedLine(),
          pw.SizedBox(height: 2),
          if (cfg.showCashier && cfg.cashierAtBottom) ...[
            _cashierRow(cfg, cashierName),
            pw.SizedBox(height: 4),
          ],
          ..._footer(cfg),
          pw.SizedBox(height: 8),
        ],
      ),
    ));

    await sendToThermal(
      onLayout: (_) async => doc.save(),
      name: 'Return_$returnNo',
    );
  }

  // ═══════════════════════════════════════════════════════════
  // WIDGETS
  // ═══════════════════════════════════════════════════════════

  /// Default PDF font sirf English (Latin-1) chhapta hai; baqi harf '?' ban
  /// jate hain taake print fail na ho.
  static String _safe(String t) => String.fromCharCodes(
      t.trim().runes.map((r) => r <= 0xFF ? r : 0x3F));

  static pw.Widget _cashierRow(InvoiceSettings cfg, String loggedIn) {
    final custom = _safe(cfg.cashierName);
    return _infoRow(_safe(cfg.cashierLabel),
        (custom.isEmpty ? loggedIn : custom).toUpperCase());
  }

  static List<pw.Widget> _header(InvoiceSettings cfg, String storeName,
      String branchAddress, String branchPhone) {
    String pick(String custom, String fallback) =>
        custom.trim().isEmpty ? fallback : _safe(custom);
    final note    = _safe(cfg.headerNote);
    final address = pick(cfg.address, branchAddress);
    final phone   = pick(cfg.phone, branchPhone);

    pw.Widget small(String t) => pw.Center(
          child: pw.Text(t,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7.5)),
        );

    return [
      if (cfg.logo.isNotEmpty) ...[
        pw.Center(
          child: pw.Image(
            pw.MemoryImage(base64Decode(cfg.logo)),
            height: cfg.logoSize.toDouble(),
            fit: pw.BoxFit.contain,
          ),
        ),
        pw.SizedBox(height: 4),
      ],
      pw.Center(
        child: pw.Text(
          pick(cfg.storeName, storeName).toUpperCase(),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
      ),
      pw.SizedBox(height: 2),
      if (note.isNotEmpty) small(note),
      if (address.isNotEmpty) small(address),
      if (phone.isNotEmpty) small(phone),
    ];
  }

  static List<pw.Widget> _footer(InvoiceSettings cfg) {
    final note   = _safe(cfg.footerNote);
    final thanks = _safe(cfg.thankYou);
    final caption = _safe(cfg.qrCaption);
    final title = _safe(cfg.creditTitle);
    final credit = _safe(cfg.creditText);

    return [
      if (note.isNotEmpty)
        pw.Text(note, style: const pw.TextStyle(fontSize: 6.5)),
      if (thanks.isNotEmpty) ...[
        pw.SizedBox(height: 5),
        pw.Center(
          child: pw.Text(thanks,
              textAlign: pw.TextAlign.center,
              style:
                  pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
        ),
      ],
      if (cfg.qrData.trim().isNotEmpty) ...[
        pw.SizedBox(height: 6),
        pw.Center(
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: cfg.qrData.trim(),
            width: cfg.qrSize.toDouble(),
            height: cfg.qrSize.toDouble(),
            drawText: false,
          ),
        ),
        if (caption.isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Center(
            child: pw.Text(caption,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 7)),
          ),
        ],
      ],
      if (cfg.showSoftwareCredit) ...[
        pw.SizedBox(height: 5),
        if (title.isNotEmpty)
          pw.Center(
            child: pw.Text(
              title,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
            ),
          ),
        if (credit.isNotEmpty)
          pw.Center(
            child: pw.Text(
              credit,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
      ],
    ];
  }

  static pw.Widget _dashedLine() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.SizedBox(
      width: double.infinity,
      child: pw.Text(
        '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -',
        style: const pw.TextStyle(fontSize: 7),
        softWrap: false,
        overflow: pw.TextOverflow.clip,
      ),
    ),
  );

  static pw.Widget _thinDashedLine() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.SizedBox(
      width: double.infinity,
      child: pw.Text(
        '  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -  -',
        style: const pw.TextStyle(fontSize: 6),
        softWrap: false,
        overflow: pw.TextOverflow.clip,
      ),
    ),
  );

  static pw.Widget _infoRow(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 1.5),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
        pw.Text(value, style: const pw.TextStyle(fontSize: 8)),
      ],
    ),
  );

  static pw.Widget _infoRowBold(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 1.5),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label,
            style:
            pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
        pw.Text(value,
            style:
            pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
      ],
    ),
  );

  static pw.Widget _infoRowColored(
      String label, String value, PdfColor color) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 1.5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
            pw.Text(value,
                style: pw.TextStyle(
                    fontSize: 8,
                    color: color,
                    fontWeight: pw.FontWeight.normal)),
          ],
        ),
      );

  static pw.Widget _infoRowColoredBold(
      String label, String value, PdfColor color) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 1.5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label,
                style:
                pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            pw.Text(value,
                style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: color)),
          ],
        ),
      );

  static pw.Widget _itemsHeader(bool showDiscount) => pw.Row(children: [
    pw.SizedBox(
        width: 12,
        child: pw.Text('#',
            style: pw.TextStyle(
                fontSize: 7.5, fontWeight: pw.FontWeight.bold))),
    pw.Expanded(
        flex: 5,
        child: pw.Text('ITEM',
            style: pw.TextStyle(
                fontSize: 7.5, fontWeight: pw.FontWeight.bold))),
    pw.SizedBox(width: 2),
    pw.SizedBox(
        width: 22,
        child: pw.Text('QTY',
            style: pw.TextStyle(
                fontSize: 7.5, fontWeight: pw.FontWeight.bold),
            textAlign: pw.TextAlign.center)),
    pw.SizedBox(
        width: 28,
        child: pw.Text('RATE',
            style: pw.TextStyle(
                fontSize: 7.5, fontWeight: pw.FontWeight.bold),
            textAlign: pw.TextAlign.center)),
    if (showDiscount) pw.SizedBox(
        width: 20,
        child: pw.Text('DIS',
            style: pw.TextStyle(
                fontSize: 7.5, fontWeight: pw.FontWeight.bold),
            textAlign: pw.TextAlign.center)),
    pw.SizedBox(
        width: 32,
        child: pw.Text('AMT',
            style: pw.TextStyle(
                fontSize: 7.5, fontWeight: pw.FontWeight.bold),
            textAlign: pw.TextAlign.right)),
  ]);

  static pw.Widget _itemRow(CartItem item, int no, bool showDiscount) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
            width: 12,
            child: pw.Text('$no',
                style: const pw.TextStyle(fontSize: 7.5))),
        pw.Expanded(
            flex: 5,
            child: pw.Text(item.product.name,
                style: const pw.TextStyle(fontSize: 7.5), maxLines: 2)),
        pw.SizedBox(width: 2),
        pw.SizedBox(
            width: 22,
            child: pw.Text(_qty(item.quantity),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.center)),
        pw.SizedBox(
            width: 28,
            child: pw.Text(item.salePrice.toStringAsFixed(0),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.center)),
        if (showDiscount) pw.SizedBox(
            width: 20,
            child: pw.Text(item.discountAmount.toStringAsFixed(0),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.center)),
        pw.SizedBox(
            width: 32,
            child: pw.Text(
                // (item.subTotal - item.discountAmount).toStringAsFixed(0),
                item.subTotal.toStringAsFixed(0),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.right)),
      ],
    ),
  );

  static pw.Widget _returnItemRow(
          ReturnCartItem item, int no, bool showDiscount) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
            width: 12,
            child: pw.Text('$no',
                style: const pw.TextStyle(fontSize: 7.5))),
        pw.Expanded(
            flex: 5,
            child: pw.Text(item.product.name,
                style: const pw.TextStyle(fontSize: 7.5), maxLines: 2)),
        pw.SizedBox(width: 2),
        pw.SizedBox(
            width: 22,
            child: pw.Text(_qty(item.quantity),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.center)),
        pw.SizedBox(
            width: 28,
            child: pw.Text(item.returnPrice.toStringAsFixed(0),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.center)),
        if (showDiscount) pw.SizedBox(
            width: 20,
            child: pw.Text(item.discountAmount.toStringAsFixed(0),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.center)),
        pw.SizedBox(
            width: 32,
            child: pw.Text(item.subTotal.toStringAsFixed(0),
                style: const pw.TextStyle(fontSize: 7.5),
                textAlign: pw.TextAlign.right)),
      ],
    ),
  );

  static String _qty(double q) =>
      q % 1 == 0 ? q.toInt().toString() : q.toStringAsFixed(2);

  static String _fmt(double v) =>
      v % 1 == 0 ? '${v.toInt()}.00' : v.toStringAsFixed(2);

  static String _payLabel(String m) {
    switch (m.toLowerCase()) {
      case 'cash':
        return 'CASH:';
      case 'card':
        return 'CARD:';
      case 'credit':
        return 'CREDIT:';
      default:
        return '${m.toUpperCase()}:';
    }
  }
}