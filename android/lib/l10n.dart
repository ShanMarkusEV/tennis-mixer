// Two languages, English (the default) and Indonesian, chosen in Saya and kept on the phone.
// Every text on screen is written once, in both languages, where it is used: t('Mulai main', 'Start playing').
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = '10nis-lang';

/// 'en' or 'id'. The app rebuilds when it changes.
final lang = ValueNotifier<String>('en');

bool get isId => lang.value == 'id';

/// The text in the chosen language: Indonesian first, English second.
String t(String id, String en) => isId ? id : en;

/// The locale for dates and day names (package:intl).
String get dateLocale => isId ? 'id_ID' : 'en_US';

Future<void> loadLang() async {
  final v = (await SharedPreferences.getInstance()).getString(_key);
  lang.value = v == 'id' ? 'id' : 'en';
}

Future<void> setLang(String v) async {
  lang.value = v == 'id' ? 'id' : 'en';
  (await SharedPreferences.getInstance()).setString(_key, lang.value);
}
