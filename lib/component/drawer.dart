import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/auth/role_selection_page.dart';
import 'package:social_hub/pages/community_project_page.dart';
import 'package:social_hub/pages/donation_history_page.dart';
import 'package:social_hub/pages/volunteer_dashboard.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class DrawerSideBar extends StatefulWidget {
  const DrawerSideBar({super.key});

  @override
  State<DrawerSideBar> createState() => _DrawerSideBarState();
}

class _DrawerSideBarState extends State<DrawerSideBar> {
  final AuthService _authService = AuthService();
  Future<DocumentSnapshot<Map<String, dynamic>>>? _userFuture;

  @override
  void initState() {
    super.initState();
    final uid = _authService.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      _userFuture = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
    }
  }

  Future<void> _signOut(BuildContext context) async {
    await _authService.signOut();
    if (!context.mounted) {
      return;
    }
    Navigator.pushAndRemoveUntil(
      context,
      createSlideRoute(const RoleSelectionPage()),
      (_) => false,
    );
  }

  Widget _buildHeaderContent({
    required String displayName,
    required String occupation,
    String? profileUrl,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primary, width: 2),
          ),
          child: SafeAvatar(
            imageUrl: profileUrl,
            radius: 30,
            fallbackText: displayName,
            backgroundColor: AppColors.primary.withValues(alpha: 0.15),
            textColor: AppColors.primary,
          ),
        ),
        Text(
          displayName,
          style: GoogleFonts.poppins(
            color: AppColors.textMain,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          occupation,
          style: GoogleFonts.poppins(
            color: AppColors.textMuted,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final userFuture = _userFuture;

    return Drawer(
      backgroundColor: AppColors.surface,
      width: MediaQuery.sizeOf(context).width * 0.75,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(36),
          bottomRight: Radius.circular(36),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.primary.withValues(alpha: 0.1),
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: userFuture == null
                ? _buildHeaderContent(
                    displayName: 'Guest',
                    occupation: 'Not signed in',
                  )
                : FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    future: userFuture,
                    empty: _buildHeaderContent(
                      displayName: 'User Name',
                      occupation: 'Occupation',
                    ),
                    errorBuilder: (_) => _buildHeaderContent(
                      displayName: 'User Name',
                      occupation: 'Unable to load profile',
                    ),
                    builder: (snapshot) {
                      final data = snapshot.data();
                      final rawName = data?['displayName']?.toString().trim();
                      final rawOccupation = data?['occupation']
                          ?.toString()
                          .trim();
                      final displayName =
                          (rawName != null && rawName.isNotEmpty)
                          ? rawName
                          : 'User Name';
                      final occupation =
                          (rawOccupation != null && rawOccupation.isNotEmpty)
                          ? rawOccupation
                          : 'Occupation';
                      return _buildHeaderContent(
                        displayName: displayName,
                        occupation: occupation,
                        profileUrl: data?['profileURL']?.toString(),
                      );
                    },
                  ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const BouncingScrollPhysics(),
              children: [
                const SizedBox(height: 8),
                drawerItem(
                  icon: Icons.event_outlined,
                  iconColor: Colors.green,
                  label: 'Community Events',
                  onTap: () => Navigator.push(
                    context,
                    createSlideRoute(const CommunityProjectsPage()),
                  ),
                ),
                const SizedBox(height: 8),
                drawerItem(
                  icon: Icons.badge_outlined,
                  iconColor: Colors.green,
                  label: 'My Volunteer Dashboard',
                  onTap: () => Navigator.push(
                    context,
                    createSlideRoute(const VolunteerDashboardPage()),
                  ),
                ),
                const SizedBox(height: 8),
                drawerItem(
                  icon: Icons.money_outlined,
                  iconColor: Colors.orangeAccent,
                  label: 'My Donation History',
                  onTap: () => Navigator.push(
                    context,
                    createSlideRoute(const DonationHistoryPage()),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Divider(color: Colors.grey[300], thickness: 1),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: drawerItem(
              onTap: () => _signOut(context),
              icon: Icons.logout,
              iconColor: const Color(0xFFEF4444),
              label: 'Logout',
              textColor: const Color(0xFFEF4444),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

Widget drawerItem({
  required IconData icon,
  required Color iconColor,
  required String label,
  Color textColor = AppColors.textMain,
  FontWeight fontWeight = FontWeight.w500,
  VoidCallback? onTap,
}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap ?? () {},
      borderRadius: BorderRadius.circular(12.0),
      hoverColor: AppColors.appBg,
      highlightColor: AppColors.primary.withValues(alpha: 0.5),
      splashColor: AppColors.primary.withValues(alpha: 0.3),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: fontWeight,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
