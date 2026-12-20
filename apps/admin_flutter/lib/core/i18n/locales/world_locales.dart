// Complete translations and weekday labels for major world languages.
//
// Completeness rule: every locale map in `worldLocaleStrings` must provide
// a non-empty translation for EVERY key in `enStrings` (and `faStrings`).
// There is no "compact/fallback" design anymore: the English fallback in
// `StudioLocalizations.t()` is only a safety net for future keys, and
// `test/locale_completeness_test.dart` fails if any supported locale is
// missing a key, has an empty value, drops a `{placeholder}`, or copies
// English outside the documented allow-list. Add new keys to `en.dart`,
// `fa.dart`, and every `world/<code>.dart` file together.

import 'world/ar.dart';
import 'world/bn.dart';
import 'world/de.dart';
import 'world/es.dart';
import 'world/fr.dart';
import 'world/he.dart';
import 'world/hi.dart';
import 'world/id.dart';
import 'world/it.dart';
import 'world/ja.dart';
import 'world/ko.dart';
import 'world/nl.dart';
import 'world/pl.dart';
import 'world/pt.dart';
import 'world/ru.dart';
import 'world/sv.dart';
import 'world/th.dart';
import 'world/tr.dart';
import 'world/uk.dart';
import 'world/ur.dart';
import 'world/vi.dart';
import 'world/zh.dart';

const Map<String, List<String>> worldWeekdays = {
  'en': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  'fa': ['دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنج‌شنبه', 'جمعه', 'شنبه', 'یکشنبه'],
  'ar': ['إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'],
  'ur': ['پیر', 'منگل', 'بدھ', 'جمعرات', 'جمعہ', 'ہفتہ', 'اتوار'],
  'he': ['ב׳', 'ג׳', 'ד׳', 'ה׳', 'ו׳', 'ש׳', 'א׳'],
  'es': ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'],
  'fr': ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'],
  'de': ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
  'pt': ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'],
  'it': ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'],
  'ru': ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'],
  'tr': ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'],
  'zh': ['周一', '周二', '周三', '周四', '周五', '周六', '周日'],
  'ja': ['月', '火', '水', '木', '金', '土', '日'],
  'ko': ['월', '화', '수', '목', '금', '토', '일'],
  'hi': ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'],
  'id': ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'],
  'nl': ['Ma', 'Di', 'Wo', 'Do', 'Vr', 'Za', 'Zo'],
  'pl': ['Pn', 'Wt', 'Śr', 'Cz', 'Pt', 'Sb', 'Nd'],
  'uk': ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'],
  'vi': ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'],
  'th': ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'],
  'sv': ['Mån', 'Tis', 'Ons', 'Tor', 'Fre', 'Lör', 'Sön'],
  'bn': ['সোম', 'মঙ্গল', 'বুধ', 'বৃহঃ', 'শুক্র', 'শনি', 'রবি'],
};

/// Full string maps for every world locale, keyed by locale code.
/// Each value is the complete const map from `world/<code>.dart`.
const Map<String, Map<String, String>> worldLocaleStrings = {
  'ar': arStrings,
  'es': esStrings,
  'fr': frStrings,
  'de': deStrings,
  'pt': ptStrings,
  'it': itStrings,
  'ru': ruStrings,
  'tr': trStrings,
  'zh': zhStrings,
  'ja': jaStrings,
  'ko': koStrings,
  'hi': hiStrings,
  'ur': urStrings,
  'id': idStrings,
  'nl': nlStrings,
  'pl': plStrings,
  'uk': ukStrings,
  'vi': viStrings,
  'th': thStrings,
  'sv': svStrings,
  'bn': bnStrings,
  'he': heStrings,
};
