import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/utils/firestore_helpers.dart';

const Set<String> _validReviewStatuses = {'Approved', 'Rejected'};
const Set<String> _activeEventStatuses = {'Active', 'Closing Soon'};

Future<void> updateApplicationStatus(
  String newStatus,
  String applicationID,
) async {
  if (applicationID.trim().isEmpty) {
    throw ArgumentError('Application ID cannot be empty.');
  }
  if (!_validReviewStatuses.contains(newStatus)) {
    throw ArgumentError('Invalid application status: $newStatus.');
  }

  final firestore = FirebaseFirestore.instance;
  final applicationRef = firestore
      .collection('volunteerApplication')
      .doc(applicationID);

  try {
    await firestore.runTransaction((transaction) async {
      final applicationDoc = await transaction.get(applicationRef);
      if (!applicationDoc.exists) {
        throw Exception('Volunteer application not found.');
      }

      final appData = applicationDoc.data() ?? <String, dynamic>{};
      final currentStatus = appData['status'] as String?;

      if (currentStatus != 'Pending') {
        throw StateError(
          'Volunteer application has already been processed (status: ${currentStatus ?? 'unknown'}).',
        );
      }

      if (newStatus != 'Approved') {
        transaction.update(applicationRef, {'status': newStatus});
        return;
      }

      final rawUserRef = appData['userID'];
      final rawEventRef = appData['eventID'];
      if (rawUserRef is! DocumentReference ||
          rawEventRef is! DocumentReference) {
        throw Exception('Application is missing valid user or event reference.');
      }

      final userRef = firestore.doc(rawUserRef.path);
      final eventRef = firestore.doc(rawEventRef.path);
      final volunteerRef = eventRef.collection('volunteers').doc(userRef.id);

      final volunteerDoc = await transaction.get(volunteerRef);
      final rawRole = appData['roleApplied'];
      final roleApplied =
          (rawRole is String && rawRole.isNotEmpty) ? rawRole : 'General Volunteer';

      transaction.update(applicationRef, {'status': newStatus});
      if (!volunteerDoc.exists) {
        transaction.set(volunteerRef, {
          'userID': userRef,
          'roleApplied': roleApplied,
          'totalLogHours': 0,
          'joinedAt': FieldValue.serverTimestamp(),
        });
        transaction.update(eventRef, {
          'volunteersCount': FieldValue.increment(1),
          'lastEnrolledVolunteerUid': userRef.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  } on ArgumentError {
    rethrow;
  } on StateError {
    rethrow;
  } catch (e) {
    debugPrint('Error updating application status: $e');
    throw Exception('Failed to update application status: $e');
  }
}

Future<void> submitLogHours(
  DocumentReference userRef,
  DocumentReference eventRef,
  int hours,
  String taskCompleted,
  DateTime? logsDate,
) async {
  final trimmedTask = taskCompleted.trim();
  if (hours < 1 || hours > 500) {
    throw ArgumentError('Logged hours must be between 1 and 500.');
  }
  if (trimmedTask.isEmpty) {
    throw ArgumentError('Task description cannot be empty.');
  }

  try {
    final firestore = FirebaseFirestore.instance;
    final eventDoc = await eventRef.get();
    final eventData = eventDoc.data() as Map<String, dynamic>?;
    final ngoId = eventData?['organizedBy'];
    final status = eventData?['status'] as String?;

    if (!eventDoc.exists || ngoId is! DocumentReference) {
      throw Exception('Event does not exist or is missing organizer details.');
    }
    if (!_activeEventStatuses.contains(status)) {
      throw StateError(
        'Hours can only be logged for Active or Closing Soon events.',
      );
    }

    final appDoc = await firestore
        .collection('volunteerApplication')
        .doc('${eventRef.id}_${userRef.id}')
        .get();
    if (!appDoc.exists || appDoc.data()?['status'] != 'Approved') {
      throw StateError(
        'You must have an approved volunteer application for this event before logging hours.',
      );
    }

    if (logsDate != null) {
      final maxAllowed = DateTime.now().add(const Duration(days: 1));
      if (logsDate.isAfter(maxAllowed)) {
        throw ArgumentError('Log date cannot be more than 1 day in the future.');
      }
      final startDate = asDateTime(eventData?['startDate']);
      if (startDate != null &&
          logsDate.isBefore(startDate.subtract(const Duration(days: 1)))) {
        throw ArgumentError(
          'Log date cannot be earlier than 1 day before the event start date.',
        );
      }
    }

    String? userName;
    String? userAvatar;
    try {
      final isOwner = FirebaseAuth.instance.currentUser?.uid == userRef.id;
      final profileDoc = await firestore
          .collection(isOwner ? 'users' : 'users_public')
          .doc(userRef.id)
          .get();
      if (profileDoc.exists) {
        final profile = profileDoc.data();
        final rawName = profile?['displayName'];
        if (rawName is String) {
          userName = rawName;
        }
        final rawAvatar = profile?['profileURL'];
        if (rawAvatar is String) {
          userAvatar = rawAvatar;
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch profile for log denormalization: $e');
    }

    await AuthService().addDocToCollection('volunteerLogs', {
      'userID': userRef,
      'eventID': eventRef,
      'ngoID': ngoId,
      'hoursClaimed': hours,
      'submittedAt': FieldValue.serverTimestamp(),
      'logsDate': logsDate ?? FieldValue.serverTimestamp(),
      'status': 'Pending',
      'taskCompleted': trimmedTask,
      'userName': ?userName,
      'userAvatar': ?userAvatar,
    });
  } on ArgumentError {
    rethrow;
  } on StateError {
    rethrow;
  } catch (e) {
    debugPrint('Error submitting log hours: $e');
    throw Exception('Failed to submit log hours: $e');
  }
}

Future<void> updateStatusLogHours(String logID, String newStatus) async {
  if (logID.trim().isEmpty) {
    throw ArgumentError('Log ID cannot be empty.');
  }
  if (!_validReviewStatuses.contains(newStatus)) {
    throw ArgumentError('Invalid log status: $newStatus.');
  }

  final firestore = FirebaseFirestore.instance;
  final logRef = firestore.collection('volunteerLogs').doc(logID);

  try {
    await firestore.runTransaction((transaction) async {
      final logDoc = await transaction.get(logRef);
      if (!logDoc.exists) {
        throw Exception('Volunteer log not found.');
      }

      final logData = logDoc.data() ?? <String, dynamic>{};
      final currentStatus = logData['status'] as String?;

      if (currentStatus != 'Pending') {
        throw StateError(
          'Volunteer log has already been processed (status: ${currentStatus ?? 'unknown'}).',
        );
      }

      if (newStatus != 'Approved') {
        transaction.update(logRef, {'status': newStatus});
        return;
      }

      final rawUserRef = logData['userID'];
      final rawEventRef = logData['eventID'];
      if (rawUserRef is! DocumentReference ||
          rawEventRef is! DocumentReference) {
        throw Exception('Volunteer log is missing valid user or event reference.');
      }

      final int hoursClaimed = asInt(logData['hoursClaimed']);
      if (hoursClaimed < 1 || hoursClaimed > 500) {
        throw Exception('Invalid hoursClaimed value in volunteer log.');
      }

      final userRef = firestore.doc(rawUserRef.path);
      final eventRef = firestore.doc(rawEventRef.path);
      final volunteerRef = eventRef.collection('volunteers').doc(userRef.id);

      final volunteerDoc = await transaction.get(volunteerRef);
      if (!volunteerDoc.exists) {
        throw StateError('Volunteer is not enrolled in this event.');
      }

      transaction.update(logRef, {'status': newStatus});
      transaction.update(volunteerRef, {
        'totalLogHours': FieldValue.increment(hoursClaimed),
        'lastApprovedLogId': logID,
      });
    });
  } on ArgumentError {
    rethrow;
  } on StateError {
    rethrow;
  } catch (e) {
    debugPrint('Error updating log hours status: $e');
    throw Exception('Failed to update log hours status: $e');
  }
}
