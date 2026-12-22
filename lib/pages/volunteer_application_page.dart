import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';

class VolunteerApplicationPage extends StatefulWidget {
  final String eventID;
  final DocumentReference ngoRef;

  const VolunteerApplicationPage({
    super.key,
    required this.eventID,
    required this.ngoRef,
  });

  @override
  State<VolunteerApplicationPage> createState() =>
      _VolunteerApplicationPageState();
}

class _VolunteerApplicationPageState extends State<VolunteerApplicationPage> {
  static const String _defaultRole = 'General Volunteer';
  static const int _maxMotivationLength = 2000;

  String _selectedRole = '';
  bool _agreedToTerms = false;
  bool _isSubmitting = false;
  final TextEditingController _motivationTextController =
      TextEditingController();

  late final Future<Map<String, dynamic>?> _eventFuture;
  late final Future<Map<String, dynamic>?> _ngoFuture;

  @override
  void initState() {
    super.initState();
    _eventFuture = AuthService().getCollectionData(
      widget.eventID,
      'communityEvents',
    );
    _ngoFuture = AuthService().getCollectionData(widget.ngoRef, 'ngo');
  }

  @override
  void dispose() {
    _motivationTextController.dispose();
    super.dispose();
  }

  String _sanitizeHttpsUrl(dynamic raw) {
    if (raw is! String) {
      return '';
    }
    if (raw.isEmpty) {
      return '';
    }
    return (raw.toLowerCase().startsWith('https://') && isValidHttpUrl(raw))
        ? raw
        : '';
  }

  Future<void> _submitApplication(Map<String, dynamic>? event) async {
    if (_isSubmitting) return;

    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please agree to the Terms and Conditions first.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final motivation = _motivationTextController.text.trim();
    if (motivation.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your motivation before submitting.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }
    if (motivation.length > _maxMotivationLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Motivation must be $_maxMotivationLength characters or fewer.',
          ),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final currentUser = AuthService().currentUser;
    if (currentUser == null || currentUser.uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in to submit an application.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final initialRoles = _getRequiredRoles(event);
    final initialRole = _getSelectedRole(initialRoles);
    if (initialRoles.isNotEmpty &&
        (initialRole.isEmpty || !initialRoles.contains(initialRole))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a role to apply for.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final firestore = FirebaseFirestore.instance;
      final eventRef = firestore
          .collection('communityEvents')
          .doc(widget.eventID);
      final eventDoc = await eventRef.get();
      if (!eventDoc.exists) {
        throw Exception('Event not found.');
      }
      final freshEventData = eventDoc.data();
      final eventStatus = freshEventData?['status']?.toString() ?? '';
      if (eventStatus != 'Active' && eventStatus != 'Closing Soon') {
        throw Exception('Applications are closed for this project.');
      }

      final freshRoles = _getRequiredRoles(freshEventData);
      final roleApplied = _getSelectedRole(freshRoles);
      if (freshRoles.isNotEmpty && !freshRoles.contains(roleApplied)) {
        throw Exception('Please select one of the available roles.');
      }
      if (freshRoles.isEmpty && roleApplied != _defaultRole) {
        throw Exception('Invalid role selection.');
      }

      final userData = await AuthService().getUserData(currentUser.uid);
      if (userData == null) {
        throw Exception('User profile not found.');
      }

      final applicantName = userData['displayName'] is String
          ? userData['displayName'] as String
          : '';
      final applicantOccupation = userData['occupation'] is String
          ? userData['occupation'] as String
          : '';
      final applicantEmail = userData['email'] is String
          ? userData['email'] as String
          : '';
      final applicantPhone = userData['contactNumber'] is String
          ? userData['contactNumber'] as String
          : '';
      final applicantProfileURL = _sanitizeHttpsUrl(userData['profileURL']);

      final data = {
        'ngoID': widget.ngoRef,
        'eventID': eventRef,
        'roleApplied': roleApplied,
        'status': 'Pending',
        'submittedAt': FieldValue.serverTimestamp(),
        'userID': firestore.collection('users').doc(currentUser.uid),
        'motivationText': motivation,
        'applicantName': applicantName,
        'applicantOccupation': applicantOccupation,
        'applicantProfileURL': applicantProfileURL,
        'applicantEmail': applicantEmail,
        'applicantPhone': applicantPhone,
      };
      final appRef = firestore
          .collection('volunteerApplication')
          .doc('${widget.eventID}_${currentUser.uid}');
      await appRef.set(data);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Successfully submitted application.'),
          backgroundColor: Color.fromARGB(255, 154, 239, 68),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error submitting application: $e'),
          backgroundColor: AppColors.red500,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FirestoreFutureBuilder<Map<String, dynamic>?>(
      future: _eventFuture,
      builder: (event) {
        return Scaffold(
          backgroundColor: AppColors.surface,
          appBar: AppBar(
            centerTitle: true,
            backgroundColor: AppColors.surface,
            elevation: 0,
            iconTheme: const IconThemeData(color: AppColors.textMuted),
            titleSpacing: 0,
            title: Text(
              'Volunteer Application',
              style: GoogleFonts.poppins(
                color: AppColors.textMain,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.appBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event?['eventTitle']?.toString() ?? 'Project Title',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: AppColors.textMain,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FirestoreFutureBuilder<Map<String, dynamic>?>(
                            future: _ngoFuture,
                            empty: const Text(
                              'Organizing NGO',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                            builder: (ngo) {
                              return Text(
                                ngoDisplayName(ngo, 'Organizing NGO'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildLabel('Motivation'),
                    _buildTextField(
                      hint: 'Why do you want to join this project?',
                      maxLines: 3,
                      maxLength: _maxMotivationLength,
                      controller: _motivationTextController,
                    ),
                    const SizedBox(height: 20),
                    _buildLabel('Available Roles'),
                    _buildDropdown(_getRequiredRoles(event)),
                    const SizedBox(height: 24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: Checkbox(
                            value: _agreedToTerms,
                            activeColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.textMuted),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            onChanged: _isSubmitting
                                ? null
                                : (bool? value) {
                                    setState(() {
                                      _agreedToTerms = value ?? false;
                                    });
                                  },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.textMuted,
                                height: 1.5,
                              ),
                              children: const [
                                TextSpan(text: 'I agree to the '),
                                TextSpan(
                                  text: 'Volunteer Terms and Conditions',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    decoration: TextDecoration.underline,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      ' and commit to participating if approved.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => _submitApplication(event),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    minimumSize: const Size(double.infinity, 0),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Submit Application',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  List<String> _getRequiredRoles(Map<String, dynamic>? event) {
    final requiredRoles = event?['requiredRoles'];

    if (requiredRoles is! List) {
      return [];
    }

    return requiredRoles
        .whereType<Object>()
        .map((role) => role.toString().trim())
        .where((role) => role.isNotEmpty)
        .toList();
  }

  String _getSelectedRole(List<String> availableRoles) {
    if (availableRoles.isEmpty) {
      return _defaultRole;
    }

    if (_selectedRole.isNotEmpty && availableRoles.contains(_selectedRole)) {
      return _selectedRole;
    }

    return availableRoles.first;
  }

  Widget _buildDropdown(List<String> availableRoles) {
    final items = availableRoles.isEmpty
        ? const <String>[_defaultRole]
        : availableRoles;
    final selectedRole = _getSelectedRole(availableRoles);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.appBg,
        border: Border.all(color: AppColors.gray100),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: selectedRole,
          icon: const Icon(
            Icons.keyboard_arrow_down,
            color: AppColors.textMuted,
          ),
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textMain,
          ),
          items: items.map((String value) {
            return DropdownMenuItem<String>(value: value, child: Text(value));
          }).toList(),
          onChanged: (_isSubmitting || availableRoles.isEmpty)
              ? null
              : (String? newValue) {
                  setState(() {
                    _selectedRole = newValue ?? '';
                  });
                },
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String hint,
    int maxLines = 1,
    int? maxLength,
    required TextEditingController controller,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.appBg,
        border: Border.all(color: AppColors.gray100),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: controller,
        enabled: !_isSubmitting,
        maxLines: maxLines,
        maxLength: maxLength,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textMain,
        ),
        decoration: InputDecoration(
          hintText: hint,
          border: InputBorder.none,
          hintStyle: const TextStyle(
            color: AppColors.textMuted,
            fontWeight: FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
