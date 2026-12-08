// Updated on 2026-11-29 12:01 PM
// =============================================================
// pack_label_printer.dart — S33 pack barcode label (40 × 30 mm)
// PrintBarcodeWidget jaisa printer chunao (Xprinter / default), lekin
// label par: JAN GHANI · product naam · PACK SIZE (bara) · EAN-13
// barcode · number · qeemat · packing date.
// Ek pack ka label N copies — sab packets par WAHI barcode.
// =============================================================

import 'dart:typed_data';

import 'package:barcode/barcode.dart' as bc;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/model/product_model.dart';
import '../../data/model/product_pack_size_model.dart';

class PackLabelPrinter {
  PackLabelPrinter._();

  static pw.Widget _barcode(String data) {
    // EAN-13 (store scanners standard); ghalat ho to code128 fallback
    final type = PackSizeHelper.isValidEan13(data)
        ? bc.Barcode.ean13()
        : bc.Barcode.code128();
    final svg = type.toSvg(
      data,
      width:  34 * PdfPageFormat.mm,
      height: 10 * PdfPageFormat.mm,
      drawText: false,
    );
    return pw.SvgImage(svg: svg);
  }

  /// PDF bytes (test / preview ke liye bhi)
  static Future<Uint8List> buildPdf({
    required ProductModel    product,
    required ProductPackSize pack,
    required int             copies,
    DateTime?                packedOn,
  }) async {
    final fontRegular = await PdfGoogleFonts.nunitoRegular();
    final fontBold    = await PdfGoogleFonts.nunitoBold();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
    );

    const labelW = 40 * PdfPageFormat.mm;
    const labelH = 30 * PdfPageFormat.mm;
    const margin =  2 * PdfPageFormat.mm;

    final name  = product.name.length > 24
        ? '${product.name.substring(0, 22)}...'
        : product.name;
    final price = pack.effectivePrice(product.sellingPrice);
    final date  = DateFormat('dd-MM-yyyy').format(packedOn ?? DateTime.now());

    for (var i = 0; i < copies; i++) {
      doc.addPage(pw.Page(
        pageFormat: const PdfPageFormat(labelW, labelH, marginAll: margin),
        build: (_) => pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('JAN GHANI',
                    style: pw.TextStyle(
                        font: fontBold, fontSize: 6, letterSpacing: 1)),
                pw.Text('Pack: $date',
                    style: pw.TextStyle(font: fontRegular, fontSize: 5)),
              ],
            ),
            pw.SizedBox(height: 0.4 * PdfPageFormat.mm),
            pw.Text(name,
                maxLines: 1,
                style: pw.TextStyle(font: fontRegular, fontSize: 6.5)),
            pw.Text(pack.packLabel,
                style: pw.TextStyle(
                    font: fontBold, fontSize: 9,
                    fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 0.4 * PdfPageFormat.mm),
            pw.SizedBox(
              width:  34 * PdfPageFormat.mm,
              height: 8.5 * PdfPageFormat.mm,
              child:  _barcode(pack.barcode),
            ),
            pw.SizedBox(height: 0.3 * PdfPageFormat.mm),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(pack.barcode,
                    style: pw.TextStyle(
                        font: fontRegular, fontSize: 5.5, letterSpacing: 0.8)),
                pw.Text('Rs. ${price.toStringAsFixed(0)}',
                    style: pw.TextStyle(
                        font: fontBold, fontSize: 8,
                        fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ],
        ),
      ));
    }
    return doc.save();
  }

  /// Seedha printer par. Return: null = kamyab, warna error message.
  static Future<String?> printLabels({
    required ProductModel    product,
    required ProductPackSize pack,
    required int             copies,
  }) async {
    try {
      final bytes = await buildPdf(
          product: product, pack: pack, copies: copies.clamp(1, 500));
      final printers = await Printing.listPrinters()
          .timeout(const Duration(seconds: 5), onTimeout: () => []);
      if (printers.isEmpty) return 'Koi printer nahi mila — USB check karo';
      final printer = printers.firstWhere(
        (p) => p.name.toLowerCase().contains('xprint') ||
            p.name.toLowerCase().contains('420'),
        orElse: () => printers.firstWhere((p) => p.isDefault,
            orElse: () => printers.first),
      );
      final ok = await Printing.directPrintPdf(
        printer: printer,
        onLayout: (_) async => bytes,
        name: '${product.name}_${pack.packLabel}_labels',
      );
      return ok ? null : 'Print fail hua (${printer.name})';
    } catch (e) {
      return 'Print error: $e';
    }
  }
}
