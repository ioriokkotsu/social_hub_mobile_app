import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/admin/admin_ops.dart';
import 'package:social_hub/admin/pages/create_event_page.dart';
import 'package:social_hub/admin/pages/event_detail_page.dart';
import 'package:social_hub/admin/pages/pending_volunteer_page.dart';
import 'package:social_hub/admin/pages/volunteer_list_page.dart';
import 'package:social_hub/auth/role_selection_page.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/services/stream_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  int _mainTabIndex = 0;
  int _reqTabIndex = 0;

  String? _ngoUid;
  DocumentReference<Map<String, dynamic>>? _ngoRef;
  late final Future<Map<String, dynamic>?> _ngoFuture;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _eventsStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _pendingLogsStream;
  final Map<String, Stream<QuerySnapshot<Map<String, dynamic>>>> _appStreams =
      {};
  final Map<String, Stream<QuerySnapshot<Map<String, dynamic>>>>
      _volunteerStreams = {};
  String _totalVolsCacheKey = '';
  Future<int>? _totalVolsFuture;
  final Set<String> _processingLogIds = <String>{};

  @override
  void initState() {
    super.initState();
    _ngoUid = AuthService().currentUser?.uid;
    final uid = _ngoUid;
    if (uid != null && uid.isNotEmpty) {
      _ngoRef = FirebaseFirestore.instance.collection('ngo').doc(uid);
      _ngoFuture = AuthService().getCollectionData(uid, 'ngo');
      _eventsStream = FirebaseFirestore.instance
          .collection('communityEvents')
          .where('organizedBy', isEqualTo: _ngoRef)
          .snapshots();
      _pendingLogsStream = FirebaseFirestore.instance
          .collection('volunteerLogs')
          .where('ngoID', isEqualTo: _ngoRef)
          .where('status', isEqualTo: 'Pending')
          .snapshots();
    } else {
      _ngoFuture = Future.value(null);
      _eventsStream = const Stream.empty();
      _pendingLogsStream = const Stream.empty();
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _applicationStreamFor(
    String eventID,
  ) {
    return _appStreams.putIfAbsent(eventID, () {
      final eventRef = FirebaseFirestore.instance
          .collection('communityEvents')
          .doc(eventID);
      return FirebaseFirestore.instance
          .collection('volunteerApplication')
          .where('ngoID', isEqualTo: _ngoRef)
          .where('eventID', isEqualTo: eventRef)
          .snapshots();
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _volunteerStreamFor(
    String eventID,
  ) {
    return _volunteerStreams.putIfAbsent(
      eventID,
      () => FirebaseFirestore.instance
          .collection('communityEvents')
          .doc(eventID)
          .collection('volunteers')
          .snapshots(),
    );
  }

  Future<int> _getTotalVolunteersFuture(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final ids = docs.map((d) => d.id).toList()..sort();
    final key = ids.join(',');
    if (_totalVolsFuture != null && _totalVolsCacheKey == key) {
      return _totalVolsFuture!;
    }
    _totalVolsCacheKey = key;
    if (ids.isEmpty) {
      _totalVolsFuture = Future.value(0);
      return _totalVolsFuture!;
    }
    final firestore = FirebaseFirestore.instance;
    _totalVolsFuture = Future.wait(
      ids.map(
        (id) => firestore
            .collection('communityEvents')
            .doc(id)
            .collection('volunteers')
            .get()
            .then((snap) => snap.docs.length)
            .catchError((_) => 0),
      ),
    ).then((counts) => counts.fold<int>(0, (acc, n) => acc + n));
    return _totalVolsFuture!;
  }

  void _invalidateTotalVolunteers() {
    _totalVolsCacheKey = '';
    _totalVolsFuture = null;
  }

  Future<void> _handleExit() async {
    try {
      await AuthService().signOut();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        createSlideRoute(const RoleSelectionPage()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to sign out: $e')));
    }
  }

  Future<void> _handleLogDecision(String logID, String status) async {
    if (_processingLogIds.contains(logID)) return;
    setState(() => _processingLogIds.add(logID));
    try {
      await updateStatusLogHours(logID, status);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'Approved'
                ? 'Volunteer hours approved.'
                : 'Volunteer hours rejected.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update log: $e')));
    } finally {
      if (mounted) {
        setState(() => _processingLogIds.remove(logID));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSession = _ngoUid != null && _ngoUid!.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.appBg,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            decoration: const BoxDecoration(
              color: AppColors.textMain,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ADMIN HUB',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FirestoreFutureBuilder<Map<String, dynamic>?>(
                            width: 140.7,
                            height: 29,
                            future: _ngoFuture,
                            empty: Text(
                              'Admin',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            builder: (ngo) {
                              return Text(
                                ngoDisplayName(ngo, 'Admin'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: _handleExit,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.logout, color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Exit',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      _buildMainTab(0, 'Overview'),
                      _buildMainTab(1, 'Manage'),
                      _buildMainTab(2, 'Requests'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: !hasSession
                ? const Center(
                    child: Text(
                      'Please sign in to access the admin dashboard.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  )
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _eventsStream,
                    builder: (context, snapshot) {
                      final events = snapshot.data?.docs ?? const [];
                      final isLoading =
                          snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData;
                      final error = snapshot.error;

                      return AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _buildTabContent(
                          events: events,
                          isLoading: isLoading,
                          error: error,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainTab(int index, String title) {
    final isActive = _mainTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _mainTabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isActive ? softShadow : [],
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              fontSize: 14,
              color: isActive
                  ? AppColors.textMain
                  : Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent({
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> events,
    required bool isLoading,
    required Object? error,
  }) {
    switch (_mainTabIndex) {
      case 0:
        return _buildOverviewTab(events, isLoading, error);
      case 1:
        return _buildManageTab(events, isLoading, error);
      case 2:
        return _buildRequestsTab(events, isLoading, error);
      default:
        return const SizedBox();
    }
  }

  Widget _buildOverviewTab(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    bool isLoading,
    Object? error,
  ) {
    double totalRaised = 0;
    for (final doc in docs) {
      final data = doc.data();
      totalRaised += asDouble(data['amountRaised']);
    }

    return ListView(
      key: const ValueKey('overview'),
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: softShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Raised',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isLoading ? '...' : 'RM${totalRaised.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: softShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Active Vols',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (isLoading)
                      Text(
                        '...',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMain,
                        ),
                      )
                    else
                      FutureBuilder<int>(
                        future: _getTotalVolunteersFuture(docs),
                        builder: (context, snapshot) {
                          final totalText =
                              snapshot.connectionState ==
                                      ConnectionState.waiting &&
                                  !snapshot.hasData
                              ? '...'
                              : '${snapshot.data ?? 0}';
                          return Text(
                            totalText,
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textMain,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Event Impact Summary',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (error != null)
          Text(
            'Error loading events: $error',
            style: const TextStyle(color: AppColors.red500, fontSize: 12),
          )
        else if (isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (docs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No events created yet.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final event = docs[index].data();
              return _buildImpactSummaryCard(
                (event['eventTitle'] ?? '').toString(),
                (event['status'] ?? '').toString(),
                asDouble(event['amountRaised']),
                asDouble(event['amountTarget']),
                asInt(event['targetVolunteers']),
                docs[index].id,
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 12),
          ),
      ],
    );
  }

  Widget _buildImpactSummaryCard(
    String title,
    String status,
    double raised,
    double target,
    int targetVols,
    String eventID,
  ) {
    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          createSlideRoute(EventDetailPage(eventID: eventID)),
        );
        if (mounted) {
          setState(_invalidateTotalVolunteers);
        }
      },
      child: Container(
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: switch (status) {
                      'Active' => Colors.green.withValues(alpha: 0.1),
                      'Closing Soon' => AppColors.accent.withValues(alpha: 0.1),
                      _ => AppColors.textMuted.withValues(alpha: 0.1),
                    },
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: switch (status) {
                        'Active' => Colors.green,
                        'Closing Soon' => AppColors.accent,
                        _ => AppColors.textMuted,
                      },
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Donations Raised',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                      RichText(
                        text: TextSpan(
                          style: GoogleFonts.inter(
                            color: AppColors.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          children: [
                            TextSpan(text: 'RM${raised.toStringAsFixed(2)}'),
                            TextSpan(
                              text: ' / RM${target.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: safeProgress(raised, target),
                        backgroundColor: AppColors.gray100,
                        color: AppColors.primary,
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: AppColors.gray100,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Volunteers Joined',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _volunteerStreamFor(eventID),
                        builder: (context, snapshot) {
                          final vols = snapshot.data?.docs.length ?? 0;
                          final isWaiting =
                              snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              !snapshot.hasData;
                          final countLabel = isWaiting
                              ? '...'
                              : (targetVols > 0
                                    ? '$vols / $targetVols'
                                    : '$vols');
                          return RichText(
                            text: TextSpan(
                              style: GoogleFonts.inter(
                                color: AppColors.textMain,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                              children: [
                                TextSpan(
                                  text: countLabel,
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 18,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManageTab(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    bool isLoading,
    Object? error,
  ) {
    final activeDocs = docs.where((doc) {
      final status = (doc.data()['status'] ?? '').toString();
      return status == 'Active' || status == 'Closing Soon';
    }).toList();

    final draftDocs = docs.where((doc) {
      final status = (doc.data()['status'] ?? '').toString();
      return status == 'Draft';
    }).toList();

    final pastDocs = docs.where((doc) {
      final status = (doc.data()['status'] ?? '').toString();
      return status == 'Past' || status == 'Completed' || status == 'Closed';
    }).toList();

    return ListView(
      key: const ValueKey('manage'),
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Active Events',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                createSlideRoute(const CreateEventPage()),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '+ Create Event',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (error != null)
          Text(
            'Error loading events: $error',
            style: const TextStyle(color: AppColors.red500, fontSize: 12),
          )
        else if (isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (activeDocs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No active events.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: activeDocs.length,
            itemBuilder: (context, index) {
              final event = activeDocs[index].data();
              return _buildManageEventCard(
                (event['eventTitle'] ?? '').toString(),
                (event['status'] ?? '').toString(),
                Icons.calendar_today,
                eventID: activeDocs[index].id,
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 12),
          ),
        if (!isLoading && error == null && draftDocs.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Drafts',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: draftDocs.length,
            itemBuilder: (context, index) {
              final event = draftDocs[index].data();
              return _buildManageEventCard(
                (event['eventTitle'] ?? '').toString(),
                (event['status'] ?? 'Draft').toString(),
                Icons.edit_note,
                isPast: true,
                eventID: draftDocs[index].id,
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 12),
          ),
        ],
        const SizedBox(height: 24),
        Text(
          'Past Events',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (!isLoading && error == null && pastDocs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No past events.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          )
        else if (!isLoading && error == null)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: pastDocs.length,
            itemBuilder: (context, index) {
              final event = pastDocs[index].data();
              return _buildManageEventCard(
                (event['eventTitle'] ?? '').toString(),
                (event['status'] ?? '').toString(),
                Icons.event_available,
                isPast: true,
                eventID: pastDocs[index].id,
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 12),
          ),
        const SizedBox(height: 24),
        Text(
          'Volunteer Roster',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (!isLoading && error == null && docs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No events available.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          )
        else if (!isLoading && error == null)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final event = docs[index].data();
              return _buildVolunteerRosterGroup(
                (event['eventTitle'] ?? '').toString(),
                eventID: docs[index].id,
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 12),
          ),
      ],
    );
  }

  Widget _buildManageEventCard(
    String title,
    String sub,
    IconData icon, {
    bool isPast = false,
    required String eventID,
  }) {
    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          createSlideRoute(EventDetailPage(eventID: eventID)),
        );
        if (mounted) {
          setState(_invalidateTotalVolunteers);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPast
                ? AppColors.gray100
                : AppColors.primary.withValues(alpha: 0.3),
          ),
          boxShadow: softShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isPast
                    ? AppColors.gray100
                    : AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: isPast ? Colors.grey : AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildVolunteerRosterGroup(
    String project, {
    required String eventID,
  }) {
    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          createSlideRoute(VolunteerListPage(eventID: eventID)),
        );
        if (mounted) {
          setState(_invalidateTotalVolunteers);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gray100),
          boxShadow: softShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.people, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _volunteerStreamFor(eventID),
                    builder: (context, snapshot) {
                      final isWaiting =
                          snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData;
                      final vols = snapshot.data?.docs.length ?? 0;
                      return Text(
                        isWaiting
                            ? '... Active Volunteers'
                            : '$vols Active Volunteers',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestsTab(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> events,
    bool isLoading,
    Object? error,
  ) {
    return Column(
      key: const ValueKey('requests'),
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
                  alignment: _reqTabIndex == 0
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
                        onTap: () => setState(() => _reqTabIndex = 0),
                        behavior: HitTestBehavior.opaque,
                        child: Center(
                          child: Text(
                            'Applications',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _reqTabIndex == 0
                                  ? AppColors.textMain
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _reqTabIndex = 1),
                        behavior: HitTestBehavior.opaque,
                        child: Center(
                          child: Text(
                            'Pending Hours',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _reqTabIndex == 1
                                  ? AppColors.textMain
                                  : AppColors.textMuted,
                            ),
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
            child: _reqTabIndex == 0
                ? _buildApplicationsSubTab(events, isLoading, error)
                : _buildPendingHoursSubTab(),
          ),
        ),
      ],
    );
  }

  Widget _buildApplicationsSubTab(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    bool isLoading,
    Object? error,
  ) {
    return ListView(
      key: const ValueKey('apps'),
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        Text(
          'Pending Applications by Event',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (error != null)
          Text(
            'Error loading events: $error',
            style: const TextStyle(color: AppColors.red500, fontSize: 12),
          )
        else if (isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (docs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No events yet.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final event = docs[index].data();
              return _buildRequestGroup(
                (event['eventTitle'] ?? '').toString(),
                docs[index].id,
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 12),
          ),
      ],
    );
  }

  Widget _buildRequestGroup(String title, String eventID) {
    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          createSlideRoute(
            PendingVolunteersPage(eventID: eventID, title: title),
          ),
        );
        if (mounted) {
          setState(_invalidateTotalVolunteers);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: const Border(
            left: BorderSide(color: AppColors.primary, width: 4),
          ),
          boxShadow: softShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMain,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FirestoreStreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    empty: const Row(
                      children: [
                        Text(
                          '0 Pending',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          '0 Approved',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    stream: _applicationStreamFor(eventID),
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
                      return Row(
                        children: [
                          Text(
                            '$pending Pending',
                            style: TextStyle(
                              color: pending > 0
                                  ? AppColors.accent
                                  : AppColors.textMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '$approved Approved',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMain),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingHoursSubTab() {
    return ListView(
      key: const ValueKey('hours'),
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        Text(
          'Logs Awaiting Approval',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        FirestoreStreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          empty: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 50),
                Icon(
                  Icons.access_time,
                  size: 48,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 12),
                Text(
                  'No pending logs',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textMuted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          stream: _pendingLogsStream,
          builder: (logs) {
            final docs = logs.docs;
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final doc = docs[index];
                final log = doc.data();
                final rawEventRef = log['eventID'];
                final rawUserRef = log['userID'];
                return _PendingLogRequestCard(
                  key: ValueKey(doc.id),
                  logID: doc.id,
                  eventRef: rawEventRef is DocumentReference
                      ? rawEventRef
                      : null,
                  userId: rawUserRef is DocumentReference ? rawUserRef.id : null,
                  userName: (log['userName'] as String?)?.trim() ?? '',
                  userAvatar: (log['userAvatar'] as String?)?.trim() ?? '',
                  taskCompleted: (log['taskCompleted'] ?? '').toString(),
                  hoursClaimed: asInt(log['hoursClaimed']),
                  isProcessing: _processingLogIds.contains(doc.id),
                  onApprove: () => _handleLogDecision(doc.id, 'Approved'),
                  onReject: () => _handleLogDecision(doc.id, 'Rejected'),
                );
              },
              separatorBuilder: (context, index) => const SizedBox(height: 12),
            );
          },
        ),
      ],
    );
  }
}

class _PendingLogRequestCard extends StatefulWidget {
  const _PendingLogRequestCard({
    super.key,
    required this.logID,
    required this.eventRef,
    required this.userId,
    required this.userName,
    required this.userAvatar,
    required this.taskCompleted,
    required this.hoursClaimed,
    required this.isProcessing,
    required this.onApprove,
    required this.onReject,
  });

  final String logID;
  final DocumentReference? eventRef;
  final String? userId;
  final String userName;
  final String userAvatar;
  final String taskCompleted;
  final int hoursClaimed;
  final bool isProcessing;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  State<_PendingLogRequestCard> createState() => _PendingLogRequestCardState();
}

class _PendingLogRequestCardState extends State<_PendingLogRequestCard> {
  Future<DocumentSnapshot<Map<String, dynamic>>>? _publicUserFuture;
  Future<DocumentSnapshot>? _eventFuture;

  bool get _needsPublicFallback =>
      (widget.userName.isEmpty || widget.userAvatar.isEmpty) &&
      widget.userId != null &&
      widget.userId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadPublicUserIfNeeded();
    _eventFuture = widget.eventRef?.get();
  }

  void _loadPublicUserIfNeeded() {
    if (_needsPublicFallback) {
      _publicUserFuture = FirebaseFirestore.instance
          .collection('users_public')
          .doc(widget.userId)
          .get();
    } else {
      _publicUserFuture = null;
    }
  }

  @override
  void didUpdateWidget(covariant _PendingLogRequestCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.userName != widget.userName ||
        oldWidget.userAvatar != widget.userAvatar) {
      _loadPublicUserIfNeeded();
    }
    if (oldWidget.eventRef?.path != widget.eventRef?.path) {
      _eventFuture = widget.eventRef?.get();
    }
  }

  Widget _buildHeaderRow({
    required String name,
    required String? avatarUrl,
    required bool isLoadingName,
  }) {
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
                isLoadingName ? 'Loading...' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              _buildEventTitle(),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final initialName = widget.userName.isNotEmpty
        ? widget.userName
        : 'Unknown User';
    final initialAvatar = widget.userAvatar.isNotEmpty
        ? widget.userAvatar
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: _publicUserFuture == null
                    ? _buildHeaderRow(
                        name: initialName,
                        avatarUrl: initialAvatar,
                        isLoadingName: false,
                      )
                    : FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        future: _publicUserFuture,
                        builder: (context, snapshot) {
                          final doc = snapshot.data;
                          final userData = doc != null && doc.exists
                              ? doc.data()
                              : null;
                          final fallbackName =
                              (userData?['displayName'] as String?)?.trim() ??
                              '';
                          final fallbackAvatar =
                              (userData?['profileURL'] as String?)?.trim() ??
                              '';
                          final name = widget.userName.isNotEmpty
                              ? widget.userName
                              : (fallbackName.isNotEmpty
                                    ? fallbackName
                                    : 'Unknown User');
                          final avatarUrl = widget.userAvatar.isNotEmpty
                              ? widget.userAvatar
                              : (fallbackAvatar.isNotEmpty
                                    ? fallbackAvatar
                                    : null);
                          final isLoadingName =
                              widget.userName.isEmpty &&
                              snapshot.connectionState ==
                                  ConnectionState.waiting;
                          return _buildHeaderRow(
                            name: name,
                            avatarUrl: avatarUrl,
                            isLoadingName: isLoadingName,
                          );
                        },
                      ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${widget.hoursClaimed} Hrs',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.appBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TASKS COMPLETED',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '" ${widget.taskCompleted} "',
                  style: const TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: widget.isProcessing ? null : widget.onApprove,
                  icon: widget.isProcessing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check, size: 16),
                  label: const Text(
                    'Approve',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: widget.isProcessing ? null : widget.onReject,
                  icon: const Icon(Icons.close, size: 16),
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

  Widget _buildEventTitle() {
    if (_eventFuture == null) {
      return const Text(
        'Event Title',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, color: AppColors.textMuted),
      );
    }

    return FutureBuilder<DocumentSnapshot>(
      future: _eventFuture,
      builder: (context, snapshot) {
        final doc = snapshot.data;
        final rawData = doc != null && doc.exists ? doc.data() : null;
        final eventData = rawData is Map<String, dynamic>
            ? rawData
            : (rawData is Map ? Map<String, dynamic>.from(rawData) : null);
        final title =
            (eventData?['eventTitle'] as String?)?.trim().isNotEmpty == true
            ? (eventData!['eventTitle'] as String).trim()
            : 'Event Title';
        return Text(
          snapshot.connectionState == ConnectionState.waiting
              ? 'Loading...'
              : title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
        );
      },
    );
  }
}
