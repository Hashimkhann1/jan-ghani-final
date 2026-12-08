import 'package:jan_ghani_final/core/widget/app_toast.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/app_color.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';
import 'package:jan_ghani_final/core/config/store_config.dart';
import 'package:jan_ghani_final/core/service/print/print_service.dart';
import 'package:jan_ghani_final/core/widget/branch_ui.dart';
import 'package:jan_ghani_final/core/widget/responsive.dart';
import 'package:printing/printing.dart';

import '../../authentication/presentation/provider/auth_provider.dart';
import '../../branch_info/data/model/branch_model.dart';
import '../../branch_info/presentation/provider/branch_provider.dart';
import '../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../permissions/presentation/provider/permissions_provider.dart';
import '../../sale_invoice/data/model/sale_invoice_model.dart';
import '../data/invoice_settings.dart';

/// Receipt (Sale Invoice / Sale Return) ko customize karne ki screen.
class PrinterSettingsScreen extends ConsumerStatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  ConsumerState<PrinterSettingsScreen> createState() =>
      _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends ConsumerState<PrinterSettingsScreen> {
  final _ds        = InvoiceSettingsDatasource();
  final _storeName = TextEditingController();
  final _header    = TextEditingController();
  final _address   = TextEditingController();
  final _phone     = TextEditingController();
  final _footer    = TextEditingController();
  final _thankYou  = TextEditingController();
  final _cashierLabel = TextEditingController();
  final _cashierName  = TextEditingController();
  final _creditTitle  = TextEditingController();
  final _creditText   = TextEditingController();
  final _qrData       = TextEditingController();
  final _qrCaption    = TextEditingController();

  String _logo            = '';
  int    _logoSize        = 50;
  int    _qrSize          = 70;
  bool   _cashierAtBottom = false;

  bool _showCashier  = true;
  bool _showCustomer = true;
  bool _showDiscount = true;
  bool _showBalance  = true;
  bool _showCredit   = true;

  bool    _loading  = true;
  bool    _saving   = false;
  bool    _printing = false;
  String? _loadError;

  /// Preview sirf typing rukne par dobara banta hai.
  InvoiceSettings _preview = const InvoiceSettings();
  Timer? _debounce;
  int    _version = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [
      _storeName, _header, _address, _phone, _footer, _thankYou,
      _cashierLabel, _cashierName, _creditTitle, _creditText,
      _qrData, _qrCaption,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _storeId => ref.read(authProvider).storeId;

  Future<void> _load() async {
    setState(() {
      _loading   = true;
      _loadError = null;
    });
    try {
      final s = await _ds.load(_storeId);
      if (!mounted) return;
      _fill(s);
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading   = false;
        _loadError = '$e';
      });
    }
  }

  void _fill(InvoiceSettings s) {
    _storeName.text = s.storeName;
    _header.text    = s.headerNote;
    _address.text   = s.address;
    _phone.text     = s.phone;
    _footer.text    = s.footerNote;
    _thankYou.text  = s.thankYou;
    _showCashier    = s.showCashier;
    _showCustomer   = s.showCustomer;
    _showDiscount   = s.showDiscount;
    _showBalance    = s.showBalance;
    _showCredit     = s.showSoftwareCredit;
    _cashierLabel.text = s.cashierLabel;
    _cashierName.text  = s.cashierName;
    _cashierAtBottom   = s.cashierAtBottom;
    _creditTitle.text  = s.creditTitle;
    _creditText.text   = s.creditText;
    _logo              = s.logo;
    _logoSize          = s.logoSize;
    _qrData.text       = s.qrData;
    _qrCaption.text    = s.qrCaption;
    _qrSize            = s.qrSize;
    _preview        = s;
    _version++;
  }

  InvoiceSettings get _current => InvoiceSettings(
        storeName:          _storeName.text.trim(),
        headerNote:         _header.text.trim(),
        address:            _address.text.trim(),
        phone:              _phone.text.trim(),
        footerNote:         _footer.text.trim(),
        thankYou:           _thankYou.text.trim(),
        showCashier:        _showCashier,
        showCustomer:       _showCustomer,
        showDiscount:       _showDiscount,
        showBalance:        _showBalance,
        showSoftwareCredit: _showCredit,
        cashierLabel:       _cashierLabel.text.trim(),
        cashierName:        _cashierName.text.trim(),
        cashierAtBottom:    _cashierAtBottom,
        creditTitle:        _creditTitle.text.trim(),
        creditText:         _creditText.text.trim(),
        logo:               _logo,
        logoSize:           _logoSize,
        qrData:             _qrData.text.trim(),
        qrCaption:          _qrCaption.text.trim(),
        qrSize:             _qrSize,
      );

  void _changed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      setState(() {
        _preview = _current;
        _version++;
      });
    });
  }

  /// Logo chhota karke PNG banata hai taake DB aur print halka rahe.
  Future<void> _pickLogo() async {
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Images',
          extensions: ['png', 'jpg', 'jpeg'],
          mimeTypes: ['image/png', 'image/jpeg'],
          uniformTypeIdentifiers: ['public.png', 'public.jpeg'],
        ),
      ]);
      if (file == null) return;
      final buffer = await ui.ImmutableBuffer.fromUint8List(
          await file.readAsBytes());
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (w, h) {
          if (w <= 400 && h <= 400) return const ui.TargetImageSize();
          return w >= h
              ? const ui.TargetImageSize(width: 400)
              : const ui.TargetImageSize(height: 400);
        },
      );
      final image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      codec.dispose();
      if (!mounted || png == null) return;
      setState(() => _logo = base64Encode(png.buffer.asUint8List()));
      _changed();
    } catch (e) {
      if (mounted) _toast('Logo load nahi ho saka: $e', error: true);
    }
  }

  void _toast(String text, {bool error = false}) {
    error ? AppToast.error(text) : AppToast.success(text);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _ds.save(_storeId, _current);
      if (mounted) _toast('Invoice settings save ho gayin');
    } catch (e) {
      if (mounted) _toast('Save nahi ho saka: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Namoone ki receipt. [output] null ho to seedha printer par jati hai.
  Future<void> _sample(InvoiceSettings s,
      {Future<void> Function(Uint8List)? output}) async {
    BranchStockModel product(String id, String name, double price) =>
        BranchStockModel.fromMap({
          'inv_id': id,
          'product_id': id,
          'name': name,
          'selling_price': price,
        });
    CartItem line(BranchStockModel p, double qty, double discount) => CartItem(
          cartId:         p.productId,
          product:        p,
          quantity:       qty,
          salePrice:      p.sellingPrice,
          taxAmount:      0,
          discountAmount: discount,
        );

    BranchModel? branch;
    try {
      branch = await ref.read(branchProvider(_storeId).future);
    } catch (_) {
      // Branch info na mile to config wali.
    }

    await ThermalPrintService.printSaleInvoice(
      storeId:         _storeId,
      storeName:       branch?.name ?? StoreConfig.storeName,
      branchAddress:   branch?.address ?? StoreConfig.storeAddress,
      branchPhone:     branch?.phone ?? StoreConfig.storePhone,
      invoiceNo:       'INV-SAMPLE',
      date:            DateTime.now(),
      customerName:    'Sample Customer',
      items: [
        line(product('1', 'Cooking Oil 5L', 2450), 1, 50),
        line(product('2', 'Sugar 1kg', 160), 3, 0),
      ],
      totalAmount:     2930,
      totalDiscount:   50,
      grandTotal:      2880,
      payments:        [PaymentEntry(method: 'cash', amount: 2880)],
      cashierName:     ref.read(authProvider).fullName,
      previousBalance: 500,
      currentBalance:  500,
      settings:        s,
      output:          output,
    );
  }

  Future<Uint8List> _previewPdf(InvoiceSettings s) async {
    late Uint8List bytes;
    await _sample(s, output: (pdf) async => bytes = pdf);
    return bytes;
  }

  Future<void> _testPrint() async {
    setState(() => _printing = true);
    try {
      // printSaleInvoice print error khud pakar leta hai, is liye printer
      // pehle check karo taake masla user ko dikhe.
      if (!isMobilePlatform) await ThermalPrintService.getThermalPrinter();
      await _sample(_current);
    } catch (e) {
      if (mounted) _toast('Print nahi ho saka: $e', error: true);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth    = ref.watch(authProvider);
    final canEdit = auth.isOwner ||
        ref.watch(permissionsProvider)
            .isGranted(auth.userId, auth.role, 'printer_settings.edit');
    final ready = !_loading && _loadError == null;

    return Scaffold(
      backgroundColor: AppColor.grey100,
      appBar: BranchAppBar(
        title:    'Printer Settings',
        subtitle: 'Customize your sale invoice and return receipt',
        actions: [BranchRefreshButton(onPressed: _load)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !ready
              ? _errorView()
              : context.isMobileWidth
                  ? DefaultTabController(
                      length: 2,
                      child: Column(
                        children: [
                          const TabBar(
                              tabs: [Tab(text: 'Edit'), Tab(text: 'Preview')]),
                          Expanded(
                            child: TabBarView(children: [
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: _form(canEdit),
                              ),
                              _previewPanel(),
                            ]),
                          ),
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: _form(canEdit)),
                          const SizedBox(width: 12),
                          SizedBox(width: 340, child: _previewPanel()),
                        ],
                      ),
                    ),
    );
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 34, color: AppColor.error),
              const SizedBox(height: 10),
              const Text(
                  'Settings load nahi huin. Kya branch_invoice_settings table '
                  'bani hui hai?',
                  textAlign: TextAlign.center),
              const SizedBox(height: 6),
              SelectableText(_loadError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12, color: AppColor.textSecondary)),
              const SizedBox(height: 14),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );

  BoxDecoration get _box => BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: BranchColor.line),
      );

  Widget _logoPicker(bool canEdit) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_logo.isNotEmpty)
              Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(4),
                decoration: _box,
                child: Image.memory(base64Decode(_logo),
                    fit: BoxFit.contain, gaplessPlayback: true),
              ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: canEdit ? _pickLogo : null,
              icon: const Icon(Icons.image_outlined, size: 16),
              label: Text(_logo.isEmpty ? 'Add logo' : 'Change logo'),
            ),
            if (_logo.isNotEmpty)
              TextButton.icon(
                onPressed: canEdit
                    ? () {
                        setState(() => _logo = '');
                        _changed();
                      }
                    : null,
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Remove'),
              ),
          ],
        ),
      );

  Widget _slider(String label, int value, int min, int max, bool enabled,
          ValueChanged<int> set) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            Expanded(
              child: Slider(
                value: value.clamp(min, max).toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                onChanged: enabled
                    ? (v) {
                        setState(() => set(v.round()));
                        _changed();
                      }
                    : null,
              ),
            ),
          ],
        ),
      );

  Widget _field(TextEditingController c, String label, bool enabled,
          {String? hint, int lines = 1, int? maxLength}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          enabled:    enabled,
          onChanged:  (_) => _changed(),
          minLines:   lines,
          maxLines:   lines == 1 ? 1 : 6,
          maxLength:  maxLength,
          style:      const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            labelText: label,
            hintText:  hint,
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
        ),
      );

  Widget _toggle(String label, bool value, bool enabled,
          ValueChanged<bool> set) =>
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: const TextStyle(fontSize: 13)),
        value: value,
        onChanged: enabled
            ? (v) {
                setState(() => set(v));
                _changed();
              }
            : null,
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(t,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: BranchColor.navy)),
      );

  Widget _form(bool canEdit) => Container(
        decoration: _box,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _title('Logo'),
                  _logoPicker(canEdit),
                  if (_logo.isNotEmpty)
                    _slider('Logo size', _logoSize, 25, 100, canEdit,
                        (v) => _logoSize = v),
                  _title('Header'),
                  _field(_storeName, 'Store name', canEdit,
                      hint: 'Khaali = branch ka naam'),
                  _field(_header, 'Tagline', canEdit,
                      hint: 'e.g. Wholesale & Retail'),
                  _field(_address, 'Address', canEdit,
                      hint: 'Khaali = branch ka address'),
                  _field(_phone, 'Phone', canEdit,
                      hint: 'Khaali = branch ka phone'),
                  _title('Cashier'),
                  _toggle('Cashier name', _showCashier, canEdit,
                      (v) => _showCashier = v),
                  if (_showCashier) ...[
                    const SizedBox(height: 8),
                    _field(_cashierLabel, 'Label', canEdit),
                    _field(_cashierName, 'Cashier name', canEdit,
                        hint: 'Khaali = jo user login hai'),
                    _toggle('Receipt ke neeche dikhayein', _cashierAtBottom,
                        canEdit, (v) => _cashierAtBottom = v),
                    const SizedBox(height: 8),
                  ],
                  _title('Footer'),
                  _field(_footer, 'Terms / note', canEdit, lines: 3),
                  _field(_thankYou, 'Thank you message', canEdit,
                      hint: 'e.g. Thank you for shopping!'),
                  _title('QR code'),
                  _field(_qrData, 'Link / text', canEdit,
                      hint: 'Khaali = QR nahi, e.g. https://www.janghani.com',
                      maxLength: 300),
                  _field(_qrCaption, 'QR ke neeche likhai', canEdit,
                      hint: 'e.g. Scan to visit us'),
                  _slider('QR size', _qrSize, 45, 120, canEdit,
                      (v) => _qrSize = v),
                  _title('"Software by" line'),
                  _toggle('Receipt par dikhayein', _showCredit, canEdit,
                      (v) => _showCredit = v),
                  if (_showCredit) ...[
                    const SizedBox(height: 8),
                    _field(_creditTitle, 'Title', canEdit),
                    _field(_creditText, 'Website / text', canEdit),
                  ],
                  const Text(
                      'Sirf English / Roman Urdu likhein — Urdu rasm-ul-khat '
                      'print nahi hota.',
                      style: TextStyle(
                          fontSize: 11.5, color: AppColor.textSecondary)),
                  const SizedBox(height: 16),
                  _title('Show on receipt'),
                  _toggle('Customer name', _showCustomer, canEdit,
                      (v) => _showCustomer = v),
                  _toggle('Discount column', _showDiscount, canEdit,
                      (v) => _showDiscount = v),
                  _toggle('Previous / current balance', _showBalance, canEdit,
                      (v) => _showBalance = v),
                ],
              ),
            ),
            const Divider(height: 1, color: BranchColor.line),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42)),
                    onPressed: _printing ? null : _testPrint,
                    icon: const Icon(Icons.print_outlined, size: 16),
                    label: const Text('Test print'),
                  ),
                  if (canEdit) ...[
                    // Sirf form bharta hai — Save dabane par lagta hai.
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42)),
                      onPressed: () =>
                          setState(() => _fill(const InvoiceSettings())),
                      icon: const Icon(Icons.restart_alt_rounded, size: 16),
                      label: const Text('Default'),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 42)),
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.save_outlined, size: 16),
                      label: Text(_saving ? 'Saving...' : 'Save'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );

  Widget _previewPanel() {
    final settings = _preview;
    return Container(
      decoration:   _box,
      clipBehavior: Clip.antiAlias,
      child: PdfPreview(
        key:                  ValueKey(_version),
        build:                (_) => _previewPdf(settings),
        useActions:           false,
        canChangePageFormat:  false,
        canChangeOrientation: false,
        canDebug:             false,
        padding:              const EdgeInsets.all(8),
        scrollViewDecoration: const BoxDecoration(color: AppColor.grey100),
      ),
    );
  }
}
