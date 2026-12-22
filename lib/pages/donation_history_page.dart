import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';

class DonationHistoryPage extends StatefulWidget {
  const DonationHistoryPage({super.key});

  @override
  State<DonationHistoryPage> createState() => _DonationHistoryPageState();
}

class _DonationHistoryPageState extends State<DonationHistoryPage> {
  final formatter = NumberFormat.currency(
    locale: 'en_MY',
    symbol: 'RM',
    decimalDigits: 2,
  );
  Future<QuerySnapshot<Map<String, dynamic>>>? _donationsFuture;
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>>
  _eventCache = {};
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>> _ngoCache =
      {};

  @override
  void initState() {
    super.initState();
    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      _donationsFuture = FirebaseFirestore.instance
          .collection('donations')
          .where(
            'userID',
            isEqualTo: FirebaseFirestore.instance
                .collection('users')
                .doc(currentUser.uid),
          )
          .orderBy('createdAt', descending: true)
          .get();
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

  Future<DocumentSnapshot<Map<String, dynamic>>> _getNgoFuture(
    DocumentReference ref,
  ) {
    return _ngoCache.putIfAbsent(
      ref.path,
      () => FirebaseFirestore.instance.doc(ref.path).get(),
    );
  }

  ({double successful, double pending}) _sumDonations(
    QuerySnapshot<Map<String, dynamic>>? snapshot,
  ) {
    if (snapshot == null) return (successful: 0.0, pending: 0.0);
    var successful = 0.0;
    var pending = 0.0;
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final status = data['status']?.toString() ?? 'Pending';
      final amount = asDouble(data['amount']);
      if (status == 'Successful') {
        successful += amount;
      } else if (status == 'Pending') {
        pending += amount;
      }
    }
    return (successful: successful, pending: pending);
  }

  Widget _buildStatusChip(String status) {
    final normalized = status.trim().isEmpty ? 'Pending' : status.trim();
    final Color chipColor;
    switch (normalized) {
      case 'Successful':
        chipColor = AppColors.primary;
      case 'Failed':
        chipColor = AppColors.red500;
      case 'Pending':
      default:
        chipColor = AppColors.orange500;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        normalized,
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: chipColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_donationsFuture == null) {
      return Scaffold(
        backgroundColor: AppColors.appBg,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textMuted),
          centerTitle: true,
          title: Text(
            'My Donations',
            style: GoogleFonts.poppins(
              color: AppColors.textMain,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: const Center(
          child: Text(
            'Please sign in to view your donation history.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ),
      );
    }

    return FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
      future: _donationsFuture,
      builder: (context, snapshot) {
        final totals = _sumDonations(snapshot.data);
        return _buildScaffold(
          totalDonated: totals.successful,
          pendingTotal: totals.pending,
          snapshot: snapshot,
        );
      },
    );
  }

  Widget _buildScaffold({
    required double totalDonated,
    required double pendingTotal,
    required AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot,
  }) {
    final isLoading = snapshot.connectionState == ConnectionState.waiting;
    final docs = snapshot.data?.docs ?? [];
    final showPending = !isLoading && pendingTotal > 0;

    return Scaffold(
      backgroundColor: AppColors.appBg,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textMuted),
        centerTitle: true,
        title: Text(
          'My Donations',
          style: GoogleFonts.poppins(
            color: AppColors.textMain,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(showPending ? 120 : 100),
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
                children: [
                  const Text(
                    'Total Donated',
                    style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isLoading ? formatter.format(0) : formatter.format(totalDonated),
                    style: GoogleFonts.poppins(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  if (showPending) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Pending pledges: ${formatter.format(pendingTotal)}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Container(
                width: 100,
                height: 1,
                decoration: BoxDecoration(
                  color: AppColors.textMain,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'Recent Transactions',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                width: 100,
                height: 1,
                decoration: BoxDecoration(
                  color: AppColors.textMain,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : snapshot.hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Error: ${snapshot.error}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  )
                : docs.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20.0),
                    child: Center(
                      child: Text(
                        'You have not made any donations yet.',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(24),
                    physics: const BouncingScrollPhysics(),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final data = docs[index].data();
                      final createdAt = asDateTime(data['createdAt']);
                      return _buildTransaction(
                        eventRef: data['eventID'] as DocumentReference?,
                        ngoRef: data['ngoID'] as DocumentReference?,
                        date: createdAt != null
                            ? DateFormat.yMMMd().add_jm().format(createdAt)
                            : 'Unknown Date',
                        amount: formatter.format(asDouble(data['amount'])),
                        status: data['status']?.toString() ?? 'Pending',
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransaction({
    required DocumentReference? ngoRef,
    required String date,
    required String amount,
    required DocumentReference? eventRef,
    required String status,
  }) {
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eventRef == null)
                  const Text(
                    'Deleted Event',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  )
                else
                  FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    width: 184.3,
                    height: 20,
                    future: _getEventFuture(eventRef),
                    empty: const Text(
                      'Deleted Event',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    builder: (event) {
                      final eventData = event.data();
                      return Text(
                        eventData?['eventTitle']?.toString() ?? 'Deleted Event',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 4),
                if (ngoRef == null)
                  const Text(
                    'Unknown NGO',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.normal,
                      fontSize: 13,
                    ),
                  )
                else
                  FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    width: 92.3,
                    height: 19,
                    future: _getNgoFuture(ngoRef),
                    empty: const Text(
                      'Unknown NGO',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.normal,
                        fontSize: 13,
                      ),
                    ),
                    builder: (ngo) {
                      final ngoData = ngo.data();
                      return Text(
                        ngoDisplayName(ngoData, 'Unknown NGO'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.normal,
                          fontSize: 13,
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: status == 'Successful'
                      ? AppColors.primary
                      : status == 'Failed'
                      ? AppColors.red500
                      : AppColors.textMain,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              _buildStatusChip(status),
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
