import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/contact_picker.dart';
import '../services/mall_api.dart';
import '../services/region_repository.dart';
import '../widgets/common.dart';
import 'map_picker_screen.dart';

class AddressEditScreen extends StatefulWidget {
  const AddressEditScreen({super.key, this.address});
  final Address? address;

  @override
  State<AddressEditScreen> createState() => _AddressEditScreenState();
}

class _AddressEditScreenState extends State<AddressEditScreen> {
  final _api = MallApi();
  final _form = GlobalKey<FormState>();
  late final TextEditingController _consignee;
  late final TextEditingController _mobile;
  late final TextEditingController _detail;
  List<AdministrativeRegion> _provinces = const [];
  List<AdministrativeRegion> _cities = const [];
  List<AdministrativeRegion> _districts = const [];
  AdministrativeRegion? _province;
  AdministrativeRegion? _city;
  AdministrativeRegion? _district;
  bool _isDefault = false;
  bool _saving = false;
  double _lat = 0;
  double _lng = 0;
  int? _pickedProvinceId;
  int? _pickedCityId;
  int? _pickedAreaId;
  String? _pickedProvinceName;
  String? _pickedCityName;
  String? _pickedAreaName;

  @override
  void initState() {
    super.initState();
    final address = widget.address;
    _consignee = TextEditingController(text: address?.consignee ?? '');
    _mobile = TextEditingController(text: address?.mobile ?? '');
    _detail = TextEditingController(text: address?.addr ?? '');
    _isDefault = address?.isDefault ?? false;
    _lat = address?.lat ?? 0;
    _lng = address?.lng ?? 0;
    _loadRegions();
  }

  @override
  void dispose() {
    _consignee.dispose();
    _mobile.dispose();
    _detail.dispose();
    super.dispose();
  }

  Future<void> _loadRegions() async {
    try {
      final provinces = await RegionRepository(api: _api).load();
      if (!mounted) return;
      setState(() {
        _provinces = provinces;
        _restoreSelections();
        _selectPickedRegions();
      });
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  void _restoreSelections() {
    final address = widget.address;
    if (address == null || _provinces.isEmpty) return;
    _province = _provinces
        .where(
          (item) =>
              item.id == address.provinceId || item.name == address.province,
        )
        .firstOrNull;
    if (_province == null) return;
    _cities = _province!.children;
    _city = _cities
        .where((item) => item.id == address.cityId || item.name == address.city)
        .firstOrNull;
    if (_city == null) return;
    _districts = _city!.children;
    _district = _districts
        .where((item) => item.id == address.areaId || item.name == address.area)
        .firstOrNull;
  }

  Future<void> _chooseProvince() async {
    final selected = await _showRegionPicker('选择省份', _provinces);
    if (selected == null) return;
    setState(() {
      _province = selected;
      _cities = selected.children;
      _city = null;
      _districts = const [];
      _district = null;
    });
  }

  Future<void> _chooseCity() async {
    if (_cities.isEmpty) return;
    final selected = await _showRegionPicker('选择城市', _cities);
    if (selected == null) return;
    setState(() {
      _city = selected;
      _districts = selected.children;
      _district = null;
    });
  }

  Future<void> _chooseDistrict() async {
    if (_districts.isEmpty) return;
    final selected = await _showRegionPicker('选择区县', _districts);
    if (selected == null) return;
    setState(() => _district = selected);
  }

  Future<AdministrativeRegion?> _showRegionPicker(
    String title,
    List<AdministrativeRegion> regions,
  ) {
    return showModalBottomSheet<AdministrativeRegion>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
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

  Future<void> _openMap() async {
    final result = await Navigator.of(context).push<PickedLocation>(
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(
          initialLat: _lat,
          initialLng: _lng,
          initialAddress: _detail.text.trim().isEmpty
              ? null
              : _detail.text.trim(),
          initialProvince: _province?.name ?? widget.address?.province,
          initialCity: _city?.name ?? widget.address?.city,
          initialArea: _district?.name ?? widget.address?.area,
        ),
      ),
    );
    if (result == null) return;
    setState(() {
      _lat = result.latitude;
      _lng = result.longitude;
      _pickedProvinceId = result.provinceId;
      _pickedCityId = result.cityId;
      _pickedAreaId = result.areaId;
      _pickedProvinceName = result.province;
      _pickedCityName = result.city;
      _pickedAreaName = result.area;
      _selectPickedRegions();
      if (result.address?.isNotEmpty == true) {
        _detail.text = result.address!;
      }
    });
  }

  void _selectPickedRegions() {
    if (_provinces.isEmpty) return;
    final province = _provinces
        .where(
          (item) =>
              (_pickedProvinceId != null && item.id == _pickedProvinceId) ||
              _sameRegionName(item.name, _pickedProvinceName),
        )
        .firstOrNull;
    if (province == null) return;

    _province = province;
    _cities = province.children;
    final city = _cities
        .where(
          (item) =>
              (_pickedCityId != null && item.id == _pickedCityId) ||
              _sameRegionName(item.name, _pickedCityName),
        )
        .firstOrNull;
    if (city == null) return;

    _city = city;
    _districts = city.children;
    _district = _districts
        .where(
          (item) =>
              (_pickedAreaId != null && item.id == _pickedAreaId) ||
              _sameRegionName(item.name, _pickedAreaName),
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

  Future<void> _pickContact() async {
    try {
      final contact = await ContactPicker.pick();
      if (!mounted || contact == null) return;
      if (contact.name?.isNotEmpty == true) {
        _consignee.text = contact.name!;
      }
      if (contact.mobile?.isNotEmpty == true) {
        _mobile.text = contact.mobile!;
        showAppMessage(context, '已导入联系人和手机号');
      } else {
        showAppMessage(context, '所选联系人没有可用的 11 位手机号，请手动填写');
      }
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_province == null || _city == null || _district == null) {
      showAppMessage(context, '请选择省市区');
      return;
    }
    setState(() => _saving = true);
    final address = Address(
      id: widget.address?.id,
      consignee: _consignee.text.trim(),
      mobile: _mobile.text.trim(),
      province: _province!.name,
      city: _city!.name,
      area: _district!.name,
      provinceId: _province!.id,
      cityId: _city!.id,
      areaId: _district!.id,
      addr: _detail.text.trim(),
      lat: _lat,
      lng: _lng,
      isDefault: _isDefault,
    );
    try {
      await _api.saveAddress(address, id: widget.address?.id);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(widget.address == null ? '新增地址' : '编辑地址'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('保存', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _fieldRow(
                    '收货人',
                    TextFormField(
                      controller: _consignee,
                      maxLength: 20,
                      decoration: const InputDecoration(
                        hintText: '姓名',
                        counterText: '',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 2) {
                          return '收货人姓名至少 2 个字';
                        }
                        return null;
                      },
                    ),
                  ),
                  const Divider(indent: 76),
                  _fieldRow(
                    '手机号',
                    TextFormField(
                      controller: _mobile,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      decoration: const InputDecoration(hintText: '11 位手机号'),
                      validator: (value) =>
                          RegExp(r'^1\d{10}$').hasMatch(value ?? '')
                          ? null
                          : '手机号格式不正确',
                    ),
                  ),
                  if (widget.address == null) ...[
                    const Divider(indent: 76),
                    InkWell(
                      onTap: _pickContact,
                      child: const SizedBox(
                        height: 52,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            children: [
                              Icon(
                                Icons.contact_phone_outlined,
                                color: AppColors.accent,
                                size: 20,
                              ),
                              SizedBox(width: 12),
                              Text(
                                '从通讯录选择',
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 14.5,
                                ),
                              ),
                              Spacer(),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: Color(0xFFC8C8CE),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const Divider(indent: 76),
                  SizedBox(
                    height: 56,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 64,
                            child: Text(
                              '地区',
                              style: TextStyle(
                                color: AppColors.ink2,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _regionButton(
                              _province?.name ?? '省份',
                              _chooseProvince,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _regionButton(
                              _city?.name ?? '城市',
                              _chooseCity,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _regionButton(
                              _district?.name ?? '区县',
                              _chooseDistrict,
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: '地图选点',
                            onPressed: _openMap,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.accent.withValues(
                                alpha: 0.1,
                              ),
                              foregroundColor: AppColors.accent,
                            ),
                            icon: const Icon(Icons.map_outlined, size: 19),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(indent: 76),
                  _fieldRow(
                    '详细地址',
                    TextFormField(
                      controller: _detail,
                      minLines: 1,
                      maxLines: 2,
                      maxLength: 50,
                      decoration: const InputDecoration(
                        hintText: '楼栋、单元、门牌号',
                        counterText: '',
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.length < 5) return '详细地址至少填写 5 个字';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile.adaptive(
                value: _isDefault,
                onChanged: (value) => setState(() => _isDefault = value),
                activeTrackColor: AppColors.accent,
                title: const Text(
                  '设为默认地址',
                  style: TextStyle(color: AppColors.ink, fontSize: 14.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldRow(String label, Widget field) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.ink2, fontSize: 14),
            ),
          ),
          Expanded(child: field),
        ],
      ),
    ),
  );

  Widget _regionButton(String text, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.ink, fontSize: 12.5),
      ),
    ),
  );
}
