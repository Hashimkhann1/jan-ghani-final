import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../authentication/presentation/provider/auth_provider.dart';
import '../../data/datasource/pack_barcode_datasource.dart';
import '../../data/model/pack_barcode_model.dart';

/// Barcode → pack. Pehle local copy, phir Supabase se taaza (har 5 minute).
class PackBarcodeNotifier extends StateNotifier<Map<String, PackBarcode>> {
  final String _storeId;
  final _ds = PackBarcodeDatasource();
  Timer? _timer;
  bool _refreshing = false;

  PackBarcodeNotifier(this._storeId) : super(const {}) {
    if (_storeId.isEmpty) return;
    _init();
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => refresh());
  }

  Future<void> _init() async {
    try {
      _set(await _ds.getLocal());
    } catch (e) {
      debugPrint('Pack barcodes local load error: $e');
    }
    await refresh();
  }

  Future<void> refresh() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      final packs = await _ds.getRemote(_storeId);
      if (packs == null) return;
      _set(packs);
      await _ds.replaceLocal(packs);
    } catch (e) {
      // Offline: jo local copy hai wohi chalti rahegi.
      debugPrint('Pack barcodes sync error: $e');
    } finally {
      _refreshing = false;
    }
  }

  void _set(List<PackBarcode> packs) {
    if (!mounted) return;
    state = {
      for (final p in packs)
        if (p.qty > 0) p.barcode: p,
    };
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final packBarcodeProvider =
    StateNotifierProvider<PackBarcodeNotifier, Map<String, PackBarcode>>(
  (ref) => PackBarcodeNotifier(ref.watch(authProvider.select((a) => a.storeId))),
);
