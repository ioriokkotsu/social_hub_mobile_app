import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/pages/donation_history_page.dart';
import 'package:social_hub/pages/edit_profile_page.dart';
import 'package:social_hub/pages/volunteer_dashboard.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/stream_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _userStream;

  @override
  void initState() {
    super.initState();
    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      _userStream = AuthService().getUserDataSnapshot(currentUser.uid);
    }
  }

  String _formatContactNumber(dynamic rawContact) {
    final trimmed = rawContact?.toString().trim() ?? '';
    if (trimmed.isEmpty) return 'Contact Number';
    return trimmed.startsWith('+') ? trimmed : '+$trimmed';
  }

  @override
  Widget build(BuildContext context) {
    if (_userStream == null) {
      return const Scaffold(
        backgroundColor: AppColors.appBg,
        body: Center(
          child: Text(
            'Please sign in to view your profile.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ),
      );
    }

    return FirestoreStreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _userStream!,
      width: double.infinity,
      height: double.infinity,
      builder: (userSnapshot) {
        final user = userSnapshot.data() ?? {};
        final displayName = user['displayName']?.toString() ?? 'Display Name';
        return Scaffold(
          backgroundColor: AppColors.appBg,
          body: Stack(
            children: [
              Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                      ),
                      boxShadow: softShadow,
                    ),
                    padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
                    child: Column(
                      children: [
                        Stack(
                          alignment: Alignment.topRight,
                          children: [
                            Align(
                              alignment: Alignment.center,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 4,
                                  ),
                                  boxShadow: softShadow,
                                ),
                                child: SafeAvatar(
                                  imageUrl: user['profileURL']?.toString(),
                                  radius: 36,
                                  fallbackText: displayName,
                                  backgroundColor: AppColors.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  textColor: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          displayName,
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${user['occupation'] ?? 'Occupation'} | ${_formatContactNumber(user['contactNumber'])}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        Text(
                          '${user['email'] ?? 'Email'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(24),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _buildMenuBtn(
                          icon: Icons.assignment_turned_in_outlined,
                          iconColor: AppColors.primary,
                          title: 'Volunteer Dashboard',
                          onTap: () {
                            Navigator.push(
                              context,
                              createSlideRoute(const VolunteerDashboardPage()),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildMenuBtn(
                          icon: Icons.favorite_outline,
                          iconColor: AppColors.accent,
                          title: 'Donation History',
                          onTap: () {
                            Navigator.push(
                              context,
                              createSlideRoute(const DonationHistoryPage()),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildMenuBtn(
                          icon: Icons.person_outline,
                          iconColor: AppColors.secondary,
                          title: 'Edit My Profile',
                          onTap: () {
                            Navigator.push(
                              context,
                              createSlideRoute(const EditProfilePage()),
                            );
                          },
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Divider(color: AppColors.gray100),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMenuBtn({
    required IconData icon,
    required Color iconColor,
    required String title,
    VoidCallback? onTap,
  }) {
    return Material(
      borderRadius: BorderRadius.circular(24),
      color: AppColors.surface,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        highlightColor: AppColors.primary.withValues(alpha: 0.5),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            leading: Icon(icon, color: iconColor),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            trailing: const Icon(
              Icons.chevron_right,
              color: AppColors.textMuted,
            ),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}
