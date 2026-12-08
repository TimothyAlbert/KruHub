import 'package:flutter/material.dart';

class AppLanguage {
  static final ValueNotifier<Locale> locale = ValueNotifier(const Locale('en'));

  static void setLanguage(String languageCode) {
    locale.value = Locale(languageCode == 'id' ? 'id' : 'en');
  }

  static String text(BuildContext context, String english, String indonesian) {
    return Localizations.localeOf(context).languageCode == 'id'
        ? indonesian
        : english;
  }
}
