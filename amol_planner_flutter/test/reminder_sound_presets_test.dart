import 'package:amol_planner/domain/constants.dart';
import 'package:amol_planner/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  defaultReminderTests();
  group('reminderSoundPresetsFor', () {
    test('always offers default and custom', () {
      final ids = reminderSoundPresetsFor(title: 'দরুদ').map((s) => s.id);
      expect(ids, containsAll(['default', 'custom']));
    });

    test('keeps the currently selected sound even if filtered out', () {
      final ids = reminderSoundPresetsFor(
        reminderId: 'rem_darud',
        keepId: 'istigfar_ar',
      ).map((s) => s.id);
      expect(ids, contains('istigfar_ar'));
      expect(ids, contains('darud_ar'));
    });

    test('filters to the matching family', () {
      final ids = reminderSoundPresetsFor(reminderId: 'rem_istighfar')
          .map((s) => s.id)
          .toList();
      expect(ids.where((i) => i.startsWith('darud_')), isEmpty);
      expect(ids, contains('istigfar_ar'));
    });

    test('isPresetReminderSound covers bundled sounds only', () {
      expect(isPresetReminderSound('subhanallah_ar'), isTrue);
      expect(isPresetReminderSound('default'), isFalse);
      expect(isPresetReminderSound('custom'), isFalse);
    });
  });
}

void defaultReminderTests() {
  group('default reminders', () {
    test('built-in ids are recognised', () {
      expect(isDefaultReminder('rem_darud'), isTrue);
      expect(isDefaultReminder('rem_istighfar'), isTrue);
      expect(isDefaultReminder('rem_tasbih'), isTrue);
      expect(isDefaultReminder('custom_123'), isFalse);
    });

    test('missing built-ins are restored when loading a saved config', () {
      final json = PlannerConfig(
        reminders: [ZikrReminder(id: 'mine', title: 'My reminder')],
      ).toJson();
      final loaded = PlannerConfig.fromJson(json);
      final ids = loaded.reminders.map((r) => r.id).toList();
      expect(ids, containsAll(['rem_darud', 'rem_istighfar', 'rem_tasbih']));
      expect(ids, contains('mine'));
    });
  });
}
