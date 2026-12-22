import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class _VolunteerRosterData {
  final String eventTitle;
  final List<_VolunteerEntry> volunteers;
  final Map<String, List<Map<String, dynamic>>> logsByUserId;

  const _VolunteerRosterData({
    required this.eventTitle,
    required this.volunteers,
    required this.logsByUserId,
  });
}

class _VolunteerEntry {
  final String userID;
  final String name;
  final String occupation;
  final String? avatarUrl;
  final String email;
  final String phone;
  final int logHours;

  const _VolunteerEntry({
    required this.userID,
    required this.name,
    required this.occupation,
    required this.avatarUrl,
    required this.email,
    required this.phone,
    required this.logHours,
  });
}

class VolunteerListPage extends StatefulWidget {
  final String eventID;

  const VolunteerListPage({super.key, required this.eventID});

  @override
  State<VolunteerListPage> createState() => _VolunteerListPageState();
}

class _VolunteerListPageState extends State<VolunteerListPage> {
  late final Future<_VolunteerRosterData> _rosterFuture;

  @override
  void initState() {
    super.initState();
    _rosterFuture = _loadRoster();
  }

  Future<_VolunteerRosterData> _loadRoster() async {
    final firestore = FirebaseFirestore.instance;
    final eventRef = firestore.collection('communityEvents').doc(widget.eventID);
    final uid = AuthService().currentUser?.uid;
    final ngoRef = (uid != null && uid.isNotEmpty)
        ? firestore.collection('ngo').doc(uid)
        : null;

    if (ngoRef == null) {
      final eventDoc = await eventRef.get();
      final eventTitle = eventDoc.exists
          ? (eventDoc.data()?['eventTitle'] ?? 'Event').toString()
          : 'Event';
      return _VolunteerRosterData(
        eventTitle: eventTitle,
        volunteers: const [],
        logsByUserId: const {},
      );
    }

    final results = await Future.wait<dynamic>([
      eventRef.get(),
      firestore
          .collection('volunteerApplication')
          .where('ngoID', isEqualTo: ngoRef)
          .where('eventID', isEqualTo: eventRef)
          .where('status', isEqualTo: 'Approved')
          .get(),
      firestore
          .collection('volunteerLogs')
          .where('ngoID', isEqualTo: ngoRef)
          .where('eventID', isEqualTo: eventRef)
          .where('status', isEqualTo: 'Approved')
          .get(),
    ]);

    final eventDoc = results[0] as DocumentSnapshot<Map<String, dynamic>>;
    final appsSnapshot = results[1] as QuerySnapshot<Map<String, dynamic>>;
    final logsSnapshot = results[2] as QuerySnapshot<Map<String, dynamic>>;

    final eventTitle = eventDoc.exists
        ? (eventDoc.data()?['eventTitle'] ?? 'Event').toString()
        : 'Event';

    final logsByUserId = <String, List<Map<String, dynamic>>>{};
    final totalHoursByUserId = <String, int>{};
    for (final logDoc in logsSnapshot.docs) {
      final logData = logDoc.data();
      final rawUserRef = logData['userID'];
      if (rawUserRef is DocumentReference) {
        final userId = rawUserRef.id;
        logsByUserId.putIfAbsent(userId, () => []).add(logData);
        totalHoursByUserId[userId] =
            (totalHoursByUserId[userId] ?? 0) + asInt(logData['hoursClaimed']);
      }
    }

    final rawAppsByUserId = <String, Map<String, dynamic>>{};
    final fallbackUserIds = <String>[];
    for (final appDoc in appsSnapshot.docs) {
      final appData = appDoc.data();
      final rawUserRef = appData['userID'];
      if (rawUserRef is! DocumentReference) continue;
      final userId = rawUserRef.id;
      if (rawAppsByUserId.containsKey(userId)) continue;
      rawAppsByUserId[userId] = appData;

      final name = (appData['applicantName'] as String?)?.trim() ?? '';
      final occupation =
          (appData['applicantOccupation'] as String?)?.trim() ?? '';
      final avatar = (appData['applicantProfileURL'] as String?)?.trim() ?? '';
      if (name.isEmpty || occupation.isEmpty || avatar.isEmpty) {
        fallbackUserIds.add(userId);
      }
    }

    final publicUsersById = <String, Map<String, dynamic>>{};
    if (fallbackUserIds.isNotEmpty) {
      final publicDocs = await Future.wait(
        fallbackUserIds.map(
          (id) => firestore.collection('users_public').doc(id).get(),
        ),
      );
      for (final doc in publicDocs) {
        if (doc.exists && doc.data() != null) {
          publicUsersById[doc.id] = doc.data()!;
        }
      }
    }

    final volunteers = <_VolunteerEntry>[];
    rawAppsByUserId.forEach((userId, appData) {
      final publicData = publicUsersById[userId];
      final rawName = (appData['applicantName'] as String?)?.trim() ?? '';
      final fallbackName =
          (publicData?['displayName'] as String?)?.trim() ?? '';
      final displayName = rawName.isNotEmpty
          ? rawName
          : (fallbackName.isNotEmpty ? fallbackName : 'Unknown User');

      final rawOccupation =
          (appData['applicantOccupation'] as String?)?.trim() ?? '';
      final fallbackOccupation =
          (publicData?['occupation'] as String?)?.trim() ?? '';
      final occupation = rawOccupation.isNotEmpty
          ? rawOccupation
          : fallbackOccupation;

      final rawAvatar =
          (appData['applicantProfileURL'] as String?)?.trim() ?? '';
      final fallbackAvatar =
          (publicData?['profileURL'] as String?)?.trim() ?? '';
      final avatarUrl = rawAvatar.isNotEmpty
          ? rawAvatar
          : (fallbackAvatar.isNotEmpty ? fallbackAvatar : null);

      final rawEmail = (appData['applicantEmail'] as String?)?.trim() ?? '';
      final rawPhone = (appData['applicantPhone'] as String?)?.trim() ?? '';

      volunteers.add(
        _VolunteerEntry(
          userID: userId,
          name: displayName,
          occupation: occupation,
          avatarUrl: avatarUrl,
          email: rawEmail.isNotEmpty ? rawEmail : 'No Email',
          phone: rawPhone.isNotEmpty ? rawPhone : 'No Phone',
          logHours: totalHoursByUserId[userId] ?? 0,
        ),
      );
    });

    return _VolunteerRosterData(
      eventTitle: eventTitle,
      volunteers: volunteers,
      logsByUserId: logsByUserId,
    );
  }

  void _showVolunteerDetailSheet(
    BuildContext context,
    String name,
    String role,
    String email,
    String phone,
    String occupation,
    String hours,
    String? imgUrl,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(32),
              topRight: Radius.circular(32),
            ),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        SafeAvatar(
                          imageUrl: imgUrl,
                          radius: 32,
                          fallbackText: name,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textMain,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  role.toUpperCase(),
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.gray100,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(Icons.close, size: 16),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildDetailRow(Icons.email, email),
              const SizedBox(height: 12),
              _buildDetailRow(Icons.phone, phone),
              const SizedBox(height: 12),
              _buildDetailRow(Icons.work, occupation),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 16),
                    Text(
                      hours,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.appBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray100),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textMuted, size: 20),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textMain,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBg,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textMuted),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Volunteer Roster',
              style: GoogleFonts.poppins(
                color: AppColors.textMain,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            FirestoreFutureBuilder<_VolunteerRosterData>(
              width: 135.6,
              height: 13,
              future: _rosterFuture,
              builder: (roster) {
                return Text(
                  roster.eventTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
            ),
          ],
        ),
      ),
      body: FirestoreFutureBuilder<_VolunteerRosterData>(
        future: _rosterFuture,
        builder: (roster) {
          final volunteers = roster.volunteers;
          if (volunteers.isEmpty) {
            return const Center(child: Text('No volunteers found.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(24),
            physics: const BouncingScrollPhysics(),
            itemCount: volunteers.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final entry = volunteers[index];
              final role = entry.occupation.isNotEmpty
                  ? entry.occupation
                  : 'Volunteer';
              final occupationLabel = entry.occupation.isNotEmpty
                  ? entry.occupation
                  : 'No Occupation';
              final hoursText = '${entry.logHours} hrs';
              final tasks = roster.logsByUserId[entry.userID] ?? const [];

              return _buildVolunteerCard(
                name: entry.name,
                role: role,
                hours: hoursText,
                imgUrl: entry.avatarUrl,
                email: entry.email,
                phone: entry.phone,
                occupation: occupationLabel,
                tasks: tasks,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildVolunteerCard({
    required String name,
    required String role,
    required String hours,
    required String? imgUrl,
    required String email,
    required String phone,
    required String occupation,
    required List<Map<String, dynamic>> tasks,
  }) {
    return GestureDetector(
      onTap: () => _showVolunteerDetailSheet(
        context,
        name,
        role,
        email,
        phone,
        occupation,
        hours,
        imgUrl,
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gray100),
          boxShadow: softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SafeAvatar(
                  imageUrl: imgUrl,
                  radius: 20,
                  fallbackText: name,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '$role • $hours',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24, thickness: 1, color: AppColors.gray100),
            const Text(
              'Tasks Completed:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const Divider(),
            if (tasks.isEmpty)
              const Text(
                'No approved tasks yet.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              )
            else
              ListView.separated(
                separatorBuilder: (context, index) => const Divider(),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: tasks.length,
                itemBuilder: (context, index) {
                  final log = tasks[index];
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '> ${(log['taskCompleted'] ?? '').toString()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${asInt(log['hoursClaimed'])} hrs',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
