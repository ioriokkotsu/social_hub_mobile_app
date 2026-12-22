import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/stream_builder.dart';
import 'package:social_hub/theme/theme.dart';

Widget header() => const Header();

class Header extends StatefulWidget {
  const Header({super.key});

  @override
  State<Header> createState() => _HeaderState();
}

class _HeaderState extends State<Header> {
  final AuthService _authService = AuthService();
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _userStream;

  @override
  void initState() {
    super.initState();
    final uid = _authService.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      _userStream = _authService.getUserDataSnapshot(uid);
    }
  }

  Text _buildNameText(String name) {
    return Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.poppins(
        color: AppColors.textMain,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userStream = _userStream;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
          boxShadow: softShadow,
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.menu, color: AppColors.textMain),
                      onPressed: () {
                        Scaffold.of(context).openDrawer();
                        FocusScope.of(context).unfocus();
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hello',
                            style: GoogleFonts.inter(
                              color: AppColors.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          userStream == null
                              ? _buildNameText('Guest')
                              : FirestoreStreamBuilder<
                                  DocumentSnapshot<Map<String, dynamic>>
                                >(
                                  stream: userStream,
                                  empty: _buildNameText('Guest'),
                                  errorBuilder: (_) => _buildNameText('Guest'),
                                  builder: (snapshot) {
                                    final rawName = snapshot
                                        .data()?['displayName']
                                        ?.toString()
                                        .trim();
                                    final displayName =
                                        (rawName != null && rawName.isNotEmpty)
                                        ? rawName
                                        : 'Guest';
                                    return _buildNameText(displayName);
                                  },
                                  width: 80,
                                  height: 26,
                                ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
