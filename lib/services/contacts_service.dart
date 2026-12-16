import 'package:flutter/services.dart';

enum ContactsPermissionStatus { granted, denied, permanentlyDenied, error }

class ContactEntry {
  const ContactEntry({required this.name, required this.phone});

  final String name;
  final String phone;

  Map<String, String> toJson() => {'name': name, 'phone': phone};
}

class ContactsReadResult {
  const ContactsReadResult({required this.status, this.contacts = const []});

  final ContactsPermissionStatus status;
  final List<ContactEntry> contacts;
}

abstract final class ContactsService {
  static const _channel = MethodChannel('com.app.rhxj/contacts');

  static Future<bool> hasPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasContactsPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<ContactsReadResult> readContacts() async {
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>(
        'getContacts',
      );
      final status = switch (data?['status']?.toString()) {
        'granted' => ContactsPermissionStatus.granted,
        'permanentlyDenied' => ContactsPermissionStatus.permanentlyDenied,
        'denied' => ContactsPermissionStatus.denied,
        _ => ContactsPermissionStatus.error,
      };
      final contacts = <ContactEntry>[];
      final rawContacts = data?['contacts'];
      if (rawContacts is List) {
        for (final item in rawContacts) {
          if (item is! Map) continue;
          final name = item['name']?.toString().trim();
          final phone = item['phone']?.toString().trim();
          if (phone == null || phone.isEmpty) continue;
          contacts.add(
            ContactEntry(
              name: name == null || name.isEmpty ? '未知姓名' : name,
              phone: phone,
            ),
          );
        }
      }
      return ContactsReadResult(status: status, contacts: contacts);
    } catch (_) {
      return const ContactsReadResult(status: ContactsPermissionStatus.error);
    }
  }

  static Future<bool> openAppSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } catch (_) {
      return false;
    }
  }
}
