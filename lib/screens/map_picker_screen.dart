import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_config.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/region_repository.dart';
import '../services/system_settings.dart';
import '../widgets/common.dart';

class PickedLocation {
  const PickedLocation({
    required this.latitude,
    required this.longitude,
    this.address,
    this.provinceId,
    this.cityId,
    this.areaId,
    this.province,
    this.city,
    this.area,
  });

  final double latitude;
  final double longitude;
  final String? address;
  final int? provinceId;
  final int? cityId;
  final int? areaId;
  final String? province;
  final String? city;
  final String? area;
}

class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({
    super.key,
    this.initialLat = 39.9042,
    this.initialLng = 116.4074,
    this.initialAddress,
    this.initialProvince,
    this.initialCity,
    this.initialArea,
  });

  final double initialLat;
  final double initialLng;
  final String? initialAddress;
  final String? initialProvince;
  final String? initialCity;
  final String? initialArea;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late final WebViewController _controller;
  late double _lat;
  late double _lng;
  bool _mapInjected = false;
  bool _ready = false;
  bool _locating = false;
  bool _resolving = false;
  bool _hasInitialCoordinate = false;
  bool _hasInitialAddress = false;
  int _addressRequestId = 0;
  bool _loadingRegions = true;
  String _placeName = '地图选点';
  String _address = '拖动地图选择位置';
  String _detailAddress = '';
  String? _resolvedProvinceName;
  String? _resolvedCityName;
  String? _resolvedAreaName;
  List<AdministrativeRegion> _provinces = const [];
  List<AdministrativeRegion> _cities = const [];
  List<AdministrativeRegion> _districts = const [];
  AdministrativeRegion? _province;
  AdministrativeRegion? _city;
  AdministrativeRegion? _district;

  @override
  void initState() {
    super.initState();
    _hasInitialCoordinate =
        widget.initialLat.abs() > 0.000001 &&
        widget.initialLng.abs() > 0.000001;
    _hasInitialAddress = [
      widget.initialAddress,
      widget.initialProvince,
      widget.initialCity,
      widget.initialArea,
    ].any((value) => value?.trim().isNotEmpty == true);
    _lat = _hasInitialCoordinate ? widget.initialLat : 39.9042;
    _lng = _hasInitialCoordinate ? widget.initialLng : 116.4074;
    _detailAddress = widget.initialAddress?.trim() ?? '';
    _resolvedProvinceName = widget.initialProvince;
    _resolvedCityName = widget.initialCity;
    _resolvedAreaName = widget.initialArea;
    if (_hasInitialAddress) {
      _placeName = _detailAddress.isEmpty ? '已选位置' : _detailAddress;
      _address =
          [
                widget.initialProvince,
                widget.initialCity,
                widget.initialArea,
                widget.initialAddress,
              ]
              .whereType<String>()
              .map((value) => value.trim())
              .where((value) => value.isNotEmpty)
              .join(' ');
    }
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFF4F4F4))
      ..addJavaScriptChannel('TiandituBridge', onMessageReceived: _onMapMessage)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) async {
            if (!_mapInjected) {
              _mapInjected = true;
              await _controller.runJavaScript(_mapBootstrapScript());
              return;
            }
            if (mounted) {
              setState(() => _ready = true);
              await _controller.runJavaScript(
                'window.resizeTdtMap && window.resizeTdtMap();',
              );
            }
          },
        ),
      )
      // The JavaScript API needs a real HTTPS document origin. Loading it from
      // about:blank leaves WebView storage in an opaque origin and causes some
      // tile requests to fail after the first few images.
      ..loadRequest(Uri.parse('https://www.tianditu.gov.cn/robots.txt'));
    _loadRegions();
    if (!_hasInitialCoordinate && !_hasInitialAddress) {
      _resolveAddress(initial: true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _locate();
      });
    } else if (!_hasInitialCoordinate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _restoreInitialAddressLocation();
      });
    }
  }

  Future<void> _loadRegions() async {
    try {
      final provinces = await RegionRepository().load();
      if (!mounted) return;
      setState(() {
        _provinces = provinces;
        _applyResolvedRegions();
        _loadingRegions = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingRegions = false);
    }
  }

  Future<void> _restoreInitialAddressLocation() async {
    final query =
        [
              widget.initialProvince,
              widget.initialCity,
              widget.initialArea,
              widget.initialAddress,
            ]
            .whereType<String>()
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .join(' ');
    if (query.isEmpty) return;

    setState(() => _resolving = true);
    try {
      final locations = await Geocoding(locale: const Locale('zh', 'CN'))
          .locationFromAddress(query);
      if (!mounted || locations.isEmpty) return;
      final location = locations.first;
      setState(() {
        _lat = location.latitude;
        _lng = location.longitude;
      });
      if (_ready) {
        await _controller.runJavaScript(
          'window.setMapCenter(${location.latitude},${location.longitude},16);',
        );
      }
    } catch (_) {
      // Keep the supplied address visible if offline geocoding is unavailable.
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  Future<void> _chooseProvince() async {
    final selected = await _showRegionList('选择省份', _provinces);
    if (selected == null || !mounted) return;
    setState(() {
      _province = selected;
      _cities = selected.children;
      _city = null;
      _districts = const [];
      _district = null;
    });
  }

  Future<void> _chooseCity() async {
    final selected = await _showRegionList('选择城市', _cities);
    if (selected == null || !mounted) return;
    setState(() {
      _city = selected;
      _districts = selected.children;
      _district = null;
    });
    await _locateSelectedRegion();
  }

  Future<void> _chooseDistrict() async {
    final selected = await _showRegionList('选择区县', _districts);
    if (selected == null || !mounted) return;
    setState(() => _district = selected);
    await _locateSelectedRegion();
  }

  Future<AdministrativeRegion?> _showRegionList(
    String title,
    List<AdministrativeRegion> regions,
  ) {
    return showModalBottomSheet<AdministrativeRegion>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 8, 10),
                child: Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView.separated(
                  itemCount: regions.length,
                  separatorBuilder: (_, _) => const Divider(indent: 18),
                  itemBuilder: (context, index) {
                    final item = regions[index];
                    return ListTile(
                      title: Text(item.name),
                      onTap: () => Navigator.pop(context, item),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _locateSelectedRegion() async {
    final query = [
      _province?.name,
      _city?.name,
      _district?.name,
    ].whereType<String>().where((value) => value.isNotEmpty).join(' ');
    if (query.isEmpty) return;
    try {
      final locations = await Geocoding(locale: const Locale('zh', 'CN'))
          .locationFromAddress(query);
      if (locations.isEmpty || !mounted) return;
      final location = locations.first;
      setState(() {
        _lat = location.latitude;
        _lng = location.longitude;
      });
      if (_ready) {
        await _controller.runJavaScript(
          'window.setMapCenter(${location.latitude},${location.longitude},13);',
        );
      }
      await _resolveAddress();
    } catch (_) {
      if (mounted) showAppMessage(context, '暂未找到该地区，请拖动地图选择位置');
    }
  }

  void _onMapMessage(JavaScriptMessage message) {
    try {
      final payload = (jsonDecode(message.message) as Map)
          .cast<String, dynamic>();
      if (payload['type'] == 'ready') {
        if (mounted) setState(() => _ready = true);
        _controller.runJavaScript(
          'window.resizeTdtMap && window.resizeTdtMap();',
        );
        return;
      }
      if (payload['type'] != 'center') return;
      final lat = double.tryParse('${payload['latitude']}');
      final lng = double.tryParse('${payload['longitude']}');
      if (lat == null || lng == null) return;
      setState(() {
        _lat = lat;
        _lng = lng;
      });
      _resolveAddress();
    } catch (_) {}
  }

  Future<void> _resolveAddress({bool initial = false}) async {
    final requestId = ++_addressRequestId;
    setState(() => _resolving = true);
    try {
      final nativeAddress = await SystemSettings.reverseGeocodeDetails(
        latitude: _lat,
        longitude: _lng,
      );
      if (requestId != _addressRequestId || !mounted) return;
      if (nativeAddress != null) {
        final nativeAddressText = nativeAddress.address ?? '';
        final regionNames = [
          nativeAddress.province,
          nativeAddress.city,
          nativeAddress.area,
        ];
        setState(() {
          _placeName = nativeAddress.name ?? '已选位置';
          _address = nativeAddressText.isEmpty
              ? '${_lat.toStringAsFixed(5)}, ${_lng.toStringAsFixed(5)}'
              : nativeAddressText;
          _detailAddress =
              nativeAddress.detail ??
              _detailFromAddress(nativeAddressText, regionNames);
          _resolvedProvinceName = nativeAddress.province;
          _resolvedCityName = nativeAddress.city;
          _resolvedAreaName = nativeAddress.area;
          _applyResolvedRegions();
        });
        return;
      }
      final marks = await Geocoding(locale: const Locale('zh', 'CN'))
          .placemarkFromCoordinates(_lat, _lng);
      if (requestId != _addressRequestId || !mounted) return;
      if (marks.isEmpty) return;
      final mark = marks.first;
      final address = [
        mark.administrativeArea,
        mark.locality,
        mark.subLocality,
        mark.thoroughfare,
        mark.subThoroughfare,
        mark.name,
      ].whereType<String>().where((e) => e.trim().isNotEmpty).toSet().join(' ');
      if (mounted) {
        final regionNames = [
          mark.administrativeArea,
          mark.locality,
          mark.subLocality,
        ];
        final detail = [mark.thoroughfare, mark.subThoroughfare, mark.name]
            .whereType<String>()
            .where((e) => e.trim().isNotEmpty)
            .toSet()
            .join(' ');
        setState(() {
          _placeName = mark.name ?? mark.subLocality ?? '已选位置';
          _address = address.isEmpty
              ? '${_lat.toStringAsFixed(5)}, ${_lng.toStringAsFixed(5)}'
              : address;
          _detailAddress = detail.isEmpty
              ? _detailFromAddress(address, regionNames)
              : detail;
          _resolvedProvinceName = mark.administrativeArea;
          _resolvedCityName = mark.locality;
          _resolvedAreaName = mark.subLocality;
          _applyResolvedRegions();
        });
      }
    } catch (_) {
      if (requestId == _addressRequestId && mounted) {
        setState(() {
          _placeName = '已选位置';
          _address = '${_lat.toStringAsFixed(5)}, ${_lng.toStringAsFixed(5)}';
          _detailAddress = '';
        });
      }
    } finally {
      if (requestId == _addressRequestId && mounted) {
        setState(() => _resolving = false);
      }
    }
  }

  void _applyResolvedRegions() {
    if (_provinces.isEmpty) return;
    final province = _findRegion(_provinces, _resolvedProvinceName);
    if (province == null) return;
    _province = province;
    _cities = province.children;

    final municipality =
        const {
          '北京市',
          '天津市',
          '上海市',
          '重庆市',
        }.any((name) => _sameRegionName(province.name, name)) &&
        _sameRegionName(_resolvedCityName, province.name);
    final city =
        _findRegion(_cities, _resolvedCityName) ??
        (municipality
            ? _cities.where((item) => item.name == '市辖区').firstOrNull
            : null);
    if (city == null) {
      _city = null;
      _districts = const [];
      _district = null;
      return;
    }

    _city = city;
    _districts = city.children;
    _district = _findRegion(_districts, _resolvedAreaName);
  }

  AdministrativeRegion? _findRegion(
    List<AdministrativeRegion> regions,
    String? target,
  ) {
    if (target == null || target.trim().isEmpty) return null;
    return regions
        .where(
          (item) => item.name == target || _sameRegionName(item.name, target),
        )
        .firstOrNull;
  }

  bool _sameRegionName(String? left, String? right) {
    final a = _normalizeRegionName(left ?? '');
    final b = _normalizeRegionName(right ?? '');
    if (a.isEmpty || b.isEmpty) return false;
    return a == b ||
        (a.length >= 2 && b.length >= 2 && (a.contains(b) || b.contains(a)));
  }

  String _normalizeRegionName(String value) => value
      .trim()
      .replaceFirst(RegExp(r'(维吾尔自治区|壮族自治区|回族自治区|特别行政区)$'), '')
      .replaceFirst(RegExp(r'(自治区|自治州|地区|盟|省|市|区|县)$'), '');

  String _detailFromAddress(
    String address,
    Iterable<String?> administrativeNames,
  ) {
    var detail = address.trim();
    final names =
        administrativeNames
            .whereType<String>()
            .map((name) => name.trim())
            .where((name) => name.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => b.length.compareTo(a.length));
    for (final name in names) {
      detail = detail.replaceAll(name, ' ');
    }
    detail = detail.replaceAll(RegExp(r'\s+'), ' ').trim();
    return detail == address.trim() ? '' : detail;
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    if (mounted) setState(() => _placeName = '定位当前位置');
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) showAppMessage(context, '未获得定位权限，可拖动地图手动选择位置');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = position.latitude;
        _lng = position.longitude;
      });
      if (_ready) {
        await _controller.runJavaScript(
          'window.setMapCenter(${position.latitude},${position.longitude},16);',
        );
      }
      await _resolveAddress();
    } catch (_) {
      if (mounted) showAppMessage(context, '暂时无法获取当前位置，可拖动地图手动选择位置');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _searchPlace() async {
    final place = await showModalBottomSheet<_Place>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PlaceSearchSheet(latitude: _lat, longitude: _lng),
    );
    if (place == null || !mounted) return;
    setState(() {
      _lat = place.latitude;
      _lng = place.longitude;
      _placeName = place.name;
      _address = place.address;
      _detailAddress = place.address;
      _resolvedProvinceName = null;
      _resolvedCityName = null;
      _resolvedAreaName = null;
    });
    if (_ready) {
      await _controller.runJavaScript(
        'window.setMapCenter(${place.latitude},${place.longitude},16);',
      );
    }
    await _resolveAddress();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leadingWidth: 72,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Material(
            color: Colors.white,
            elevation: 2,
            shadowColor: Colors.black26,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: '返回',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 19,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
        title: const Text('选择收货位置'),
      ),
      body: Stack(
        children: [
          Positioned.fill(child: WebViewWidget(controller: _controller)),
          Positioned(
            left: 16,
            right: 16,
            top: 14,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: _searchPlace,
                          borderRadius: BorderRadius.circular(12),
                          child: const SizedBox(
                            height: 46,
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 13),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.search_rounded,
                                    color: AppColors.ink3,
                                    size: 19,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    '搜索小区 / 写字楼 / 地址',
                                    style: TextStyle(
                                      color: AppColors.ink2,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: Colors.white.withValues(alpha: 0.95),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: '定位到当前位置',
                        onPressed: _locating ? null : _locate,
                        icon: _locating
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.navigation_rounded,
                                color: AppColors.accent,
                                size: 21,
                              ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _regionMenu(
                        _province?.name ?? '省',
                        _chooseProvince,
                        enabled: !_loadingRegions && _provinces.isNotEmpty,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _regionMenu(
                        _city?.name ?? '市',
                        _chooseCity,
                        enabled: _cities.isNotEmpty,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _regionMenu(
                        _district?.name ?? '区 / 县',
                        _chooseDistrict,
                        enabled: _districts.isNotEmpty,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 62,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(16),
                boxShadow: appShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.navigation_rounded,
                          size: 18,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _placeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _address,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.ink2,
                                fontSize: 12.5,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_resolving)
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SizedBox(
                        width: 76,
                        height: 46,
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text(
                            '取消',
                            style: TextStyle(
                              color: AppColors.ink2,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: FilledButton(
                            onPressed: () => Navigator.pop(
                              context,
                              PickedLocation(
                                latitude: _lat,
                                longitude: _lng,
                                address:
                                    _detailAddress.trim().isEmpty ||
                                        _detailAddress.contains(',')
                                    ? null
                                    : _detailAddress.trim(),
                                provinceId: _province?.id,
                                cityId: _city?.id,
                                areaId: _district?.id,
                                province: _province?.name,
                                city: _city?.name,
                                area: _district?.name,
                              ),
                            ),
                            child: const Text('使用该位置'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: Row(
                  children: [
                    const Text(
                      '地图服务由',
                      style: TextStyle(color: AppColors.ink3, fontSize: 10.5),
                    ),
                    const SizedBox(width: 6),
                    SvgPicture.asset(
                      'assets/images/tianditu-logo.svg',
                      width: 94,
                      height: 42,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _regionMenu(String text, VoidCallback onTap, {required bool enabled}) {
    return Material(
      color: Colors.white.withValues(alpha: enabled ? 0.95 : 0.72),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: enabled ? AppColors.ink : AppColors.ink3,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: enabled ? AppColors.ink2 : AppColors.ink3,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _mapBootstrapScript() {
    final markup = _mapMarkup();
    return '''
(function () {
  document.head.innerHTML = '<meta charset="utf-8">'
    + '<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">'
    + '<style>html,body{position:fixed;inset:0;width:100%;height:100%;margin:0;padding:0;'
    + 'overflow:hidden;background:#f4f4f4}#map{position:absolute;inset:0;width:100%;height:100%;'
    + 'margin:0;padding:0;overflow:hidden;background:#f4f4f4}'
    + '.tdt-control-container{display:none!important}'
    + '#center-pin{position:fixed;left:50%;top:50%;width:38px;height:46px;'
    + 'transform:translate(-50%,-100%);z-index:2147483647;pointer-events:none;'
    + 'filter:drop-shadow(0 3px 4px rgba(0,0,0,.28))}'
    + '#status{position:fixed;inset:0;display:flex;align-items:center;justify-content:center;'
    + 'color:#777;font:13px sans-serif;pointer-events:none;z-index:10}</style>';
  document.body.innerHTML = ${jsonEncode(markup)};
  function initMap() {
    if (window.tdtMap || typeof T === 'undefined') return;
    T.Protocol.value = 'https://';
    T.Protocol.protocol = function () { return 'https://'; };
    var map = new T.Map('map');
    window.tdtMap = map;
    var status = document.getElementById('status');
    if (status) status.remove();
    map.centerAndZoom(new T.LngLat($_lng, $_lat), 15);
    map.enableDrag();
    map.enableScrollWheelZoom(true);
    map.enableDoubleClickZoom();
    window.resizeTdtMap = function () {
      if (map.checkResize) map.checkResize();
    };
    window.addEventListener('resize', window.resizeTdtMap);
    function post(lat, lng) {
      TiandituBridge.postMessage(JSON.stringify({
        type: 'center',
        latitude: lat,
        longitude: lng
      }));
    }
    map.addEventListener('moveend', function () {
      var center = map.getCenter();
      post(center.lat, center.lng);
    });
    window.setMapCenter = function (lat, lng, zoom) {
      map.centerAndZoom(new T.LngLat(lng, lat), zoom || 16);
      setTimeout(function () {
        window.resizeTdtMap();
        post(lat, lng);
      }, 250);
    };
    setTimeout(window.resizeTdtMap, 80);
    setTimeout(function () {
      window.resizeTdtMap();
      TiandituBridge.postMessage(JSON.stringify({type: 'ready'}));
      var center = map.getCenter();
      post(center.lat, center.lng);
    }, 500);
  }
  function loadApi(attempt) {
    if (typeof T !== 'undefined') {
      initMap();
      return;
    }
    var script = document.createElement('script');
    var finished = false;
    script.src = 'https://api.tianditu.gov.cn/api?v=4.0&tk=${AppConfig.tiandituKey}'
      + '&_=' + Date.now();
    script.onload = function () {
      if (finished) return;
      finished = true;
      initMap();
    };
    script.onerror = function () {
      if (finished) return;
      finished = true;
      if (script.parentNode) script.parentNode.removeChild(script);
      if (attempt < 2) {
        setTimeout(function () { loadApi(attempt + 1); }, 600);
        return;
      }
      var status = document.getElementById('status');
      if (status) status.textContent = '天地图加载失败';
    };
    document.head.appendChild(script);
    setTimeout(function () {
      if (finished) return;
      finished = true;
      if (typeof T !== 'undefined') {
        initMap();
      } else if (attempt < 2) {
        if (script.parentNode) script.parentNode.removeChild(script);
        loadApi(attempt + 1);
      } else {
        var status = document.getElementById('status');
        if (status) status.textContent = '天地图加载失败';
      }
    }, 16000);
  }
  setTimeout(function () { loadApi(0); }, 300);
})();
''';
  }

  String _mapMarkup() => '''
<div id="map"></div>
<svg id="center-pin" viewBox="0 0 38 46"><path d="M19 45C16 39 4 29 4 17a15 15 0 1 1 30 0c0 12-12 22-15 28Z"
fill="#C2410C" stroke="#fff" stroke-width="2"/><circle cx="19" cy="17" r="5" fill="#fff"/></svg>
<div id="status">天地图加载中…</div>
''';
}

class _Place {
  const _Place({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String address;
  final double latitude;
  final double longitude;
}

class _PlaceSearchSheet extends StatefulWidget {
  const _PlaceSearchSheet({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  @override
  State<_PlaceSearchSheet> createState() => _PlaceSearchSheetState();
}

class _PlaceSearchSheetState extends State<_PlaceSearchSheet> {
  final _controller = TextEditingController();
  List<_Place> _results = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final keyword = _controller.text.trim();
    if (keyword.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final postData = jsonEncode({
        'keyWord': keyword,
        'level': 12,
        'mapBound':
            '${widget.longitude - 0.3},${widget.latitude - 0.3},'
            '${widget.longitude + 0.3},${widget.latitude + 0.3}',
        'queryType': 1,
        'start': 0,
        'count': 20,
        'show': 2,
      });
      final uri = Uri.https('api.tianditu.gov.cn', '/v2/search', {
        'postStr': postData,
        'type': 'query',
        'tk': AppConfig.tiandituKey,
      });
      final response = await http
          .get(
            uri,
            headers: const {
              'Referer': 'https://www.tianditu.gov.cn/',
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 16; Mobile) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) '
                  'Chrome/143.0 Mobile Safari/537.36',
            },
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('地点搜索失败（${response.statusCode}）');
      }
      final decoded = (jsonDecode(response.body) as Map)
          .cast<String, dynamic>();
      final pois = decoded['pois'] is List ? decoded['pois'] as List : const [];
      final places = <_Place>[];
      for (final item in pois) {
        final map = (item as Map).cast<String, dynamic>();
        final lonlat = '${map['lonlat'] ?? ''}'.split(',');
        if (lonlat.length != 2) continue;
        final lng = double.tryParse(lonlat[0]);
        final lat = double.tryParse(lonlat[1]);
        if (lat == null || lng == null) continue;
        final name = '${map['name'] ?? keyword}'.trim();
        final address = '${map['address'] ?? map['name'] ?? keyword}'.trim();
        places.add(
          _Place(
            name: name.isEmpty ? keyword : name,
            address: address.isEmpty ? keyword : address,
            latitude: lat,
            longitude: lng,
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _results = places;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                children: [
                  const Text(
                    '搜索地点',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F3F3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      color: AppColors.ink3,
                      size: 19,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _search(),
                        decoration: const InputDecoration(
                          hintText: '输入小区、写字楼或街道',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 12.5,
                  ),
                ),
              ),
            Expanded(
              child: _results.isEmpty
                  ? const Center(
                      child: Text(
                        '搜索后可选择具体地点',
                        style: TextStyle(color: AppColors.ink3, fontSize: 13),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _results.length,
                      separatorBuilder: (_, _) =>
                          const Divider(indent: 16, endIndent: 16),
                      itemBuilder: (context, index) {
                        final place = _results[index];
                        return ListTile(
                          title: Text(place.name),
                          subtitle: Text(
                            place.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.pop(context, place),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
