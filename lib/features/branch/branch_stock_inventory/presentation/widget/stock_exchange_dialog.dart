import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/color/app_color.dart';
import '../../../../../core/color/branch_color.dart';
import '../../../authentication/presentation/provider/auth_provider.dart';
import '../../data/datasource/stock_exchange_datasource.dart';
import '../../data/model/stock_exchange_model.dart';
import '../../data/model/branch_stock_model.dart';
import '../provider/branch_stock_inventory_provider.dart';

String _num(double v) {
  final s = v.toStringAsFixed(3);
  return s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

class StockExchangeDialog extends ConsumerStatefulWidget {
  const StockExchangeDialog({super.key});

  @override
  ConsumerState<StockExchangeDialog> createState() =>
      _StockExchangeDialogState();
}

class _StockExchangeDialogState extends ConsumerState<StockExchangeDialog> {
  final _ds       = StockExchangeDataSource();
  final _fromQty  = TextEditingController();
  final _toQty    = TextEditingController();
  final _salePrice = TextEditingController();

  BranchStockModel? _from;
  BranchStockModel? _to;
  bool    _saving = false;
  String? _error;
  late Future<List<StockExchangeRecord>> _history;

  @override
  void initState() {
    super.initState();
    _history = _ds.fetchHistory(ref.read(authProvider).storeId);
    // Taza stock dikhane ke liye
    Future.microtask(() => ref.read(branchStockProvider.notifier).load());
  }

  @override
  void dispose() {
    _fromQty.dispose();
    _toQty.dispose();
    _salePrice.dispose();
    super.dispose();
  }

  double get _fromValue => double.tryParse(_fromQty.text.trim()) ?? 0;
  double get _toValue   => double.tryParse(_toQty.text.trim()) ?? 0;

  bool get _sameUnit =>
      _from != null &&
      _to != null &&
      _from!.unitOfMeasure.toLowerCase() == _to!.unitOfMeasure.toLowerCase();

  /// null = sab theek. Warna wajah.
  String? get _validation {
    if (_from == null || _to == null) return 'Select both products';
    if (_from!.productId == _to!.productId) {
      return 'Both products must be different';
    }
    if (_fromValue <= 0) return 'Enter the quantity taken out';
    if (_fromValue > _from!.quantity + 0.0001) {
      return 'Not enough stock (available ${_num(_from!.quantity)})';
    }
    if (_toValue <= 0) return 'Enter the quantity produced';
    if (_sameUnit && _toValue > _fromValue + 0.0001) {
      return 'Quantity produced cannot exceed quantity taken out';
    }
    final sale = _salePrice.text.trim();
    if (sale.isNotEmpty && (double.tryParse(sale) ?? 0) <= 0) {
      return 'Enter a valid sale price';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || _validation != null) return;
    final auth      = ref.read(authProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final stock     = ref.read(branchStockProvider.notifier);
    final page      = ref.read(inventoryPageProvider.notifier);

    setState(() { _saving = true; _error = null; });
    try {
      await _ds.exchange(
        storeId:       auth.storeId,
        fromProductId: _from!.productId,
        toProductId:   _to!.productId,
        fromQuantity:  _fromValue,
        toQuantity:    _toValue,
        newSalePrice:  auth.isOwner
            ? double.tryParse(_salePrice.text.trim())
            : null,
        userId:        auth.userId,
        userName:      auth.fullName,
      );
      stock.load();
      page.refresh();
      navigator.pop();
      messenger.showSnackBar(const SnackBar(
        content:         Text('Stock exchanged successfully'),
        backgroundColor: AppColor.success,
        behavior:        SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error  = '$e'.replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 640),
          child: DefaultTabController(
            length: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(children: [
                    const Icon(Icons.swap_horiz_rounded,
                        color: BranchColor.navy),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('Stock Exchange',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                    ),
                    IconButton(
                      tooltip: 'Close (Esc)',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Container(
                    height: 46,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColor.grey100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TabBar(
                      indicator: BoxDecoration(
                        color: BranchColor.navy,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: BranchColor.navy.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      splashBorderRadius: BorderRadius.circular(9),
                      labelColor: Colors.white,
                      unselectedLabelColor: AppColor.textSecondary,
                      labelStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700),
                      unselectedLabelStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                      tabs: const [
                        _DialogTab(Icons.swap_horiz_rounded, 'New Exchange'),
                        _DialogTab(Icons.history_rounded, 'History'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: TabBarView(
                      children: [_buildForm(), _buildHistory()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    final auth  = ref.watch(authProvider);
    final stock = ref.watch(branchStockProvider);
    final products =
        stock.allProducts.where((p) => !p.isDigital).toList();

    // Reload ke baad selected product ka taza stock lo
    BranchStockModel? fresh(BranchStockModel? p) => p == null
        ? null
        : products.where((x) => x.id == p.id).firstOrNull ?? p;
    _from = fresh(_from);
    _to   = fresh(_to);

    final canSeeCost = auth.isOwner || auth.isManager;
    final invalid    = _validation;
    final started    = _fromQty.text.isNotEmpty || _toQty.text.isNotEmpty;

    return SingleChildScrollView(
      // upar jagah — warna pehle field ka floating label kat jata hai
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProductPicker(
            label: 'Take stock from',
            products: products,
            selected: _from,
            onSelected: (p) => setState(() => _from = p),
          ),
          if (_from != null) _stockLine(_from!),
          const SizedBox(height: 10),
          _numberField(_fromQty,
              'Quantity taken out${_from == null ? '' : ' (${_from!.unitOfMeasure})'}'),
          const SizedBox(height: 18),
          _ProductPicker(
            label: 'Add stock to',
            products: products,
            selected: _to,
            onSelected: (p) => setState(() {
              _to = p;
              _salePrice.text =
                  p == null || p.sellingPrice <= 0 ? '' : _num(p.sellingPrice);
            }),
          ),
          if (_to != null) _stockLine(_to!),
          const SizedBox(height: 10),
          _numberField(_toQty,
              'Quantity produced${_to == null ? '' : ' (${_to!.unitOfMeasure})'} — actual measured'),
          if (auth.isOwner && _to != null) ...[
            const SizedBox(height: 10),
            _numberField(
                _salePrice, 'Sale price per ${_to!.unitOfMeasure} (Rs)'),
          ],
          const SizedBox(height: 14),
          if (invalid == null) _preview(canSeeCost),
          if (_error != null || (invalid != null && started))
            Text(_error ?? invalid!,
                style: const TextStyle(fontSize: 12, color: AppColor.error)),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: invalid == null && !_saving ? _save : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: BranchColor.navy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Exchange Stock'),
          ),
        ],
      ),
    );
  }

  Widget _stockLine(BranchStockModel p) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          'Current stock: ${_num(p.quantity)} ${p.unitOfMeasure}',
          style:
              const TextStyle(fontSize: 11.5, color: AppColor.textSecondary),
        ),
      );

  Widget _numberField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        enabled: !_saving,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          // zyada se zyada 3 decimal (gram tak)
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
        ],
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: (_) => _save(),
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border:
              OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

  Widget _preview(bool canSeeCost) {
    final math = StockExchangeMath(
      fromCostPrice: _from!.costPrice,
      fromQuantity:  _fromValue,
      toStock:       _to!.quantity,
      toCostPrice:   _to!.costPrice,
      toQuantity:    _toValue,
    );
    final lines = [
      '${_from!.name}: ${_num(_from!.quantity)} → ${_num(_from!.quantity - _fromValue)}',
      '${_to!.name}: ${_num(_to!.quantity)} → ${_num(_to!.quantity + _toValue)}',
      if (_sameUnit)
        'Waste: ${_num(_fromValue - _toValue)} ${_to!.unitOfMeasure} '
            '(${((_fromValue - _toValue) / _fromValue * 100).toStringAsFixed(1)}%)',
      if (canSeeCost)
        'Cost transfer: Rs ${_num(math.movedCost)}  •  '
            'New cost: Rs ${math.newToCostPrice.toStringAsFixed(2)} / ${_to!.unitOfMeasure}',
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: BranchColor.navy.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(lines.join('\n'),
          style: const TextStyle(fontSize: 12.5, height: 1.6)),
    );
  }

  Widget _buildHistory() => FutureBuilder<List<StockExchangeRecord>>(
        future: _history,
        builder: (_, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
                child: Text('Could not load history: ${snap.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColor.error)));
          }
          final rows = snap.data!;
          if (rows.isEmpty) {
            return const Center(child: Text('No exchanges yet'));
          }
          final date = DateFormat('dd MMM yyyy, hh:mm a');
          return ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final r = rows[i];
              final waste = r.waste;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${r.fromName} −${_num(r.fromQuantity)} ${r.fromUnit}  →  '
                  '${r.toName} +${_num(r.toQuantity)} ${r.toUnit}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text([
                  date.format(r.createdAt),
                  if (r.userName.isNotEmpty) r.userName,
                  if (waste != null) 'Waste ${_num(waste)} ${r.toUnit}',
                ].join('  •  ')),
              );
            },
          );
        },
      );
}

class _DialogTab extends StatelessWidget {
  final IconData icon;
  final String   label;
  const _DialogTab(this.icon, this.label);

  @override
  Widget build(BuildContext context) => Tab(
        height: 38,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // rang TabBar ke label colors se aata hai
            Icon(icon, size: 17),
            const SizedBox(width: 6),
            Text(label),
          ],
        ),
      );
}

/// Naam / SKU / barcode likh kar product chunne wala box.
class _ProductPicker extends StatelessWidget {
  final String label;
  final List<BranchStockModel> products;
  final ValueChanged<BranchStockModel?> onSelected;
  // Tab badal kar wapas aane par box mein naam dobara dikhane ke liye
  final BranchStockModel? selected;

  const _ProductPicker({
    required this.label,
    required this.products,
    required this.onSelected,
    this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) => Autocomplete<BranchStockModel>(
        displayStringForOption: (p) => p.name,
        initialValue: TextEditingValue(text: selected?.name ?? ''),
        optionsBuilder: (value) {
          final q = value.text.trim().toLowerCase();
          if (q.isEmpty) return products.take(50);
          return products
              .where((p) =>
                  p.name.toLowerCase().contains(q) ||
                  p.sku.toLowerCase().contains(q) ||
                  (p.barcode?.toLowerCase().contains(q) ?? false))
              .take(50);
        },
        onSelected: onSelected,
        fieldViewBuilder: (_, controller, focus, onSubmit) => TextField(
          controller: controller,
          focusNode: focus,
          onSubmitted: (_) => onSubmit(),
          // Text badla to purana selection hata do — warna screen par kuch
          // aur likha ho aur exchange purane product par ho jaye.
          onChanged: (_) => onSelected(null),
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            labelText: label,
            hintText: 'Name, SKU or barcode',
            isDense: true,
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        optionsViewBuilder: (_, select, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth, maxHeight: 240),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (itemContext, i) {
                  final p = options.elementAt(i);
                  final active =
                      AutocompleteHighlightedOption.of(itemContext) == i;
                  return ListTile(
                    dense: true,
                    selected: active,
                    selectedTileColor:
                        BranchColor.navy.withValues(alpha: 0.08),
                    title: Text(p.name),
                    subtitle: Text(
                        '${p.sku}  •  Stock ${_num(p.quantity)} ${p.unitOfMeasure}'),
                    onTap: () => select(p),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
