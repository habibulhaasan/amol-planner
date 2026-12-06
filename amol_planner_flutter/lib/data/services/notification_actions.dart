import 'dart:async';
import 'dart:developer' as developer;
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Action ids shown as buttons on habit notifications.
const String kActionHabitDone = 'habit_done';
const String kActionHabitNotDone = 'habit_not_done';

/// Payload format: `habit|<uid>|<habitId>|<yyyy-MM-dd or empty>`.
/// An empty date means "the day the user taps the button".
String buildHabitPayload({
  required String uid,
  required String habitId,
  String? isoDate,
}) =>
    'habit|$uid|$habitId|${isoDate ?? ''}';

/// Entry point used when the app process is NOT in the foreground
/// (app asleep / swiped away). Must be a top-level function and annotated,
/// otherwise Android cannot find it after the app is killed.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  await handleNotificationResponse(response);
}

/// Shared by the foreground callback and the background callback.
Future<void> handleNotificationResponse(NotificationResponse r) async {
  final action = r.actionId;
  if (action != kActionHabitDone && action != kActionHabitNotDone) return;

  final parts = (r.payload ?? '').split('|');
  if (parts.length < 3 || parts[0] != 'habit') return;
  final uid = parts[1];
  final habitId = parts[2];
  final iso = parts.length > 3 ? parts[3] : '';
  if (uid.isEmpty || habitId.isEmpty) return;

  var date = DateTime.now();
  if (iso.isNotEmpty) {
    date = DateTime.tryParse(iso) ?? date;
  }

  try {
    // Safe to call repeatedly; returns the existing default app.
    await Firebase.initializeApp();

    // Doc layout matches PlannerRepository: users/{uid}/habits/{year}-{month0}
    // with field c.{habitId} = [dayOfMonth, ...].
    // arrayUnion / arrayRemove are atomic and need no read, so this works
    // offline: the write is stored in Firestore's local queue and uploaded
    // automatically the next time the device has a connection.
    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('habits')
        .doc('${date.year}-${date.month - 1}');
    final op = action == kActionHabitDone
        ? FieldValue.arrayUnion([date.day])
        : FieldValue.arrayRemove([date.day]);

    // While offline the returned future only completes once the server
    // acknowledges, but the local write is already persisted. Don't hang.
    await ref
        .set({
          'c': {habitId: op},
        }, SetOptions(merge: true))
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  } catch (e, st) {
    developer.log(
      'Habit notification action failed',
      name: 'NotificationActions',
      level: 1000,
      error: e,
      stackTrace: st,
    );
  }
}
