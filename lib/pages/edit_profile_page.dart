import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/services/upload_cloudinary.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class MalaysiaPhoneNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = _formatMalaysiaPhone(newValue.text);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  static String _formatMalaysiaPhone(String input) {
    var digits = input.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.startsWith('60')) {
      digits = digits.substring(2);
    }

    if (digits.length > 10) {
      digits = digits.substring(0, 10);
    }

    var formatted = '+60';

    if (digits.isNotEmpty) {
      if (digits.length <= 2) {
        formatted += digits;
      } else if (digits.length <= 5) {
        formatted += '${digits.substring(0, 2)}-${digits.substring(2)}';
      } else {
        formatted +=
            '${digits.substring(0, 2)}-${digits.substring(2, 5)} ${digits.substring(5)}';
      }
    }

    return formatted;
  }
}

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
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

  final TextEditingController _displayNameController = TextEditingController();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _numberController = TextEditingController();

  Future<Map<String, dynamic>?>? _userFuture;
  String _occupation = 'Student';
  String _initialDisplayName = '';
  String? _profileURL;
  bool _isInitialized = false;
  bool _isUploadingPhoto = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      _userFuture = AuthService().getUserData(currentUser.uid);
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  String _sanitizeHttpsUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty) {
      return trimmed;
    }
    return '';
  }

  Future<void> _handleUploadPhoto() async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Please sign in to update your profile picture.'),
        ),
      );
      return;
    }

    setState(() => _isUploadingPhoto = true);
    try {
      final image = await pickImage();
      if (!mounted) return;
      if (image == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.textMuted,
            content: Text('No image selected.'),
          ),
        );
        return;
      }

      final url = await uploadToCloudinary(image);
      if (!mounted) return;
      if (url != null) {
        final safeUrl = _sanitizeHttpsUrl(url);
        final displayName = _displayNameController.text.trim().isNotEmpty
            ? _displayNameController.text.trim()
            : _initialDisplayName;
        final firestore = FirebaseFirestore.instance;
        final batch = firestore.batch();
        batch.update(firestore.collection('users').doc(uid), {
          'profileURL': safeUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (displayName.isNotEmpty) {
          batch.set(
            firestore.collection('users_public').doc(uid),
            {
              'uid': uid,
              'displayName': displayName,
              'occupation': _occupation,
              'profileURL': safeUrl,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
        await batch.commit();
        if (!mounted) return;
        setState(() => _profileURL = safeUrl);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.primary,
            content: Text('Profile picture updated!'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.red,
            content: Text('Image upload failed. Please try again.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Failed to update profile picture: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  Future<void> _handleSaveChanges() async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Please sign in to save changes.'),
        ),
      );
      return;
    }

    final displayName = _displayNameController.text.trim();
    if (displayName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Display name cannot be empty.'),
        ),
      );
      return;
    }
    if (displayName.length > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Display name must be 100 characters or fewer.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final firestore = FirebaseFirestore.instance;
      final safeProfileUrl = _sanitizeHttpsUrl(_profileURL);
      final batch = firestore.batch();
      batch.update(firestore.collection('users').doc(uid), {
        'displayName': displayName,
        'fullName': _fullNameController.text.trim(),
        'contactNumber': _numberController.text.trim(),
        'occupation': _occupation,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.set(
        firestore.collection('users_public').doc(uid),
        {
          'uid': uid,
          'displayName': displayName,
          'occupation': _occupation,
          'profileURL': safeProfileUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      await batch.commit();

      if (!mounted) return;
      _initialDisplayName = displayName;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('Profile updated successfully!'),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Failed to update profile: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textMuted),
        titleSpacing: 0,
        title: Text(
          'Edit Profile',
          style: GoogleFonts.poppins(
            color: AppColors.textMain,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _userFuture == null
          ? const Center(
              child: Text(
                'Please sign in to edit your profile.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            )
          : FirestoreFutureBuilder<Map<String, dynamic>?>(
              future: _userFuture!,
              builder: (user) {
                if (!_isInitialized) {
                  _initialDisplayName =
                      user?['displayName']?.toString().trim() ?? '';
                  _displayNameController.text =
                      user?['displayName']?.toString() ?? '';
                  _fullNameController.text =
                      user?['fullName']?.toString() ??
                      user?['displayName']?.toString() ??
                      '';
                  _emailController.text = user?['email']?.toString() ?? '';
                  _numberController.text =
                      MalaysiaPhoneNumberFormatter._formatMalaysiaPhone(
                        user?['contactNumber']?.toString() ?? '',
                      );
                  final rawOccupation =
                      user?['occupation']?.toString().trim() ?? '';
                  _occupation = _occupationOptions.contains(rawOccupation)
                      ? rawOccupation
                      : 'Student';
                  _profileURL = user?['profileURL']?.toString();
                  _isInitialized = true;
                }

                return ListView(
                  padding: const EdgeInsets.all(24),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    Center(
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.appBg,
                                width: 4,
                              ),
                            ),
                            child: SafeAvatar(
                              imageUrl: _profileURL,
                              radius: 44,
                              fallbackText:
                                  _displayNameController.text.isNotEmpty
                                  ? _displayNameController.text
                                  : (user?['displayName']?.toString() ?? '?'),
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.12,
                              ),
                              textColor: AppColors.primary,
                            ),
                          ),
                          if (_isUploadingPhoto)
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          GestureDetector(
                            onTap: _isUploadingPhoto
                                ? null
                                : _handleUploadPhoto,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 4,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: _isUploadingPhoto
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    _buildFormSection(
                      'Display Name',
                      controller: _displayNameController,
                    ),
                    const SizedBox(height: 16),
                    _buildFormSection(
                      'Full Name',
                      controller: _fullNameController,
                    ),
                    const SizedBox(height: 16),
                    _buildFormSection(
                      'Email',
                      isReadOnly: true,
                      controller: _emailController,
                    ),
                    const SizedBox(height: 16),
                    _buildFormSection(
                      'Phone Number',
                      isPhone: true,
                      controller: _numberController,
                    ),
                    const SizedBox(height: 16),
                    _buildDropdownSection(
                      'Occupation',
                      _occupationOptions,
                      _occupation,
                    ),
                    const SizedBox(height: 50),
                    Center(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: _isSaving ? null : _handleSaveChanges,
                        child: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Save Changes',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildFormSection(
    String label, {
    required TextEditingController controller,
    bool isReadOnly = false,
    bool isPhone = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.appBg,
            border: Border.all(color: AppColors.gray100),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextFormField(
            controller: controller,
            readOnly: isReadOnly,
            keyboardType: isPhone ? TextInputType.number : TextInputType.text,
            inputFormatters: isPhone
                ? <TextInputFormatter>[MalaysiaPhoneNumberFormatter()]
                : null,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isReadOnly ? AppColors.textMuted : AppColors.textMain,
            ),
            decoration: const InputDecoration(border: InputBorder.none),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownSection(
    String label,
    List<String> options,
    String currentValue,
  ) {
    final effectiveValue = options.contains(currentValue)
        ? currentValue
        : options.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.appBg,
            border: Border.all(color: AppColors.gray100),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: effectiveValue,
              icon: const Icon(
                Icons.keyboard_arrow_down,
                color: AppColors.textMuted,
              ),
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textMain,
              ),
              items: options.map((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
              onChanged: (String? newValue) {
                setState(() {
                  _occupation = newValue ?? 'Student';
                });
              },
            ),
          ),
        ),
      ],
    );
  }
}
