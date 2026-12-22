import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:social_hub/pages/view_joined_project.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/services/stream_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class VolunteerDashboardPage extends StatefulWidget {
  const VolunteerDashboardPage({super.key});

  @override
  State<VolunteerDashboardPage> createState() => _VolunteerDashboardPageState();
}

class _VolunteerDashboardPageState extends State<VolunteerDashboardPage> {
  bool _isTasksTab = true;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _logsStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _joinedAppsStream;
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>>
  _eventCache = {};

  @override
  void initState() {
    super.initState();
    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      final firestore = FirebaseFirestore.instance;
      final userRef = firestore.collection('users').doc(currentUser.uid);
      _logsStream = firestore
          .collection('volunteerLogs')
          .where('userID', isEqualTo: userRef)
          .orderBy('submittedAt', descending: true)
          .snapshots();
      _joinedAppsStream = firestore
          .collection('volunteerApplication')
          .where('userID', isEqualTo: userRef)
          .where('status', isEqualTo: 'Approved')
          .snapshots();
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _getEventFuture(
    DocumentReference ref,
  ) {
    return _eventCache.putIfAbsent(
      ref.path,
      () => FirebaseFirestore.instance.doc(ref.path).get(),
    );
  }

  int _sumApprovedHours(QuerySnapshot<Map<String, dynamic>>? snapshot) {
    if (snapshot == null) return 0;
    var total = 0;
    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (data['status'] == 'Approved') {
        total += asInt(data['hoursClaimed']);
      }
    }
    return total;
  }

  int _sumApprovedHoursForEvent(
    QuerySnapshot<Map<String, dynamic>>? snapshot,
    String eventPath,
  ) {
    if (snapshot == null) return 0;
    var total = 0;
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final eventRef = data['eventID'];
      if (data['status'] == 'Approved' &&
          eventRef is DocumentReference &&
          eventRef.path == eventPath) {
        total += asInt(data['hoursClaimed']);
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    if (_logsStream == null) {
      return _buildScaffold(logsSnapshot: null, isSignedOut: true);
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _logsStream,
      builder: (context, logsSnapshot) {
        return _buildScaffold(logsSnapshot: logsSnapshot, isSignedOut: false);
      },
    );
  }

  Widget _buildScaffold({
    required AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>>? logsSnapshot,
    required bool isSignedOut,
  }) {
    final isLoadingHours =
        !isSignedOut &&
        logsSnapshot?.connectionState == ConnectionState.waiting;
    final totalHours = _sumApprovedHours(logsSnapshot?.data);

    return Scaffold(
      backgroundColor: AppColors.appBg,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textMuted),
        title: Text(
          'My Volunteer Dash',
          style: GoogleFonts.poppins(
            color: AppColors.textMain,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            alignment: Alignment.centerLeft,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  if (isLoadingHours)
                    Shimmer.fromColors(
                      baseColor: Colors.grey.shade300,
                      highlightColor: Colors.grey.shade100,
                      child: Container(
                        width: 92.1,
                        height: 31,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    )
                  else
                    _buildBadgePreview(
                      Icons.schedule,
                      '$totalHours Hours',
                      AppColors.primary,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.grey[200]?.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                children: [
                  AnimatedAlign(
                    alignment: _isTasksTab
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutQuart,
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _isTasksTab = true),
                          behavior: HitTestBehavior.opaque,
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 200),
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _isTasksTab
                                    ? AppColors.textMain
                                    : AppColors.textMuted,
                              ),
                              child: const Text('Tasks'),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _isTasksTab = false),
                          behavior: HitTestBehavior.opaque,
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 200),
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: !_isTasksTab
                                    ? AppColors.textMain
                                    : AppColors.textMuted,
                              ),
                              child: const Text('Projects'),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _isTasksTab
                  ? _buildTasksSection(
                      logsSnapshot: logsSnapshot,
                      isSignedOut: isSignedOut,
                    )
                  : _buildProjectsSection(
                      logsSnapshot: logsSnapshot?.data,
                      isSignedOut: isSignedOut,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgePreview(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTasksSection({
    required AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>>? logsSnapshot,
    required bool isSignedOut,
  }) {
    return ListView(
      key: const ValueKey('tasks'),
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        Text(
          'Recent Activity',
          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (isSignedOut || logsSnapshot == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20.0),
            child: Center(
              child: Text(
                'Please sign in to view your volunteer activity.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            ),
          )
        else if (logsSnapshot.connectionState == ConnectionState.waiting)
          Shimmer.fromColors(
            baseColor: Colors.grey.shade300,
            highlightColor: Colors.grey.shade100,
            child: Container(
              width: double.infinity,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          )
        else if (logsSnapshot.hasError)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20.0),
            child: Center(
              child: Text(
                'Error: ${logsSnapshot.error}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            ),
          )
        else if ((logsSnapshot.data?.docs ?? []).isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20.0),
            child: Center(
              child: Text(
                'You have not created any logs yet.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            ),
          )
        else
          ListView.builder(
            itemCount: logsSnapshot.data!.docs.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemBuilder: (context, index) {
              final log = logsSnapshot.data!.docs[index].data();
              return Column(
                children: [
                  _buildActivityItem(
                    eventRef: log['eventID'] as DocumentReference?,
                    taskCompleted: log['taskCompleted']?.toString() ?? '',
                    status: log['status']?.toString() ?? 'Unknown',
                    hours: asInt(log['hoursClaimed']),
                  ),
                  const SizedBox(height: 16),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _buildActivityItem({
    required DocumentReference? eventRef,
    required String status,
    required int hours,
    required String taskCompleted,
  }) {
    final Color statusColor = status == 'Approved'
        ? AppColors.primary
        : status == 'Pending'
        ? AppColors.accent
        : Colors.red;
    final Color iconColor = statusColor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: softShadow,
        border: Border(left: BorderSide(color: iconColor, width: 4)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Builder(
              builder: (context) {
                switch (status) {
                  case 'Approved':
                    return Icon(Icons.check_circle, color: iconColor, size: 20);
                  case 'Pending':
                    return Icon(Icons.schedule, color: iconColor, size: 20);
                  case 'Rejected':
                    return Icon(Icons.cancel, color: iconColor, size: 20);
                  default:
                    return const Icon(
                      Icons.help,
                      color: AppColors.textMuted,
                      size: 20,
                    );
                }
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eventRef == null)
                  const Text(
                    'Unknown Event',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  )
                else
                  FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    width: 220,
                    height: 20,
                    future: _getEventFuture(eventRef),
                    empty: const Text(
                      'Unknown Event',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    builder: (event) {
                      final eventData = event.data();
                      return Text(
                        eventData?['eventTitle']?.toString() ?? 'Unknown Event',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      );
                    },
                  ),
                Text(
                  taskCompleted,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                RichText(
                  text: TextSpan(
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                    children: [
                      TextSpan(text: '$hours Hours  •  '),
                      TextSpan(
                        text: status,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectsSection({
    required QuerySnapshot<Map<String, dynamic>>? logsSnapshot,
    required bool isSignedOut,
  }) {
    return ListView(
      key: const ValueKey('projects'),
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        Text(
          'Joined Projects',
          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (isSignedOut || _joinedAppsStream == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20.0),
            child: Center(
              child: Text(
                'Please sign in to view your joined projects.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            ),
          )
        else
          FirestoreStreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            width: 363.4,
            height: 80,
            empty: const Padding(
              padding: EdgeInsets.symmetric(vertical: 20.0),
              child: Center(
                child: Text(
                  'You have not joined any projects yet.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                ),
              ),
            ),
            stream: _joinedAppsStream!,
            builder: (appsSnapshot) {
              final seenPaths = <String>{};
              final uniqueEventRefs = <DocumentReference>[];
              for (final doc in appsSnapshot.docs) {
                final eventRef = doc.data()['eventID'];
                if (eventRef is DocumentReference &&
                    seenPaths.add(eventRef.path)) {
                  uniqueEventRefs.add(eventRef);
                }
              }

              if (uniqueEventRefs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20.0),
                  child: Center(
                    child: Text(
                      'You have not joined any projects yet.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 14,
                      ),
                    ),
                  ),
                );
              }

              return Column(
                spacing: 16,
                children: uniqueEventRefs.map((eventRef) {
                  final eventHours = _sumApprovedHoursForEvent(
                    logsSnapshot,
                    eventRef.path,
                  );
                  return FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    width: double.infinity,
                    height: 80,
                    future: _getEventFuture(eventRef),
                    empty: const SizedBox.shrink(),
                    builder: (eventDoc) {
                      final eventData = eventDoc.data();
                      if (eventData == null) return const SizedBox.shrink();
                      return _buildJoinedProjectCard(
                        eventTitle:
                            eventData['eventTitle']?.toString() ??
                            'Untitled Event',
                        totalLogHours: '$eventHours',
                        eventImageURL: eventImageUrl(eventData),
                        status: eventData['status']?.toString() ?? 'Unknown',
                        eventID: eventDoc.id,
                      );
                    },
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }

  Widget _buildJoinedProjectCard({
    required String eventTitle,
    required String totalLogHours,
    required String? eventImageURL,
    required String status,
    required String eventID,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          createSlideRoute(
            ViewJoinedProjectPage(
              eventTitle: eventTitle,
              totalLogHours: totalLogHours,
              eventID: eventID,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: softShadow,
        ),
        child: Row(
          children: [
            SafeNetworkImage(
              imageUrl: eventImageURL,
              width: 48,
              height: 48,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eventTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: status == 'Active'
                              ? Colors.green
                              : Colors.grey,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$status • $totalLogHours hrs logged',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
