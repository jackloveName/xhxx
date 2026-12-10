import 'dart:io';

abstract final class AppConfig {
  static const brandName = '小花心选';
  static const baseUrl = 'https://xxjs.makcabxa02y.icu';
  static const ossBaseUrl = 'https://mizhenhl.oss-cn-beijing.aliyuncs.com';
  static const tiandituKey = '34ae3e7ee4213a94577dc31aae8da94f';
  static const locale = 'zh_CN';
  static const agreementConfigKey = brandName;
  static const borrowCopyConfigKey = '${brandName}_BORROW_MODULE_COPY';
  static const borrowAgreementKey = brandName;
  static const alipayAppId = '20000067';
  static const showsPrice = true;

  static String get deviceInfo =>
      '${Platform.isAndroid ? 'Android' : 'Unknown'} - Flutter';

  static String? imageUrl(String? path) {
    final value = path?.trim();
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('//')) return 'https:$value';
    return '$ossBaseUrl${value.startsWith('/') ? '' : '/'}$value';
  }
}
