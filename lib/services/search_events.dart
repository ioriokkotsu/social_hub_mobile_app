import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

Future<List<DocumentSnapshot<Map<String, dynamic>>>> searchEvents(
  String keyword,
  String searchBy,
  String? eventCategory,
) async {
  try {
    Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collection('communityEvents')
        .where(
          'status',
          whereIn: const [
            'Active',
            'Closing Soon',
            'Past',
            'Completed',
            'Closed',
          ],
        );

    if (eventCategory != null &&
        eventCategory.isNotEmpty &&
        eventCategory != 'All') {
      query = query.where('eventCategory', isEqualTo: eventCategory);
    }

    final querySnapshot = await query.get();
    final trimmedKeyword = keyword.trim();

    if (trimmedKeyword.isEmpty) {
      return querySnapshot.docs;
    }

    final searchKeyword = trimmedKeyword.toLowerCase();
    final matchedEvents = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

    for (final doc in querySnapshot.docs) {
      final data = doc.data();
      final fieldValue = _fieldForSearch(data, searchBy);

      if (fieldValue != null &&
          fieldValue.toLowerCase().contains(searchKeyword)) {
        matchedEvents.add(doc);
      }
    }

    matchedEvents.sort((a, b) {
      final aField = (_fieldForSearch(a.data(), searchBy) ?? '').toLowerCase();
      final bField = (_fieldForSearch(b.data(), searchBy) ?? '').toLowerCase();

      final aStartsWith = aField.startsWith(searchKeyword);
      final bStartsWith = bField.startsWith(searchKeyword);

      if (aStartsWith && !bStartsWith) return -1;
      if (!aStartsWith && bStartsWith) return 1;

      return aField.compareTo(bField);
    });

    return matchedEvents;
  } catch (e) {
    debugPrint('Error searching events: $e');
    rethrow;
  }
}

String? _fieldForSearch(Map<String, dynamic> data, String searchBy) {
  switch (searchBy.toLowerCase()) {
    case 'title':
    default:
      final value = data['eventTitle'];
      return value?.toString();
  }
}
