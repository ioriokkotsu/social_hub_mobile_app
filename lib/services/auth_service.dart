import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<UserCredential> createVolunteerAuthAccount(
    String email,
    String password,
  ) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final user = userCredential.user;
      if (user != null && !user.emailVerified) {
        await user.sendEmailVerification();
      }

      return userCredential;
    } on FirebaseAuthException catch (e) {
      _rethrowAuthException(e);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<UserCredential> signUpWithEmail(
    String email,
    String password, {
    required String name,
    required String occupation,
    required String number,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final user = userCredential.user;
      if (user != null) {
        final trimmedName = name.trim();
        if (trimmedName.isNotEmpty) {
          await user.updateDisplayName(trimmedName);
        }
        if (!user.emailVerified) {
          await user.sendEmailVerification();
        }
      }

      return userCredential;
    } on FirebaseAuthException catch (e) {
      _rethrowAuthException(e);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No signed-in user.');
    }
    if (!user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  Future<bool> refreshEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) {
      return false;
    }
    await user.reload();
    final refreshed = _auth.currentUser;
    if (refreshed != null && refreshed.emailVerified) {
      await refreshed.getIdToken(true);
      return true;
    }
    return false;
  }

  Future<void> completeVolunteerProfile({
    required String name,
    required String occupation,
    required String number,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final trimmedName = name.trim();
    final trimmedOccupation = occupation.trim();
    final trimmedNumber = number.trim();
    if (trimmedName.isEmpty ||
        trimmedOccupation.isEmpty ||
        trimmedNumber.isEmpty) {
      throw ArgumentError('Name, occupation, and contact number are required.');
    }

    await user.reload();
    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null || !refreshedUser.emailVerified) {
      throw StateError(
        'Please verify your email address before completing profile setup.',
      );
    }

    await refreshedUser.getIdToken(true);

    final userRef = _firestore.collection('users').doc(refreshedUser.uid);
    final existing = await userRef.get();
    if (existing.exists) {
      return;
    }

    final canonicalEmail = (refreshedUser.email ?? '').trim().toLowerCase();
    if (canonicalEmail.isEmpty) {
      throw StateError('Verified account is missing an email address.');
    }

    try {
      final batch = _firestore.batch();
      batch.set(userRef, {
        'uid': refreshedUser.uid,
        'email': canonicalEmail,
        'displayName': trimmedName,
        'occupation': trimmedOccupation,
        'createdAt': FieldValue.serverTimestamp(),
        'hoursLogged': 0,
        'totalDonated': 0.0,
        'profileURL': '',
        'contactNumber': trimmedNumber,
        'listJoinedEvents': <Map<String, dynamic>>[],
      });
      batch.set(_firestore.collection('users_public').doc(refreshedUser.uid), {
        'uid': refreshedUser.uid,
        'displayName': trimmedName,
        'occupation': trimmedOccupation,
        'profileURL': '',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (e) {
      debugPrint('Failed to complete volunteer profile: $e');
      throw Exception('Failed to complete volunteer profile: $e');
    }
  }

  Never _rethrowAuthException(FirebaseAuthException e) {
    if (e.code == 'weak-password') {
      throw Exception('The password provided is too weak.');
    } else if (e.code == 'email-already-in-use') {
      throw Exception('An account already exists for that email.');
    } else if (e.code == 'invalid-email') {
      throw Exception('The email address is not valid.');
    }
    throw Exception(e.message ?? 'An unknown error occurred.');
  }

  Future<UserCredential> loginWithEmail(String email, String password) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      return userCredential;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw Exception('No user found for that email.');
      } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw Exception('Wrong password provided for that user.');
      } else if (e.code == 'invalid-email') {
        throw Exception('The email address is not valid.');
      }
      throw Exception(e.message ?? 'An unknown error occurred.');
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<Map<String, dynamic>?> getUserData(String? uid) async {
    if (uid == null || uid.isEmpty) {
      return null;
    }
    try {
      DocumentSnapshot<Map<String, dynamic>> doc = await _firestore
          .collection('users')
          .doc(uid)
          .get();
      if (doc.exists && doc.data() != null) {
        return {...doc.data()!};
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch user data: ${e.toString()}');
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> getUserDataSnapshot(
    String? uid,
  ) {
    if (uid == null || uid.isEmpty) {
      return const Stream.empty();
    }
    return _firestore.collection('users').doc(uid).snapshots();
  }

  Future<Map<String, dynamic>?> getPublicUserData(String? uid) async {
    if (uid == null || uid.isEmpty) {
      return null;
    }
    try {
      DocumentSnapshot<Map<String, dynamic>> doc = await _firestore
          .collection('users_public')
          .doc(uid)
          .get();
      if (doc.exists && doc.data() != null) {
        return {...doc.data()!};
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch public user data: ${e.toString()}');
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> getPublicUserSnapshot(
    String? uid,
  ) {
    if (uid == null || uid.isEmpty) {
      return const Stream.empty();
    }
    return _firestore.collection('users_public').doc(uid).snapshots();
  }

  Future<Map<String, dynamic>?> getCollectionData(
    dynamic referenceOrUid,
    String collection,
  ) async {
    try {
      DocumentSnapshot doc;

      if (referenceOrUid is DocumentReference) {
        doc = await referenceOrUid.get();
      } else if (referenceOrUid is String &&
          referenceOrUid.isNotEmpty &&
          collection.isNotEmpty) {
        doc = await _firestore.collection(collection).doc(referenceOrUid).get();
      } else {
        return null;
      }

      if (doc.exists) {
        final rawData = doc.data();
        if (rawData is Map<String, dynamic>) {
          return {...rawData, 'uid': doc.id};
        }
        if (rawData is Map) {
          return {...Map<String, dynamic>.from(rawData), 'uid': doc.id};
        }
      }

      return null;
    } catch (e) {
      throw Exception('Failed to fetch collection data: ${e.toString()}');
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> getCollectionDataSnapshot(
    dynamic referenceOrUid,
    String collection,
  ) {
    if (referenceOrUid is DocumentReference<Map<String, dynamic>>) {
      return referenceOrUid.snapshots();
    }
    if (referenceOrUid is DocumentReference) {
      return _firestore.doc(referenceOrUid.path).snapshots();
    }
    if (referenceOrUid is String &&
        referenceOrUid.isNotEmpty &&
        collection.isNotEmpty) {
      return _firestore.collection(collection).doc(referenceOrUid).snapshots();
    }
    return const Stream.empty();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getCollectionStream(
    String collection,
  ) {
    return _firestore.collection(collection).snapshots();
  }

  Future<void> updateCollection(
    String uid,
    Map<String, dynamic> data, {
    String collection = 'users',
  }) async {
    if (uid.isEmpty || collection.isEmpty) {
      throw ArgumentError('Collection and document ID cannot be empty.');
    }
    try {
      await _firestore.collection(collection).doc(uid).update(data);
    } catch (e) {
      throw Exception('Failed to update $collection data: ${e.toString()}');
    }
  }

  Future<String?> getFieldOfCollectionFromPath(
    String path,
    String fieldName,
  ) async {
    if (path.isEmpty) {
      return null;
    }
    try {
      DocumentSnapshot doc = await _firestore.doc(path).get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        final value = data?[fieldName];
        return value?.toString();
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  Future<void> addDocToCollection(
    String collection,
    Map<String, dynamic> data,
  ) async {
    try {
      await _firestore.collection(collection).add(data);
    } catch (e) {
      throw Exception('Failed to add data to collection: ${e.toString()}');
    }
  }
}
