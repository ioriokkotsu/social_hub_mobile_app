import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:social_hub/pages/log_hours_page.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class ViewJoinedProjectPage extends StatefulWidget {
  const ViewJoinedProjectPage({
    super.key,
    required this.eventTitle,
    required this.totalLogHours,
    required this.eventID,
  });

  final String eventTitle;
  final String totalLogHours;
  final String eventID;

  @override
  State<ViewJoinedProjectPage> createState() => _ViewJoinedProjectPageState();
}

class _ViewJoinedProjectPageState extends State<ViewJoinedProjectPage> {
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _eventFuture;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _approvedLogsStream;

  @override
  void initState() {
    super.initState();
    final firestore = FirebaseFirestore.instance;
    final eventRef = firestore.collection('communityEvents').doc(widget.eventID);
    _eventFuture = eventRef.get();

    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      final userRef = firestore.collection('users').doc(currentUser.uid);
      _approvedLogsStream = firestore
          .collection('volunteerLogs')
          .where('userID', isEqualTo: userRef)
          .where('eventID', isEqualTo: eventRef)
          .where('status', isEqualTo: 'Approved')
          .snapshots();
    }
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required Widget value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gray100),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 24),
          const SizedBox(height: 8),
          value,
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHoursText(int logHours) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: logHours.toString(),
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textMain,
            ),
          ),
          const TextSpan(
            text: ' hrs',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildCountText(int taskCount) {
    return Text(
      taskCount.toString(),
      style: const TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: AppColors.textMain,
      ),
    );
  }

  Widget _buildStatShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: Container(
        width: 48,
        height: 28,
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBg,
      body: Column(
        children: [
          SizedBox(
            height: 200,
            child: Stack(
              children: [
                Positioned.fill(
                  child:
                      FirestoreFutureBuilder<
                        DocumentSnapshot<Map<String, dynamic>>
                      >(
                        future: _eventFuture,
                        empty: const SafeNetworkImage(
                          imageUrl: null,
                          width: double.infinity,
                          height: double.infinity,
                        ),
                        builder: (event) {
                          final eventData = event.data();
                          return SafeNetworkImage(
                            imageUrl: eventImageUrl(eventData),
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                          );
                        },
                      ),
                ),
                Container(color: Colors.black.withValues(alpha: 0.4)),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.2),
                            border: Border.all(
                              color: Colors.green.withValues(alpha: 0.5),
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Colors.greenAccent[400],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Active Volunteer',
                                style: TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              transform: Matrix4.translationValues(0.0, -24.0, 0.0),
              decoration: const BoxDecoration(
                color: AppColors.appBg,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                physics: const BouncingScrollPhysics(),
                children: [
                  Text(
                    widget.eventTitle,
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Your Impact Here',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_approvedLogsStream == null)
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            icon: Icons.schedule,
                            iconColor: AppColors.primary,
                            value: _buildHoursText(0),
                            label: 'LOGGED TIME',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            icon: Icons.check_box_outlined,
                            iconColor: AppColors.accent,
                            value: _buildCountText(0),
                            label: 'TASKS DONE',
                          ),
                        ),
                      ],
                    )
                  else
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _approvedLogsStream,
                      builder: (context, snapshot) {
                        final isLoading =
                            snapshot.connectionState == ConnectionState.waiting;
                        final docs = snapshot.data?.docs ?? [];
                        var totalHours = 0;
                        for (final doc in docs) {
                          totalHours += asInt(doc.data()['hoursClaimed']);
                        }
                        return Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                icon: Icons.schedule,
                                iconColor: AppColors.primary,
                                value: isLoading
                                    ? _buildStatShimmer()
                                    : _buildHoursText(totalHours),
                                label: 'LOGGED TIME',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                icon: Icons.check_box_outlined,
                                iconColor: AppColors.accent,
                                value: isLoading
                                    ? _buildStatShimmer()
                                    : _buildCountText(docs.length),
                                label: 'TASKS DONE',
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              createSlideRoute(
                                LogHoursPage(
                                  eventID: widget.eventID,
                                  eventTitle: widget.eventTitle,
                                  isFromEventDetails: true,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: const Text(
                            'Log New Hours',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
