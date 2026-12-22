import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class _DonationTotals {
  final double successful;
  final double pending;

  const _DonationTotals({required this.successful, required this.pending});
}

class ViewDonation extends StatefulWidget {
  const ViewDonation({super.key, required this.eventID});

  final String eventID;

  @override
  State<ViewDonation> createState() => _ViewDonationState();
}

class _ViewDonationState extends State<ViewDonation> {
  final formatter = NumberFormat.currency(
    locale: 'en_MY',
    symbol: 'RM',
    decimalDigits: 2,
  );

  late final Future<DocumentSnapshot<Map<String, dynamic>>> _eventFuture;
  late final Future<QuerySnapshot<Map<String, dynamic>>?> _donationsFuture;
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>>
      _publicUserFutures = {};

  @override
  void initState() {
    super.initState();
    final firestore = FirebaseFirestore.instance;
    final eventRef = firestore.collection('communityEvents').doc(widget.eventID);
    _eventFuture = eventRef.get();

    final uid = AuthService().currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      final ngoRef = firestore.collection('ngo').doc(uid);
      _donationsFuture = firestore
          .collection('donations')
          .where('ngoID', isEqualTo: ngoRef)
          .where('eventID', isEqualTo: eventRef)
          .orderBy('createdAt', descending: true)
          .get();
    } else {
      _donationsFuture = Future.value(null);
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _publicUserFutureFor(
    String userId,
  ) {
    return _publicUserFutures.putIfAbsent(
      userId,
      () => FirebaseFirestore.instance
          .collection('users_public')
          .doc(userId)
          .get(),
    );
  }

  _DonationTotals _calculateTotals(
    QuerySnapshot<Map<String, dynamic>>? snapshot,
  ) {
    if (snapshot == null) {
      return const _DonationTotals(successful: 0.0, pending: 0.0);
    }
    double successful = 0.0;
    double pending = 0.0;
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final status = (data['status'] ?? '').toString().trim();
      final amount = asDouble(data['amount']);
      if (status == 'Successful') {
        successful += amount;
      } else if (status == 'Pending') {
        pending += amount;
      }
    }
    return _DonationTotals(successful: successful, pending: pending);
  }

  Widget _buildStatusChip(String rawStatus) {
    final status = rawStatus.trim().isEmpty ? 'Pending' : rawStatus.trim();
    final Color color = switch (status) {
      'Successful' => Colors.green,
      'Pending' => AppColors.accent,
      'Failed' => AppColors.red500,
      _ => AppColors.textMuted,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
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
        centerTitle: true,
        title: FirestoreFutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: _eventFuture,
          empty: Text(
            'Unknown Event',
            style: GoogleFonts.poppins(
              color: AppColors.textMain,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          builder: (event) {
            final title = event.exists
                ? (event.data()?['eventTitle'] ?? 'Unknown Event').toString()
                : 'Unknown Event';
            return Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                color: AppColors.textMain,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            );
          },
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(124),
          child: Container(
            padding: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
              boxShadow: softShadow,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  const Text(
                    'Total Donated',
                    style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 4),
                  FirestoreFutureBuilder<
                    QuerySnapshot<Map<String, dynamic>>?
                  >(
                    future: _donationsFuture,
                    width: 140,
                    height: 36,
                    empty: Text(
                      formatter.format(0),
                      style: GoogleFonts.poppins(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    errorBuilder: (_) => Text(
                      formatter.format(0),
                      style: GoogleFonts.poppins(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    builder: (donations) {
                      final totals = _calculateTotals(donations);
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatter.format(totals.successful),
                            style: GoogleFonts.poppins(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          if (totals.pending > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Pending pledges: ${formatter.format(totals.pending)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      color: AppColors.textMain,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'Donations & Pledges',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      color: AppColors.textMain,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FirestoreFutureBuilder<QuerySnapshot<Map<String, dynamic>>?>(
              empty: const Center(
                child: Text(
                  'No donations made yet.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                ),
              ),
              loading: const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              future: _donationsFuture,
              builder: (donation) {
                if (donation == null || donation.size == 0) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20.0),
                    child: Center(
                      child: Text(
                        'This event has no donations yet.',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(24),
                  physics: const BouncingScrollPhysics(),
                  itemCount: donation.size,
                  itemBuilder: (context, index) {
                    final transaction = donation.docs[index].data();
                    final createdAt = asDateTime(transaction['createdAt']);
                    final rawUserRef = transaction['userID'];
                    final userId = rawUserRef is DocumentReference
                        ? rawUserRef.id
                        : null;
                    final donorName =
                        (transaction['donorName'] as String?)?.trim() ?? '';
                    final donorAvatar =
                        (transaction['donorAvatar'] as String?)?.trim() ?? '';
                    final status = (transaction['status'] ?? 'Pending')
                        .toString();
                    return _buildTransaction(
                      userId: userId,
                      donorName: donorName,
                      donorAvatar: donorAvatar,
                      status: status,
                      date: createdAt != null
                          ? DateFormat.yMMMd().add_jm().format(createdAt)
                          : 'Unknown Date',
                      amount: formatter.format(asDouble(transaction['amount'])),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransaction({
    required String date,
    required String amount,
    required String status,
    required String? userId,
    required String donorName,
    required String donorAvatar,
  }) {
    Widget buildDonorRow(String name, String? avatarUrl) {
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
                const SizedBox(height: 4),
                _buildStatusChip(status),
              ],
            ),
          ),
        ],
      );
    }

    final needsFallback =
        (donorName.isEmpty || donorAvatar.isEmpty) &&
        userId != null &&
        userId.isNotEmpty;
    final resolvedInitialName = donorName.isNotEmpty
        ? donorName
        : 'Unknown User';
    final resolvedInitialAvatar = donorAvatar.isNotEmpty ? donorAvatar : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: softShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: !needsFallback
                ? buildDonorRow(resolvedInitialName, resolvedInitialAvatar)
                : FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    width: 184.3,
                    height: 20,
                    future: _publicUserFutureFor(userId),
                    empty: buildDonorRow(
                      resolvedInitialName,
                      resolvedInitialAvatar,
                    ),
                    errorBuilder: (_) => buildDonorRow(
                      resolvedInitialName,
                      resolvedInitialAvatar,
                    ),
                    builder: (user) {
                      final userData = user.exists ? user.data() : null;
                      final fallbackName =
                          (userData?['displayName'] as String?)?.trim() ?? '';
                      final fallbackAvatar =
                          (userData?['profileURL'] as String?)?.trim() ?? '';
                      final displayName = donorName.isNotEmpty
                          ? donorName
                          : (fallbackName.isNotEmpty
                                ? fallbackName
                                : 'Unknown User');
                      final avatarUrl = donorAvatar.isNotEmpty
                          ? donorAvatar
                          : (fallbackAvatar.isNotEmpty ? fallbackAvatar : null);
                      return buildDonorRow(displayName, avatarUrl);
                    },
                  ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                date,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
