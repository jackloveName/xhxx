import 'package:flutter/services.dart';

class ContactPicker {
  static const _channel = MethodChannel('com.app.rhxj/contact_picker');

  static Future<({String? name, String? mobile})?> pick() async {
    final value = await _channel.invokeMapMethod<String, dynamic>('pick');
    if (value == null) return null;
    final name = value['name']?.toString().trim();
    final mobile = value['mobile']?.toString().trim();
    return (
      name: name?.isEmpty == true ? null : name,
      mobile: mobile?.isEmpty == true ? null : mobile,
    );
  }
}
