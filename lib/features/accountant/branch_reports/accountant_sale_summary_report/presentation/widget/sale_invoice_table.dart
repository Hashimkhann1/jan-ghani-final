import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/model/sale_summary_model.dart';

/// Wide screen par invoices ka table — row par click se detail.
class SaleInvoiceTable extends StatelessWidget {
  final List<SummaryInvoice>        invoices;
  final DateFormat                  dateFmt;
  final DateFormat                  timeFmt;
  final String Function(double)     fmtAmt;
  final ValueChanged<SummaryInvoice> onView;

  const SaleInvoiceTable({
    super.key,
    required this.invoices,
    required this.dateFmt,
    required this.timeFmt,
    required this.fmtAmt,
    required this.onView,
  });

  /// Bounded height chahiye — rows table ke andar scroll hoti hain.
  @override
  Widget build(BuildContext context) => ReportDataTable<SummaryInvoice>(
        minWidth: 900,
        items: invoices,
        onTap: onView,
        columns: [
          ReportColumn('Invoice',
              (i, _) => ReportCell(i.invoiceNo, strong: true)),
          ReportColumn(
              'Date',
              (i, _) => ReportCell(
                  '${dateFmt.format(i.invoiceDate)}, ${timeFmt.format(i.invoiceDate)}',
                  muted: true),
              flex: 4),
          ReportColumn('Customer', (i, _) => ReportCell(i.customerLabel),
              flex: 4),
          ReportColumn(
              'Payment', (i, _) => ReportCell(i.paymentLabel, muted: true)),
          ReportColumn('Items', (i, _) => ReportCell('${i.items.length}'),
              flex: 2, right: true),
          ReportColumn(
              'Discount',
              (i, _) => ReportCell(
                  i.totalDiscount > 0 ? fmtAmt(i.totalDiscount) : '',
                  muted: true),
              right: true),
          ReportColumn(
              'Total',
              (i, _) => ReportCell(fmtAmt(i.grandTotal), strong: true),
              right: true),
        ],
      );
}
