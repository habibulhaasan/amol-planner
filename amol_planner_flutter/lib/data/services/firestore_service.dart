import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  void enableOfflinePersistence() {
    _db.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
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
