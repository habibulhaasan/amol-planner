import 'package:flutter/material.dart';

const List<String> mb = [
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];

const List<String> msh = [
  'জানু',
  'ফেব্রু',
  'মার্চ',
  'এপ্রি',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টে',
  'অক্টো',
  'নভে',
  'ডিসে',
];

const List<String> df = ['রবি', 'সোম', 'মঙ্গল', 'বুধ', 'বৃহ', 'শুক্র', 'শনি'];

const List<String> themeColors = [
  '#222222',
  '#1f6f54',
  '#1f4e8c',
  '#7a2e3a',
  '#8a6d3b',
];

class DefCategory {
  const DefCategory(this.name, this.habits);
  final String name;
  final List<String> habits;
}

const List<DefCategory> defaultHabitGroups = [
  DefCategory('ফজর', [
    'জামাতে নামাজ',
    'সুন্নাত নামাজ',
    'আজকার',
    'সকালের আমল',
    'সূরা ইয়াসিন',
    'তিলাওয়াত',
    'এশরাক',
    'রুকিয়াহ',
    'ইস্তিগফার ৫০ বার',
    'দরুদ ৫০ বার',
  ]),
  DefCategory('যোহর', [
    'জামাতে নামাজ',
    'সুন্নাত নামাজ',
    'আজকার',
    'তিলাওয়াত',
    'সাদাকাহ',
  ]),
  DefCategory('আসর', [
    'জামাতে নামাজ',
    'আজকার',
    'ইস্তিগফার ৫০ বার',
    'দরুদ ৫০ বার',
    'কুরআনের অর্থ পড়া',
    'শারীরিক ব্যায়াম',
  ]),
  DefCategory('মাগরিব', [
    'জামাতে নামাজ',
    'সুন্নাত নামাজ',
    'আজকার',
    'সন্ধ্যার আমল',
    'সূরা ওয়াকিয়া',
  ]),
  DefCategory('এশা', [
    'জামাতে নামাজ',
    'সুন্নাত নামাজ',
    'আজকার',
    'সূরা মূলক',
    'হাদিস পাঠ',
    'ঘুমের আমল',
    'মুহাসাবা',
    'কর্মপরিকল্পনা লিখা',
    'দুয়া করা',
  ]),
  DefCategory('স্পেশাল টাস্ক', [
    'শান্ত থাকা',
    'ধীরে কথা বলা',
    'নজরে হিফাজত',
  ]),
];

Color parseHexColor(String hex) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final val = int.tryParse('FF$clean', radix: 16);
    if (val != null) return Color(val);
  }
  return const Color(0xFF1F6F54);
}

class ReminderSoundPreset {
  const ReminderSoundPreset({required this.id, required this.label});
  final String id;
  final String label;
}

const List<ReminderSoundPreset> reminderSoundPresets = [
  ReminderSoundPreset(id: 'darud_ar', label: 'দরুদ ধ্বনি (আরবি)'),
  ReminderSoundPreset(id: 'darud_bn', label: 'দরুদ ধ্বনি (বাংলা)'),
  ReminderSoundPreset(id: 'darud_swa', label: 'মৃদু তাসবীহ সুর'),
  ReminderSoundPreset(id: 'istigfar_ar', label: 'ইস্তিগফার (আরবি ১)'),
  ReminderSoundPreset(id: 'istigfar_ar2', label: 'ইস্তিগফার (আরবি ২)'),
  ReminderSoundPreset(id: 'subhanallah_ar', label: 'সুবহানাল্লাহ (আরবি)'),
  ReminderSoundPreset(id: 'alhamdulillah_ar', label: 'আলহামদুলিল্লাহ (আরবি)'),
  ReminderSoundPreset(id: 'allahu_akbar_ar', label: 'আল্লাহু আকবার (আরবি)'),
  ReminderSoundPreset(
      id: 'lailaha_illallah_ar', label: 'লা ইলাহা ইল্লাল্লাহ (আরবি)'),
  ReminderSoundPreset(id: 'default', label: 'ডিফল্ট নোটিফিকেশন সাউন্ড'),
  ReminderSoundPreset(id: 'custom', label: 'স্টোরেজ থেকে নিজের সাউন্ড'),
];

bool isPresetReminderSound(String id) {
  if (id == 'default' || id == 'custom') return false;
  return reminderSoundPresets.any((s) => s.id == id);
}

/// Sounds offered for a reminder. The list is narrowed to the matching
/// family (দরুদ / ইস্তিগফার / তাসবীহ) but [keepId] (the sound the reminder
/// already uses) is always included, so editing never silently changes it.
List<ReminderSoundPreset> reminderSoundPresetsFor({
  String? reminderId,
  String? title,
  String? keepId,
}) {
  final t = (title ?? '').trim();
  bool keepPreset(ReminderSoundPreset s) {
    if (s.id == 'default' || s.id == 'custom') return true;
    if (keepId != null && s.id == keepId) return true;
    if (reminderId == 'rem_darud' || t.contains('দরুদ')) {
      return s.id.startsWith('darud_');
    }
    if (reminderId == 'rem_istighfar' || t.contains('ইস্তিগফার')) {
      return s.id.startsWith('istigfar_');
    }
    if (reminderId == 'rem_tasbih' || t.contains('তাসবীহ')) {
      return !s.id.startsWith('darud_') && !s.id.startsWith('istigfar_');
    }
    return true;
  }

  return reminderSoundPresets.where(keepPreset).toList();
}

String reminderSoundLabel(String id) {
  for (final s in reminderSoundPresets) {
    if (s.id == id) return s.label;
  }
  return 'ডিফল্ট নোটিফিকেশন সাউন্ড';
}

/// Ids of the three built-in reminders. Their titles are fixed.
const Set<String> kDefaultReminderIds = {
  'rem_darud',
  'rem_istighfar',
  'rem_tasbih',
};

bool isDefaultReminder(String id) => kDefaultReminderIds.contains(id);
