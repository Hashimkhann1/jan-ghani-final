// Updated on 2026-12-12 12:45 PM

// =============================================================
// po_invoice_pdf.dart
// Purchase invoice detail popup ka "Print Invoice" — A4 PDF
//
//   • status == 'ordered' → A4 landscape, har product ke aage 3 KHALI
//     columns: New Qty | New Price | New Subtotal (hath se likhne ke liye,
//     maal aane par supplier ke saath check karna) + "New Total" box
//   • baqi status (received, partial, draft, cancelled …) → normal
//     A4 portrait invoice
//   • Built-in Helvetica font — internet ke baghair bhi print hota hai
// =============================================================

import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:jan_ghani_final/features/warehouse/purchase_invoice/domain/purchase_order_model.dart';

class PoInvoicePdf {
  PoInvoicePdf._();

  static const _blue   = PdfColor.fromInt(0xFF1E3A8A);
  static const _ink    = PdfColor.fromInt(0xFF111827);
  static const _muted  = PdfColor.fromInt(0xFF6B7280);
  static const _line   = PdfColor.fromInt(0xFFD1D5DB);
  static const _zone   = PdfColor.fromInt(0xFFF3F4F6);
  static const _newBg  = PdfColor.fromInt(0xFFFFFBEB);
  static const _newHd  = PdfColor.fromInt(0xFFB45309);

  /// Ordered PO par 3 khali "New" columns lagte hain
  static bool hasNewColumns(PurchaseOrderModel o) => o.status == 'ordered';

  /// Printer dialog kholta hai.
  /// PDF pehle hi bana lete hain aur dynamicLayout: false — macOS par
  /// dynamic mode main thread ko semaphore par rok kar Dart ka intezar
  /// karta hai; naye Flutter mein Dart usi thread par chalta hai, to app
  /// HANG ho jati thi. Non-dynamic mein native ek dafa PDF leta hai, phir
  /// print panel kholta hai (Windows par bhi yahi theek chalta hai).
  static Future<void> printInvoice(PurchaseOrderModel order) async {
    final ordered = hasNewColumns(order);
    final bytes   = await buildPdf(order);
    await Printing.layoutPdf(
      name:          order.poNumber,
      format:        ordered ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
      dynamicLayout: false,
      onLayout:      (_) async => bytes,
    );
  }

  static Future<Uint8List> buildPdf(PurchaseOrderModel order) async {
    final ordered = hasNewColumns(order);
    final doc = pw.Document(title: order.poNumber, author: 'Jan Ghani');

    doc.addPage(
      pw.MultiPage(
        pageFormat: (ordered ? PdfPageFormat.a4.landscape : PdfPageFormat.a4)
            .copyWith(
          marginLeft: 28, marginRight: 28, marginTop: 28, marginBottom: 28,
        ),
        theme: pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        ),
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox()
            : pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text('${order.poNumber}  (continued)',
                    style: const pw.TextStyle(fontSize: 9, color: _muted)),
              ),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 8),
          child: pw.Text(
            'Printed ${DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now())}'
            '   |   Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: _muted),
          ),
        ),
        build: (ctx) => [
          _header(order),
          pw.SizedBox(height: 14),
          _infoRow(order),
          pw.SizedBox(height: 14),
          if (ordered) ...[
            _orderedNote(),
            pw.SizedBox(height: 8),
          ],
          _itemsTable(order, ordered),
          pw.SizedBox(height: 12),
          _totals(order, ordered),
          if (order.notes != null && order.notes!.trim().isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _notes(order.notes!.trim()),
          ],
          pw.SizedBox(height: 40),
          _signatures(order),
        ],
      ),
    );
    return doc.save();
  }

  // ── Header ──────────────────────────────────────────────────
  static pw.Widget _header(PurchaseOrderModel o) {
    final title = o.isReturn
        ? 'PURCHASE RETURN'
        : (o.status == 'ordered' || o.status == 'draft')
            ? 'PURCHASE ORDER'
            : 'PURCHASE INVOICE';
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const pw.BoxDecoration(color: _blue),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('JAN GHANI',
                    style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white)),
                pw.SizedBox(height: 2),
                pw.Text(o.destinationName ?? 'Warehouse',
                    style: const pw.TextStyle(
                        fontSize: 10, color: PdfColors.white)),
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(title,
                  style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white)),
              pw.SizedBox(height: 3),
              pw.Text(o.poNumber,
                  style: const pw.TextStyle(
                      fontSize: 11, color: PdfColors.white)),
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8, vertical: 2),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Text(o.statusLabel.toUpperCase(),
                    style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: _blue)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Supplier + dates ────────────────────────────────────────
  static pw.Widget _infoRow(PurchaseOrderModel o) {
    final supplierLines = <String>[
      if (o.supplierCompany != null && o.supplierCompany!.trim().isNotEmpty &&
          o.supplierCompany != o.supplierName)
        o.supplierCompany!,
      if (o.supplierPhone != null && o.supplierPhone!.trim().isNotEmpty)
        'Phone: ${o.supplierPhone}',
      if (o.supplierAddress != null && o.supplierAddress!.trim().isNotEmpty)
        o.supplierAddress!,
    ];
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: _box('SUPPLIER', [
            pw.Text(o.supplierName ?? o.supplierCompany ?? '-',
                style: pw.TextStyle(
                    fontSize: 12, fontWeight: pw.FontWeight.bold, color: _ink)),
            for (final l in supplierLines)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 2),
                child: pw.Text(l,
                    style: const pw.TextStyle(fontSize: 9, color: _muted)),
              ),
          ]),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: _box('DETAILS', [
            _kv('Order date', _date(o.orderDate)),
            _kv('Delivery date',
                o.expectedDate != null ? _date(o.expectedDate!) : '-'),
            if (o.receivedDate != null)
              _kv('Received date', _date(o.receivedDate!)),
            _kv('Products', '${o.items.length}'),
            if (o.createdByName != null && o.createdByName!.isNotEmpty)
              _kv('Created by', o.createdByName!),
          ]),
        ),
      ],
    );
  }

  static pw.Widget _box(String label, List<pw.Widget> children) =>
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _line),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label,
                style: pw.TextStyle(
                    fontSize: 8, fontWeight: pw.FontWeight.bold, color: _muted)),
            pw.SizedBox(height: 4),
            ...children,
          ],
        ),
      );

  static pw.Widget _kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2),
        child: pw.Row(children: [
          pw.SizedBox(
              width: 80,
              child: pw.Text(k,
                  style: const pw.TextStyle(fontSize: 9, color: _muted))),
          pw.Expanded(
              child: pw.Text(v,
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold, color: _ink))),
        ]),
      );

  static pw.Widget _orderedNote() => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: pw.BoxDecoration(
          color: _newBg,
          border: pw.Border.all(color: _newHd, width: 0.6),
        ),
        child: pw.Text(
          'Maal aane par asli qty, nayi purchase price aur subtotal '
          '"NEW" columns mein likhein.',
          style: const pw.TextStyle(fontSize: 9, color: _newHd),
        ),
      );

  // ── Items table ─────────────────────────────────────────────
  static pw.Widget _itemsTable(PurchaseOrderModel o, bool ordered) {
    final headers = <String>[
      '#', 'Product', 'Qty', 'Purchase Price', 'Discount', 'Sale Price',
      'Subtotal',
      if (ordered) ...['New Qty', 'New Price', 'New Subtotal'],
    ];

    final widths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(22),
      1: pw.FlexColumnWidth(ordered ? 3.2 : 3.4),
      2: const pw.FlexColumnWidth(1),
      3: const pw.FlexColumnWidth(1.3),
      4: const pw.FlexColumnWidth(1.1),
      5: const pw.FlexColumnWidth(1.2),
      6: const pw.FlexColumnWidth(1.4),
      if (ordered) ...{
        7: const pw.FlexColumnWidth(1.1),
        8: const pw.FlexColumnWidth(1.3),
        9: const pw.FlexColumnWidth(1.5),
      },
    };

    final rowH = ordered ? 24.0 : 0.0; // likhne ke liye jagah

    pw.Widget cell(String t,
            {bool right = false,
            bool bold = false,
            PdfColor? color,
            double size = 9}) =>
        pw.Container(
          constraints: pw.BoxConstraints(minHeight: rowH),
          alignment: right ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          child: pw.Text(t,
              textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
              style: pw.TextStyle(
                  fontSize: size,
                  color: color ?? _ink,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        );

    pw.Widget head(String t, int i) {
      final isNew = i >= 7;
      return pw.Container(
        color: isNew ? _newHd : _blue,
        alignment: i <= 1 ? pw.Alignment.centerLeft : pw.Alignment.centerRight,
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: pw.Text(t,
            textAlign: i <= 1 ? pw.TextAlign.left : pw.TextAlign.right,
            style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white)),
      );
    }

    pw.Widget blank() => pw.Container(
          constraints: pw.BoxConstraints(minHeight: rowH),
          color: _newBg,
        );

    final rows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        children: [for (var i = 0; i < headers.length; i++) head(headers[i], i)],
      ),
    ];

    for (var i = 0; i < o.items.length; i++) {
      final it = o.items[i];
      rows.add(pw.TableRow(
        verticalAlignment: pw.TableCellVerticalAlignment.full,
        decoration: pw.BoxDecoration(color: i.isOdd ? _zone : null),
        children: [
          cell('${i + 1}', color: _muted),
          pw.Container(
            constraints: pw.BoxConstraints(minHeight: rowH),
            alignment: pw.Alignment.centerLeft,
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(it.productName,
                    style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink)),
                if (it.sku != null && it.sku!.trim().isNotEmpty)
                  pw.Text(it.sku!,
                      style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
              ],
            ),
          ),
          cell(_qty(it.quantityOrdered), right: true),
          cell(_money(it.unitCost), right: true),
          cell(it.discountAmount > 0 ? _money(it.discountAmount) : '-',
              right: true),
          cell(it.salePrice != null ? _money(it.salePrice!) : '-',
              right: true),
          cell(_money(it.totalCost), right: true, bold: true),
          if (ordered) ...[blank(), blank(), blank()],
        ],
      ));
    }

    if (o.items.isEmpty) {
      rows.add(pw.TableRow(children: [
        cell(''),
        cell('Koi item nahi', color: _muted),
        for (var i = 2; i < headers.length; i++) cell(''),
      ]));
    }

    return pw.Table(
      columnWidths: widths,
      border: pw.TableBorder.all(color: _line, width: 0.6),
      children: rows,
    );
  }

  // ── Totals ──────────────────────────────────────────────────
  static pw.Widget _totals(PurchaseOrderModel o, bool ordered) {
    pw.Widget line(String k, String v, {bool bold = false, PdfColor? color}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
          child: pw.Row(children: [
            pw.Expanded(
                child: pw.Text(k,
                    style: pw.TextStyle(
                        fontSize: bold ? 11 : 9.5,
                        color: color ?? _muted,
                        fontWeight:
                            bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
            pw.Text(v,
                style: pw.TextStyle(
                    fontSize: bold ? 11 : 9.5,
                    color: color ?? _ink,
                    fontWeight: pw.FontWeight.bold)),
          ]),
        );

    final totalBox = pw.Container(
      width: 230,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _line)),
      child: pw.Column(children: [
        line('Subtotal', _money(o.subtotal)),
        if (o.discountAmount > 0)
          line('Discount', '- ${_money(o.discountAmount)}'),
        if (o.taxAmount > 0) line('Tax', _money(o.taxAmount)),
        pw.Divider(color: _line, height: 8),
        line('Total Amount', _money(o.totalAmount), bold: true, color: _blue),
        line('Paid', _money(o.paidAmount)),
        line('Remaining', _money(o.remainingAmount),
            color: o.remainingAmount > 0
                ? const PdfColor.fromInt(0xFFB91C1C)
                : null),
      ]),
    );

    if (!ordered) {
      return pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end, children: [totalBox]);
    }

    final newBox = pw.Container(
      width: 230,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _newBg,
        border: pw.Border.all(color: _newHd, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('NEW TOTAL',
              style: pw.TextStyle(
                  fontSize: 9, fontWeight: pw.FontWeight.bold, color: _newHd)),
          pw.SizedBox(height: 26),
          pw.Container(height: 0.8, color: _newHd),
          pw.SizedBox(height: 4),
          pw.Text('Rs',
              style: const pw.TextStyle(fontSize: 8, color: _newHd)),
        ],
      ),
    );

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [newBox, pw.SizedBox(width: 12), totalBox],
    );
  }

  static pw.Widget _notes(String notes) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: _line)),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('NOTES',
                style: pw.TextStyle(
                    fontSize: 8, fontWeight: pw.FontWeight.bold, color: _muted)),
            pw.SizedBox(height: 3),
            pw.Text(notes, style: const pw.TextStyle(fontSize: 9.5)),
          ],
        ),
      );

  static pw.Widget _signatures(PurchaseOrderModel o) {
    pw.Widget sig(String label) => pw.Expanded(
          child: pw.Column(children: [
            pw.Container(height: 0.8, color: _ink),
            pw.SizedBox(height: 4),
            pw.Text(label,
                style: const pw.TextStyle(fontSize: 9, color: _muted)),
          ]),
        );
    return pw.Row(children: [
      sig('Prepared by'),
      pw.SizedBox(width: 40),
      sig(o.status == 'ordered' ? 'Checked by (maal aane par)' : 'Received by'),
      pw.SizedBox(width: 40),
      sig('Supplier signature'),
    ]);
  }

  // ── Format helpers ──────────────────────────────────────────
  static final _moneyFmt = NumberFormat('#,##0.##', 'en_US');
  static String _money(double v) => 'Rs ${_moneyFmt.format(v)}';
  static String _qty(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2)
          .replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  static String _date(DateTime d) => DateFormat('dd-MM-yyyy').format(d);
}
