import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/admin/admin_ops.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/stream_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class PendingVolunteersPage extends StatefulWidget {
  const PendingVolunteersPage({
    super.key,
    required this.eventID,
    required this.title,
  });

  final String eventID;
  final String title;

  @override
  State<PendingVolunteersPage> createState() => _PendingVolunteersPageState();
}

class _PendingVolunteersPageState extends State<PendingVolunteersPage> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _allAppsStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _pendingAppsStream;
  final Map<String, Stream<DocumentSnapshot<Map<String, dynamic>>>>
      _publicUserStreams = {};
  final Set<String> _processingAppIds = <String>{};

  @override
  void initState() {
    super.initState();
    final uid = AuthService().currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      final ngoRef = FirebaseFirestore.instance.collection('ngo').doc(uid);
      final eventRef = FirebaseFirestore.instance
          .collection('communityEvents')
          .doc(widget.eventID);
      _allAppsStream = FirebaseFirestore.instance
          .collection('volunteerApplication')
          .where('ngoID', isEqualTo: ngoRef)
          .where('eventID', isEqualTo: eventRef)
          .snapshots();
      _pendingAppsStream = FirebaseFirestore.instance
          .collection('volunteerApplication')
          .where('ngoID', isEqualTo: ngoRef)
          .where('eventID', isEqualTo: eventRef)
          .where('status', isEqualTo: 'Pending')
          .snapshots();
    } else {
      _allAppsStream = const Stream.empty();
      _pendingAppsStream = const Stream.empty();
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _publicUserStreamFor(
    String userId,
  ) {
    return _publicUserStreams.putIfAbsent(
      userId,
      () => FirebaseFirestore.instance
          .collection('users_public')
          .doc(userId)
          .snapshots(),
    );
  }

  Future<void> _handleApplicationDecision(String id, String status) async {
    if (_processingAppIds.contains(id)) return;
    setState(() => _processingAppIds.add(id));
    try {
      await updateApplicationStatus(status, id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'Approved'
                ? 'Volunteer application approved.'
                : 'Volunteer application rejected.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update application: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _processingAppIds.remove(id));
      }
    }
  }

  Widget _buildCountsRow(int pending, int approved) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.appBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                const Text(
                  'Pending',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '$pending',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.appBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                const Text(
                  'Approved',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '$approved',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
              'Pending Volunteers',
              style: GoogleFonts.poppins(
                color: AppColors.textMain,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(70),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: FirestoreStreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              empty: _buildCountsRow(0, 0),
              stream: _allAppsStream,
              builder: (snapshot) {
                int pending = 0;
                int approved = 0;
                for (final doc in snapshot.docs) {
                  final status = doc.data()['status'];
                  if (status == 'Pending') {
                    pending++;
                  } else if (status == 'Approved') {
                    approved++;
                  }
                }
                return _buildCountsRow(pending, approved);
              },
            ),
          ),
        ),
      ),
      body: FirestoreStreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        empty: const Center(
          child: Text(
            'No pending volunteers',
            style: TextStyle(fontSize: 14, color: AppColors.textMuted),
          ),
        ),
        stream: _pendingAppsStream,
        builder: (snapshot) {
          final docs = snapshot.docs;
          return ListView.separated(
            padding: const EdgeInsets.all(24),
            physics: const BouncingScrollPhysics(),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final application = doc.data();
              final rawUserRef = application['userID'];
              final userId = rawUserRef is DocumentReference
                  ? rawUserRef.id
                  : null;
              return _buildPendingCard(
                id: doc.id,
                userId: userId,
                applicantName:
                    (application['applicantName'] as String?)?.trim() ?? '',
                applicantProfileURL:
                    (application['applicantProfileURL'] as String?)?.trim() ??
                    '',
                role: (application['roleApplied'] ?? '').toString(),
                motivation: application['motivationText']?.toString(),
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 16),
          );
        },
      ),
    );
  }

  Widget _buildPendingCard({
    required String id,
    required String? userId,
    required String applicantName,
    required String applicantProfileURL,
    required String role,
    String? motivation,
  }) {
    final isProcessing = _processingAppIds.contains(id);
    final trimmedMotivation = motivation?.trim() ?? '';

    Widget buildUserRow(String name, String? avatarUrl) {
      return Row(
        children: [
          SafeAvatar(
            imageUrl: avatarUrl,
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
                  'Role: $role',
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
      );
    }

    final needsFallback =
        (applicantName.isEmpty || applicantProfileURL.isEmpty) &&
        userId != null &&
        userId.isNotEmpty;
    final initialName = applicantName.isNotEmpty
        ? applicantName
        : 'Unknown User';
    final initialAvatar = applicantProfileURL.isNotEmpty
        ? applicantProfileURL
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gray100),
        boxShadow: softShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: !needsFallback
                    ? buildUserRow(initialName, initialAvatar)
                    : FirestoreStreamBuilder<
                        DocumentSnapshot<Map<String, dynamic>>
                      >(
                        stream: _publicUserStreamFor(userId),
                        empty: buildUserRow(initialName, initialAvatar),
                        errorBuilder: (_) =>
                            buildUserRow(initialName, initialAvatar),
                        builder: (userSnapshot) {
                          final user = userSnapshot.data();
                          final fallbackName =
                              (user?['displayName'] as String?)?.trim() ?? '';
                          final fallbackAvatar =
                              (user?['profileURL'] as String?)?.trim() ?? '';
                          final displayName = applicantName.isNotEmpty
                              ? applicantName
                              : (fallbackName.isNotEmpty
                                    ? fallbackName
                                    : 'Unknown User');
                          final avatarUrl = applicantProfileURL.isNotEmpty
                              ? applicantProfileURL
                              : (fallbackAvatar.isNotEmpty
                                    ? fallbackAvatar
                                    : null);
                          return buildUserRow(displayName, avatarUrl);
                        },
                      ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'New',
                  style: TextStyle(
                    color: AppColors.accent,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (trimmedMotivation.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.appBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  trimmedMotivation,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isProcessing
                      ? null
                      : () => _handleApplicationDecision(id, 'Approved'),
                  icon: isProcessing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      : const Icon(Icons.check, size: 14),
                  label: const Text(
                    'Approve',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    foregroundColor: AppColors.primary,
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isProcessing
                      ? null
                      : () => _handleApplicationDecision(id, 'Rejected'),
                  icon: const Icon(Icons.close, size: 14),
                  label: const Text(
                    'Reject',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.red500.withValues(alpha: 0.1),
                    foregroundColor: AppColors.red500,
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
