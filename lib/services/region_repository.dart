import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/models.dart';
import 'mall_api.dart';

class RegionRepository {
  RegionRepository({MallApi? api}) : _api = api ?? MallApi();

  final MallApi _api;
  static List<AdministrativeRegion>? _cached;

  Future<List<AdministrativeRegion>> load() async {
    if (_cached != null) return _cached!;
    try {
      final remote = await _api.regionTree();
      if (remote.isNotEmpty) {
        _cached = remote;
        return remote;
      }
    } catch (_) {}
    final raw = await rootBundle.loadString('assets/data/pca-code.json');
    final value = jsonDecode(raw);
    _cached = List<dynamic>.from(value)
        .map((e) => AdministrativeRegion.fromJson((e as Map).cast()))
        .where((e) => e.id > 0)
        .toList();
    return _cached!;
  }
}
