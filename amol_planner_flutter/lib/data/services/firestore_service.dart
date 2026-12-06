import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class PersistenceStatus {
  const PersistenceStatus({
    required this.enabled,
    this.error,
  });

  final bool enabled;
  final String? error;
}

class FirestoreService {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  PersistenceStatus persistenceStatus = const PersistenceStatus(enabled: false);

  PersistenceStatus enableOfflinePersistence() {
    try {
      _db.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      persistenceStatus = const PersistenceStatus(enabled: true);
    } catch (e, st) {
      final msg = 'অফলাইন পারসিস্টেন্স চালু করা যায়নি: ${describeError(e)}';
      developer.log(
        'Failed to enable Firestore offline persistence',
        name: 'FirestoreService',
        level: 1000,
        error: e,
        stackTrace: st,
      );
      debugPrint('[FirestoreService] $msg');
      persistenceStatus = PersistenceStatus(enabled: false, error: msg);
    }
    return persistenceStatus;
  }

  static String describeError(Object error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' =>
          'অনুমতি নেই (permission-denied): অনুগ্রহ করে পুনরায় লগইন করুন বা Firestore rules যাচাই করুন।',
        'unauthenticated' =>
          'লগইন সেশন পাওয়া যায়নি (unauthenticated): আবার সাইন-ইন করুন।',
        'invalid-argument' =>
          'অবৈধ ডেটা ফরম্যাট (invalid-argument): সংরক্ষণ করা যায়নি।',
        'unavailable' =>
          'নেটওয়ার্ক বা সার্ভার পাওয়া যাচ্ছে না (unavailable): অফলাইন কিউতে রাখা হয়েছে।',
        'deadline-exceeded' =>
          'সার্ভার সাড়া দিতে দেরি করছে (deadline-exceeded): পরে আবার চেষ্টা হবে।',
        _ => '${error.code}: ${error.message ?? error.toString()}',
      };
    }
    return error.toString();
  }

  DocumentReference<Map<String, dynamic>> configDoc(String uid) =>
      _db.collection('users').doc(uid).collection('meta').doc('config');

  CollectionReference<Map<String, dynamic>> habitsCol(String uid) =>
      _db.collection('users').doc(uid).collection('habits');

  CollectionReference<Map<String, dynamic>> calendarCol(String uid) =>
      _db.collection('users').doc(uid).collection('calendar');

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchConfig(String uid) =>
      configDoc(uid).snapshots(includeMetadataChanges: true);

  Stream<QuerySnapshot<Map<String, dynamic>>> watchHabits(String uid) =>
      habitsCol(uid).snapshots(includeMetadataChanges: true);

  Stream<QuerySnapshot<Map<String, dynamic>>> watchCalendar(String uid) =>
      calendarCol(uid).snapshots(includeMetadataChanges: true);

  Future<void> saveConfig(String uid, Map<String, dynamic> data) =>
      configDoc(uid).set(data);

  Future<void> saveMonth(
    String uid,
    String key,
    Map<String, dynamic> data,
  ) =>
      habitsCol(uid).doc(key).set(data);

  Future<void> saveCalendar(
    String uid,
    String key,
    Map<String, dynamic> data,
  ) =>
      calendarCol(uid).doc(key).set(data);
}
