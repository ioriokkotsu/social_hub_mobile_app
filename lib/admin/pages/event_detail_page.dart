import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:social_hub/admin/pages/edit_event_page.dart';
import 'package:social_hub/admin/pages/view_donation.dart';
import 'package:social_hub/admin/pages/volunteer_list_page.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class EventDetailPage extends StatefulWidget {
  const EventDetailPage({super.key, required this.eventID});

  final String eventID;

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  late Future<Map<String, dynamic>?> _eventFuture;
  late Future<int> _volunteerCountFuture;

  @override
  void initState() {
    super.initState();
    _loadEvent();
  }

  void _loadEvent() {
    _eventFuture = AuthService().getCollectionData(
      widget.eventID,
      'communityEvents',
    );
    _volunteerCountFuture = FirebaseFirestore.instance
        .collection('communityEvents')
        .doc(widget.eventID)
        .collection('volunteers')
        .get()
        .then((snapshot) => snapshot.docs.length)
        .catchError((_) => 0);
  }

  String _formatDateRange(DateTime? startDate, DateTime? endDate) {
    final format = DateFormat.yMMMd().add_jm();
    if (startDate != null && endDate != null) {
      return '${format.format(startDate)} -- ${format.format(endDate)}';
    }
    if (startDate != null) {
      return format.format(startDate);
    }
    if (endDate != null) {
      return format.format(endDate);
    }
    return 'Date TBD';
  }

  Future<void> _openEditPage() async {
    final updated = await Navigator.push(
      context,
      createSlideRoute(EditEventPage(eventID: widget.eventID)),
    );
    if (updated == true && mounted) {
      setState(() {
        _loadEvent();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FirestoreFutureBuilder<Map<String, dynamic>?>(
      future: _eventFuture,
      loading: const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      empty: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textMuted),
        ),
        body: const Center(
          child: Text(
            'Event not found.',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
      ),
      errorBuilder: (error) => Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textMuted),
        ),
        body: Center(
          child: Text(
            'Error loading event: $error',
            style: const TextStyle(color: AppColors.red500),
          ),
        ),
      ),
      builder: (event) {
        final roles =
            (event?['requiredRoles'] as List<dynamic>?)
                ?.map((role) => role.toString())
                .toList() ??
            [];
        final status = (event?['status'] ?? 'Unknown').toString();
        final category = (event?['eventCategory'] ?? 'No Category').toString();
        final startDate = asDateTime(event?['startDate']);
        final endDate = asDateTime(event?['endDate']);
        final target = asDouble(event?['amountTarget']);
        final raised = asDouble(event?['amountRaised']);

        return Scaffold(
          backgroundColor: AppColors.surface,
          body: Stack(
            children: [
              CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    expandedHeight: 220,
                    pinned: true,
                    backgroundColor: AppColors.surface,
                    iconTheme: const IconThemeData(color: Colors.white),
                    actions: [
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: Colors.black12, blurRadius: 4),
                            ],
                          ),
                          child: const Icon(
                            Icons.edit,
                            color: AppColors.primary,
                            size: 16,
                          ),
                        ),
                        onPressed: _openEditPage,
                      ),
                      const SizedBox(width: 16),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          SafeNetworkImage(
                            imageUrl: eventImageUrl(event),
                            fit: BoxFit.cover,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.8),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 16,
                            left: 16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: switch (status) {
                                  'Active' => AppColors.primary,
                                  'Closing Soon' => AppColors.accent,
                                  _ => AppColors.textMuted,
                                },
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                status.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.menu_book,
                                color: AppColors.primary,
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                category.toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            (event?['eventTitle'] ?? 'No Event Title')
                                .toString(),
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on,
                                color: AppColors.primary,
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  (event?['eventVenue'] ?? 'No Location')
                                      .toString(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.date_range,
                                color: AppColors.primary,
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  _formatDateRange(startDate, endDate),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.appBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.gray100,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'DONATION TARGET',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.textMuted,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'RM ${target.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      LinearProgressIndicator(
                                        value: safeProgress(raised, target),
                                        backgroundColor: Colors.grey[200],
                                        color: AppColors.primary,
                                        minHeight: 6,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'RM ${raised.toStringAsFixed(2)} Raised',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.appBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.gray100,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'VOLUNTEERS',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.textMuted,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      FutureBuilder<int>(
                                        future: _volunteerCountFuture,
                                        builder: (context, snapshot) {
                                          final countText =
                                              snapshot.connectionState ==
                                                      ConnectionState.waiting &&
                                                  !snapshot.hasData
                                              ? '...'
                                              : '${snapshot.data ?? 0}';
                                          return RichText(
                                            text: TextSpan(
                                              style: GoogleFonts.inter(
                                                color: AppColors.textMain,
                                                fontSize: 24,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              children: [
                                                TextSpan(text: countText),
                                                const TextSpan(
                                                  text: '  Approved',
                                                  style: TextStyle(
                                                    color: AppColors.primary,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Event Description',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            (event?['eventDescription'] ??
                                    'No description available.')
                                .toString(),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Required Roles',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final role in roles) _buildRoleTag(role),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: const Border(
                      top: BorderSide(color: AppColors.gray100),
                    ),
                    boxShadow: floatingShadow,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            createSlideRoute(
                              VolunteerListPage(eventID: widget.eventID),
                            ),
                          ),
                          icon: const Icon(Icons.people, size: 20),
                          label: const Text(
                            'View Volunteers',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            createSlideRoute(
                              ViewDonation(eventID: widget.eventID),
                            ),
                          ),
                          icon: const Icon(Icons.money, size: 20),
                          label: const Text(
                            'View Donators',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.surface,
                            foregroundColor: AppColors.textMain,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: AppColors.gray100),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoleTag(String title) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
