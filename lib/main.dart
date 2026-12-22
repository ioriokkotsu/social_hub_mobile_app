import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/admin/pages/admin_dashboard_page.dart';
import 'package:social_hub/auth/role_selection_page.dart';
import 'package:social_hub/pages/main_page.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/theme/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AuthService _authService = AuthService();
  late final Stream<User?> _authStream;
  String? _cachedUid;
  Future<String>? _roleFuture;

  @override
  void initState() {
    super.initState();
    _authStream = _authService.authStateChanges;
  }

  Future<String> _getRoleFuture(User user) {
    if (_cachedUid != user.uid || _roleFuture == null) {
      _cachedUid = user.uid;
      _roleFuture = _resolveRole(user);
    }
    return _roleFuture!;
  }

  Future<String> _resolveRole(User user) async {
    final activeUser = _authService.currentUser ?? user;
    final uid = activeUser.uid;

    final ngoDoc = await _authService.getCollectionData(uid, 'ngo');
    if (ngoDoc != null) {
      return ngoDoc['isVerified'] == true ? 'ngo_verified' : 'ngo_unverified';
    }

    final userDoc = await _authService.getCollectionData(uid, 'users');
    if (userDoc != null) {
      return 'user';
    }

    if (!activeUser.emailVerified) {
      return 'unverified_email';
    }

    return 'unknown';
  }

  void _retryRoleLookup() {
    setState(() {
      _cachedUid = null;
      _roleFuture = null;
    });
  }

  ThemeData _buildTheme() {
    final colorScheme = ColorScheme.fromSeed(seedColor: AppColors.primary);
    final baseTheme = ThemeData(colorScheme: colorScheme, useMaterial3: true);
    return baseTheme.copyWith(
      scaffoldBackgroundColor: AppColors.appBg,
      textTheme: GoogleFonts.interTextTheme(baseTheme.textTheme).apply(
        bodyColor: AppColors.textMain,
        displayColor: AppColors.textMain,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.appBg,
        foregroundColor: AppColors.textMain,
        elevation: 0,
        titleTextStyle: GoogleFonts.poppins(
          color: AppColors.textMain,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Social Hub',
      theme: _buildTheme(),
      home: StreamBuilder<User?>(
        stream: _authStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _LoadingScaffold();
          }

          if (snapshot.hasError) {
            return _RoleFallbackScaffold(
              title: 'Authentication Error',
              message:
                  'Unable to verify your session. Please sign out and try again.',
              onSignOut: _authService.signOut,
            );
          }

          final user = snapshot.data;
          if (user != null) {
            return FutureBuilder<String>(
              future: _getRoleFuture(user),
              builder: (context, roleSnapshot) {
                if (roleSnapshot.connectionState == ConnectionState.waiting) {
                  return const _LoadingScaffold();
                }

                if (roleSnapshot.hasError) {
                  return _RoleFallbackScaffold(
                    title: 'Unable to Load Account',
                    message:
                        'We could not load your account profile: ${roleSnapshot.error}',
                    onRetry: _retryRoleLookup,
                    onSignOut: _authService.signOut,
                  );
                }

                final role = roleSnapshot.data;
                if (role == 'ngo_verified') {
                  return const AdminDashboardPage();
                }

                if (role == 'user') {
                  return const MainPage();
                }

                if (role == 'ngo_unverified') {
                  return _RoleFallbackScaffold(
                    icon: Icons.hourglass_top_rounded,
                    iconColor: AppColors.orange500,
                    title: 'NGO Account Pending Verification',
                    message:
                        'Your NGO account is awaiting administrator verification. You will be able to access the dashboard once verified.',
                    onSignOut: _authService.signOut,
                  );
                }

                if (role == 'unverified_email') {
                  return _VerifyEmailScaffold(
                    email: user.email ?? '',
                    authService: _authService,
                    onVerified: _retryRoleLookup,
                  );
                }

                return _CompleteVolunteerProfileScaffold(
                  initialName: user.displayName ?? '',
                  authService: _authService,
                  onCompleted: _retryRoleLookup,
                );
              },
            );
          }

          _cachedUid = null;
          _roleFuture = null;
          return const RoleSelectionPage();
        },
      ),
    );
  }
}

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.appBg,
      body: Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}

class _RoleFallbackScaffold extends StatelessWidget {
  const _RoleFallbackScaffold({
    required this.title,
    required this.message,
    required this.onSignOut,
    this.icon = Icons.error_outline_rounded,
    this.iconColor = AppColors.red500,
    this.onRetry,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final Future<void> Function() onSignOut;
  final VoidCallback? onRetry;

  Future<void> _handleSignOut(BuildContext context) async {
    try {
      await onSignOut();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to sign out: $e'),
            backgroundColor: AppColors.red500,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: iconColor),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMain,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                if (onRetry != null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: onRetry,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Retry'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _handleSignOut(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Sign Out'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifyEmailScaffold extends StatefulWidget {
  const _VerifyEmailScaffold({
    required this.email,
    required this.authService,
    required this.onVerified,
  });

  final String email;
  final AuthService authService;
  final VoidCallback onVerified;

  @override
  State<_VerifyEmailScaffold> createState() => _VerifyEmailScaffoldState();
}

class _VerifyEmailScaffoldState extends State<_VerifyEmailScaffold> {
  bool _isResending = false;
  bool _isChecking = false;

  Future<void> _resendEmail() async {
    setState(() => _isResending = true);
    try {
      await widget.authService.resendVerificationEmail();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Verification email sent. Please check your inbox.',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to resend email: $e'),
            backgroundColor: AppColors.red500,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  Future<void> _checkVerified() async {
    setState(() => _isChecking = true);
    try {
      final verified = await widget.authService.refreshEmailVerified();
      if (!mounted) {
        return;
      }
      if (verified) {
        widget.onVerified();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your email is not verified yet. Please click the link sent to your inbox.',
            ),
            backgroundColor: AppColors.orange500,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not verify email status: $e'),
            backgroundColor: AppColors.red500,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.authService.signOut();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to sign out: $e'),
            backgroundColor: AppColors.red500,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isResending || _isChecking;
    final emailLabel = widget.email.isNotEmpty
        ? widget.email
        : 'your email address';

    return Scaffold(
      backgroundColor: AppColors.appBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.mark_email_unread_outlined,
                  size: 52,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Verify Your Email',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMain,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'We sent a verification link to $emailLabel. Click the link, then tap below to continue.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: busy ? null : _checkVerified,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isChecking
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text("I've Verified"),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: busy ? null : _resendEmail,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isResending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Resend Email'),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: busy ? null : _signOut,
                  child: Text(
                    'Sign Out',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompleteVolunteerProfileScaffold extends StatefulWidget {
  const _CompleteVolunteerProfileScaffold({
    required this.initialName,
    required this.authService,
    required this.onCompleted,
  });

  final String initialName;
  final AuthService authService;
  final VoidCallback onCompleted;

  @override
  State<_CompleteVolunteerProfileScaffold> createState() =>
      _CompleteVolunteerProfileScaffoldState();
}

class _CompleteVolunteerProfileScaffoldState
    extends State<_CompleteVolunteerProfileScaffold> {
  late final TextEditingController _nameController;
  final TextEditingController _numberController = TextEditingController();
  String _occupation = 'Student';
  bool _isSubmitting = false;

  static const List<String> _occupationOptions = [
    'Student',
    'Part Time Student',
    'Professional',
    'Freelancer',
    'Community Member',
    'Retired',
    'Homemaker',
    'Self-Employed',
    'Working',
    'Unemployed',
    'Others',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  Future<void> _submitProfile() async {
    final name = _nameController.text.trim();
    final number = _numberController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your name.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    if (number.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your contact number.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await widget.authService.completeVolunteerProfile(
        name: name,
        occupation: _occupation,
        number: number,
      );
      if (mounted) {
        widget.onCompleted();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to complete profile: $e'),
            backgroundColor: AppColors.red500,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.authService.signOut();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to sign out: $e'),
            backgroundColor: AppColors.red500,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              const Icon(
                Icons.person_outline_rounded,
                size: 48,
                color: AppColors.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Complete Volunteer Profile',
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your email is verified, but no profile exists yet. Complete your volunteer details below to continue. If this is an NGO account, please sign out and contact an administrator.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: softShadow,
                ),
                child: TextField(
                  controller: _nameController,
                  style: GoogleFonts.inter(
                    color: AppColors.textMain,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Full Name',
                    hintStyle: GoogleFonts.inter(color: AppColors.textMuted),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: softShadow,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _occupation,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textMain,
                    ),
                    items: _occupationOptions
                        .map(
                          (value) => DropdownMenuItem<String>(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _occupation = value ?? 'Student';
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: softShadow,
                ),
                child: TextField(
                  controller: _numberController,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.inter(
                    color: AppColors.textMain,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Contact Number',
                    hintStyle: GoogleFonts.inter(color: AppColors.textMuted),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(16),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Save & Continue'),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: _isSubmitting ? null : _signOut,
                  child: Text(
                    'Sign Out',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
