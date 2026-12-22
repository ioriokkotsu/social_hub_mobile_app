import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class NGOProfilePage extends StatefulWidget {
  const NGOProfilePage({super.key, required this.ngoId});

  final String ngoId;

  @override
  State<NGOProfilePage> createState() => _NGOProfilePageState();
}

class _NGOProfilePageState extends State<NGOProfilePage> {
  static const List<String> _visibleStatuses = [
    'Active',
    'Closing Soon',
    'Past',
    'Completed',
    'Closed',
  ];

  Future<Map<String, dynamic>?>? _ngoFuture;
  Future<QuerySnapshot<Map<String, dynamic>>>? _eventsFuture;

  @override
  void initState() {
    super.initState();
    final trimmedId = widget.ngoId.trim();
    if (trimmedId.isNotEmpty) {
      final ngoRef = FirebaseFirestore.instance.collection('ngo').doc(trimmedId);
      _ngoFuture = AuthService().getCollectionData(trimmedId, 'ngo');
      _eventsFuture = FirebaseFirestore.instance
          .collection('communityEvents')
          .where('organizedBy', isEqualTo: ngoRef)
          .where('status', whereIn: _visibleStatuses)
          .get();
    }
  }

  int _sumVolunteersCount(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs.fold<int>(
      0,
      (total, doc) => total + asInt(doc.data()['volunteersCount']),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_ngoFuture == null || _eventsFuture == null) {
      return Scaffold(
        backgroundColor: AppColors.appBg,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(color: AppColors.textMuted),
          title: Text(
            'NGO Profile',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textMain,
            ),
          ),
        ),
        body: const Center(child: Text('NGO profile not found.')),
      );
    }

    return FirestoreFutureBuilder<Map<String, dynamic>?>(
      future: _ngoFuture!,
      empty: Scaffold(
        backgroundColor: AppColors.appBg,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(color: AppColors.textMuted),
          title: Text(
            'NGO Profile',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textMain,
            ),
          ),
        ),
        body: const Center(child: Text('NGO profile not found.')),
      ),
      builder: (ngo) {
        final displayName = ngoDisplayName(ngo, 'NGO Name');
        final displayEmail = ngoDisplayEmail(ngo);
        final aboutUsRaw = ngo?['ngoAboutUs']?.toString().trim();
        final aboutUs = (aboutUsRaw != null && aboutUsRaw.isNotEmpty)
            ? aboutUsRaw
            : 'No description available.';
        final websiteRaw = ngo?['ngoWebsite']?.toString().trim();
        final website = (websiteRaw != null && websiteRaw.isNotEmpty)
            ? websiteRaw
            : 'No website available';
        final rawStats = ngo?['overallStats'];
        final totalRaised = asDouble(
          rawStats is Map ? rawStats['totalRaised'] : null,
        );

        return Scaffold(
          backgroundColor: AppColors.appBg,
          body: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 48, 12, 24),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(32),
                    bottomRight: Radius.circular(32),
                  ),
                  boxShadow: softShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.arrow_back,
                            color: AppColors.textMuted,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'NGO Profile',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textMain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                initialsFromName(displayName),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 24,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    displayName,
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                      color: AppColors.textMain,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (ngo?['isVerified'] == true) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.check_circle,
                                    color: AppColors.secondary,
                                    size: 16,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    Text(
                      'Overall Impact',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FirestoreFutureBuilder<
                            QuerySnapshot<Map<String, dynamic>>
                          >(
                            width: 113.1,
                            height: 70,
                            future: _eventsFuture!,
                            builder: (snapshot) {
                              return _buildStatCard(
                                'Projects',
                                snapshot.docs.length.toString(),
                                AppColors.primary,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FirestoreFutureBuilder<
                            QuerySnapshot<Map<String, dynamic>>
                          >(
                            width: 113.1,
                            height: 70,
                            future: _eventsFuture!,
                            empty: _buildStatCard(
                              'Vols',
                              '0',
                              AppColors.primary,
                            ),
                            errorBuilder: (_) => _buildStatCard(
                              'Vols',
                              '0',
                              AppColors.primary,
                            ),
                            builder: (snapshot) {
                              return _buildStatCard(
                                'Vols',
                                _sumVolunteersCount(snapshot.docs).toString(),
                                AppColors.primary,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            'Raised',
                            'RM ${totalRaised.toStringAsFixed(2)}',
                            AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'About Us',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      aboutUs,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildTag(Icons.language, website),
                        _buildTag(Icons.email_outlined, displayEmail),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Conducted Events',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FirestoreFutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      future: _eventsFuture!,
                      builder: (snapshot) {
                        final docs = snapshot.docs;
                        if (docs.isEmpty) {
                          return const Text(
                            'No events conducted yet.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          );
                        }
                        return ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final event = docs[index].data();
                            return _buildCompletedProject(
                              imageUrl: eventImageUrl(event),
                              title:
                                  event['eventTitle']?.toString() ??
                                  'No title available',
                              subtitle:
                                  event['status']?.toString() ??
                                  'No description available',
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard(String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTag(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.appBg,
        border: Border.all(color: AppColors.gray100),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.textMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedProject({
    required String imageUrl,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gray100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          SafeNetworkImage(
            imageUrl: imageUrl,
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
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
    );
  }
}
