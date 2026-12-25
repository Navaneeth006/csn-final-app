import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'csn_firebase_options.dart';

class CsnAccess {
  const CsnAccess({required this.role, this.clubId});
  final String role;
  final String? clubId;
}

class CsnFirebaseBackend {
  static bool ready = false;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Future<void> initialize() async {
    final options = CsnFirebaseOptions.currentPlatform;
    if (options == null) return;
    try {
      await Firebase.initializeApp(options: options);
      ready = true;
    } on FirebaseException {
      ready = false;
    } catch (_) {
      ready = false;
    }
  }

  static Future<List<Map<String, dynamic>>> getClubs() async {
    final snapshot = await _db.collection('clubs').get();
    return snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
  }

  static Future<List<Map<String, dynamic>>> getEvents() async {
    final snapshot = await _db.collection('events').get();
    return snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
  }

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>> watchClubs(
    void Function(List<Map<String, dynamic>>) onChanged,
  ) => _db.collection('clubs').snapshots().listen((snapshot) {
    onChanged(
      snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList(),
    );
  });

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>> watchEvents(
    void Function(List<Map<String, dynamic>>) onChanged,
  ) => _db.collection('events').snapshots().listen((snapshot) {
    onChanged(
      snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList(),
    );
  });

  static Future<CsnAccess> signIn(String email, String password) async {
    final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final claims = (await credential.user!.getIdTokenResult(true)).claims ?? {};
    if (claims['admin'] == true) return const CsnAccess(role: 'admin');
    final clubId = claims['clubId'];
    if (clubId is String && clubId.isNotEmpty) {
      return CsnAccess(role: 'club', clubId: clubId);
    }
    await FirebaseAuth.instance.signOut();
    throw FirebaseAuthException(
      code: 'missing-role',
      message: 'This account has no CSN.Live Admin or Club access yet.',
    );
  }

  static Future<void> signOut() => FirebaseAuth.instance.signOut();

  /// Create a club login, or set a new password for an existing club login.
  /// The Cloud Function checks the admin role on the server.
  static Future<void> saveClubLogin({
    required String email,
    required String password,
    required String clubId,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('setClubLogin').call({
      'email': email,
      'password': password,
      'clubId': clubId,
    });
  }

  /// Remove the login of a deleted club.
  static Future<void> deleteClubLogin({
    required String email,
    required String clubId,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('deleteClubLogin').call({
      'email': email,
      'clubId': clubId,
    });
  }

  /// Send a password reset link to the email address.
  static Future<void> sendPasswordReset(String email) =>
      FirebaseAuth.instance.sendPasswordResetEmail(
        email: email.trim().toLowerCase(),
      );

  static Future<String> uploadImage(String path, String objectPath) async {
    final ref = FirebaseStorage.instance.ref().child(objectPath);
    await ref.putFile(
      File(path),
      SettableMetadata(contentType: _contentTypeFor(path)),
    );
    return ref.getDownloadURL();
  }

  /// Storage rules only accept image/jpeg, image/png and image/webp, and the
  /// Android SDK does not infer a MIME type from the file name, so name it here.
  static String _contentTypeFor(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }

  static Future<void> saveClub(Map<String, dynamic> club) async {
    final id = club.remove('id') as String;
    await _db.collection('clubs').doc(id).set(club, SetOptions(merge: true));
  }

  static Future<void> saveEvent(Map<String, dynamic> event) async {
    final id = event.remove('id') as String;
    await _db.collection('events').doc(id).set(event, SetOptions(merge: true));
  }

  static Future<void> deleteClub(String id) =>
      _db.collection('clubs').doc(id).delete();

  static Future<void> deleteEvent(String id) =>
      _db.collection('events').doc(id).delete();
}
