import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:social_hub/pages/log_hours_page.dart';
import 'package:social_hub/pages/ngo_profile_page.dart';
import 'package:social_hub/pages/volunteer_application_page.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/services/stream_builder.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class ProjectDetailPage extends StatefulWidget {
  const ProjectDetailPage({
    super.key,
    required this.uid,
    required this.eventTitle,
  });

  final String uid;
  final String eventTitle;

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  final NumberFormat _formatter = NumberFormat.currency(
    locale: 'en_MY',
    symbol: 'RM',
    decimalDigits: 2,
  );
  late final DocumentReference<Map<String, dynamic>> _eventRef;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _eventStream;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _applicationStream;
  dynamic _lastOrganizedByKey;
  Future<Map<String, dynamic>?>? _ngoFuture;

  @override
  void initState() {
    super.initState();
    _eventRef = FirebaseFirestore.instance
        .collection('communityEvents')
        .doc(widget.uid);
    _eventStream = AuthService().getCollectionDataSnapshot(
      widget.uid,
      'communityEvents',
    );

    final currentUser = AuthService().currentUser;
    if (currentUser != null && currentUser.uid.isNotEmpty) {
      _applicationStream = FirebaseFirestore.instance
          .collection('volunteerApplication')
          .doc('${widget.uid}_${currentUser.uid}')
          .snapshots();
    }
  }

  Future<Map<String, dynamic>?> _getNgoFuture(dynamic organizedBy) {
    final key = organizedBy is DocumentReference
        ? organizedBy.path
        : organizedBy?.toString();
    if (_ngoFuture == null || _lastOrganizedByKey != key) {
      _lastOrganizedByKey = key;
      _ngoFuture = AuthService().getCollectionData(organizedBy, 'ngo');
    }
    return _ngoFuture!;
  }

  String _formatDateRange(dynamic startRaw, dynamic endRaw) {
    final start = asDateTime(startRaw);
    final end = asDateTime(endRaw);
    final dateFormat = DateFormat.yMMMd().add_jm();
    if (start != null && end != null) {
      return '${dateFormat.format(start)} - ${dateFormat.format(end)}';
    }
    if (start != null) {
      return dateFormat.format(start);
    }
    if (end != null) {
      return 'Ends ${dateFormat.format(end)}';
    }
    return 'Date TBA';
  }

  Widget _buildOrganizerCard(Map<String, dynamic>? ngo) {
    final isVerified = ngo?['isVerified'] == true;
    final displayName = ngoDisplayName(ngo, 'NGO Name');
    final ngoUid = ngo?['uid']?.toString().trim() ?? '';

    return InkWell(
      onTap: ngoUid.isNotEmpty
          ? () {
              Navigator.push(
                context,
                createSlideRoute(NGOProfilePage(ngoId: ngoUid)),
              );
            }
          : null,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isVerified
              ? AppColors.primary.withValues(alpha: 0.15)
              : AppColors.appBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isVerified
                ? AppColors.primary.withValues(alpha: 0.25)
                : AppColors.textMain.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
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
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    isVerified
                        ? 'Verified via ${ngo?['verifiedBy'] ?? 'email'}'
                        : 'Not Verified',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVolunteerActionButton(
    Map<String, dynamic> event, {
    required bool isEventOpen,
  }) {
    final buttonStyle = ElevatedButton.styleFrom(
      backgroundColor: AppColors.secondary.withValues(alpha: 0.1),
      foregroundColor: AppColors.primary,
      elevation: 0,
      padding: const EdgeInsets.symmetric(vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

    if (!isEventOpen) {
      return ElevatedButton(
        onPressed: null,
        style: buttonStyle,
        child: const Text(
          'Event Closed',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      );
    }

    if (_applicationStream == null) {
      return ElevatedButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please sign in to join this project.')),
          );
        },
        style: buttonStyle,
        child: const Text(
          'Join',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _applicationStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return const Text('Something went wrong');
        }

        final document = snapshot.data;
        final status = (document != null && document.exists)
            ? (document.data()?['status']?.toString() ?? '')
            : '';
        final canApply =
            document == null || !document.exists || status.isEmpty;

        return ElevatedButton(
          onPressed: status == 'Approved'
              ? () {
                  Navigator.push(
                    context,
                    createSlideRoute(
                      LogHoursPage(
                        eventID: widget.uid,
                        eventTitle:
                            event['eventTitle']?.toString() ?? widget.eventTitle,
                        isFromEventDetails: true,
                      ),
                    ),
                  );
                }
              : canApply
              ? () {
                  final ngoRef = event['organizedBy'];
                  if (ngoRef is! DocumentReference) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Organizer details are unavailable for this project.',
                        ),
                      ),
                    );
                    return;
                  }
                  Navigator.push(
                    context,
                    createSlideRoute(
                      VolunteerApplicationPage(
                        eventID: widget.uid,
                        ngoRef: ngoRef,
                      ),
                    ),
                  );
                }
              : null,
          style: buttonStyle,
          child: Text(
            status == 'Approved'
                ? 'Log Hours'
                : status == 'Pending'
                ? 'Pending'
                : status == 'Rejected'
                ? 'Rejected'
                : 'Join',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        );
      },
    );
  }

  void _showDonationSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _DonationSheet(eventRef: _eventRef),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FirestoreStreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _eventStream,
      empty: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textMuted),
        ),
        body: const Center(child: Text('Project not found.')),
      ),
      builder: (eventSnapshot) {
        final event = eventSnapshot.data() ?? <String, dynamic>{};
        final rawDescription = event['eventDescription']?.toString().trim();
        final description =
            (rawDescription != null && rawDescription.isNotEmpty)
            ? rawDescription
            : 'No description available.';
        final category = (event['eventCategory']?.toString() ?? 'Uncategorized')
            .toUpperCase();

        return Scaffold(
          backgroundColor: AppColors.surface,
          body: Stack(
            children: [
              CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    expandedHeight: 250,
                    pinned: true,
                    backgroundColor: AppColors.primary.withAlpha(100),
                    iconTheme: const IconThemeData(color: AppColors.surface),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          SafeNetworkImage(
                            imageUrl: eventImageUrl(event),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                          Container(color: Colors.black.withValues(alpha: 0.1)),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Container(
                      transform: Matrix4.translationValues(0.0, -24.0, 0.0),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              const Icon(
                                Icons.menu_book,
                                color: AppColors.primary,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                category,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            event['eventTitle']?.toString() ?? 'Project Title',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _formatDateRange(
                              event['startDate'],
                              event['endDate'],
                            ),
                            style: GoogleFonts.poppins(
                              fontSize: 15.5,
                              color: AppColors.textMain,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 24),
                          RichText(
                            text: TextSpan(
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              children: [
                                const TextSpan(
                                  text: 'Location: ',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                TextSpan(
                                  text: event['eventVenue']?.toString() ?? 'N/A',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Organized by: ',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: AppColors.textMain,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          FirestoreFutureBuilder<Map<String, dynamic>?>(
                            future: _getNgoFuture(event['organizedBy']),
                            empty: _buildOrganizerCard(null),
                            errorBuilder: (_) => _buildOrganizerCard(null),
                            builder: _buildOrganizerCard,
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.appBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    children: [
                                      const Text(
                                        'Raised',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _formatter.format(
                                          asDouble(event['amountRaised']),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.appBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    children: [
                                      const Text(
                                        'Target',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _formatter.format(
                                          asDouble(event['amountTarget']),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Description',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            description,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textMuted,
                              height: 1.5,
                            ),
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
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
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
                        child: _buildVolunteerActionButton(
                          event,
                          isEventOpen:
                              event['status'] == 'Active' ||
                              event['status'] == 'Closing Soon',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final isEventOpen =
                                event['status'] == 'Active' ||
                                event['status'] == 'Closing Soon';
                            return ElevatedButton(
                              onPressed: isEventOpen
                                  ? () => _showDonationSheet(context)
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                isEventOpen ? 'Donate' : 'Event Closed',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          },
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
}

class _DonationSheet extends StatefulWidget {
  const _DonationSheet({required this.eventRef});

  final DocumentReference<Map<String, dynamic>> eventRef;

  @override
  State<_DonationSheet> createState() => _DonationSheetState();
}

class _DonationSheetState extends State<_DonationSheet> {
  final FocusNode _textFocus = FocusNode();
  final TextEditingController _textController = TextEditingController();
  String _selectedAmt = '';
  bool _isPaying = false;
  String? _errorText;

  @override
  void dispose() {
    _textFocus.dispose();
    _textController.dispose();
    super.dispose();
  }

  String _sanitizeHttpsUrl(dynamic raw) {
    if (raw is! String || raw.isEmpty) {
      return '';
    }
    return (raw.toLowerCase().startsWith('https://') && isValidHttpUrl(raw))
        ? raw
        : '';
  }

  Future<void> _paymentAction() async {
    if (_isPaying) return;

    final rawInput = _textController.text.trim();
    final amount = double.tryParse(rawInput);
    if (amount == null || !amount.isFinite || amount <= 0 || amount > 1000000) {
      setState(() {
        _errorText =
            'Please enter a valid donation amount between 0.01 and 1,000,000.';
      });
      return;
    }

    final currentUser = AuthService().currentUser;
    if (currentUser == null || currentUser.uid.isEmpty) {
      setState(() {
        _errorText = 'Please sign in to make a donation.';
      });
      return;
    }

    setState(() {
      _isPaying = true;
      _errorText = null;
    });

    try {
      final firestore = FirebaseFirestore.instance;
      final userRef = firestore.collection('users').doc(currentUser.uid);

      final eventDoc = await widget.eventRef.get();
      if (!eventDoc.exists) {
        throw Exception('Event not found.');
      }
      final eventData = eventDoc.data();
      final eventStatus = eventData?['status']?.toString() ?? '';
      if (eventStatus != 'Active' && eventStatus != 'Closing Soon') {
        throw Exception('Donations are only open for active projects.');
      }

      final rawNgoRef = eventData?['organizedBy'];
      if (rawNgoRef is! DocumentReference) {
        throw Exception('Event is missing valid organizer details.');
      }
      final ngoRef = firestore.doc(rawNgoRef.path);

      final userDoc = await userRef.get();
      if (!userDoc.exists) {
        throw Exception('User profile not found.');
      }
      final userData = userDoc.data();
      final rawName = userData?['displayName'];
      final donorName = rawName is String ? rawName : '';
      final donorAvatar = _sanitizeHttpsUrl(userData?['profileURL']);

      await firestore.collection('donations').add({
        'amount': amount,
        'eventID': widget.eventRef,
        'userID': userRef,
        'createdAt': FieldValue.serverTimestamp(),
        'currency': 'MYR',
        'status': 'Pending',
        'ngoID': ngoRef,
        'donorName': donorName,
        'donorAvatar': donorAvatar,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Donation pledge submitted! Pending payment verification.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isPaying = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Donation failed: $e')),
      );
    }
  }

  Widget _buildAmtBtn(String amt) {
    final isSelected = _selectedAmt == amt;

    return GestureDetector(
      onTap: _isPaying
          ? null
          : () {
              setState(() {
                _selectedAmt = amt;
                _textController.text = amt.replaceAll('RM', '');
                _errorText = null;
              });
            },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.05)
              : Colors.transparent,
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.gray100,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          amt,
          style: TextStyle(
            color: isSelected ? AppColors.primary : AppColors.textMain,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _textFocus.unfocus(),
      child: Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select Amount',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textMuted),
                    onPressed: _isPaying ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildAmtBtn('RM10')),
                  const SizedBox(width: 12),
                  Expanded(child: _buildAmtBtn('RM25')),
                  const SizedBox(width: 12),
                  Expanded(child: _buildAmtBtn('RM50')),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.appBg,
                  border: Border.all(
                    color: _errorText != null
                        ? AppColors.red500
                        : AppColors.gray100,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  enabled: !_isPaying,
                  onChanged: (_) {
                    setState(() {
                      _selectedAmt = '';
                      _errorText = null;
                    });
                  },
                  controller: _textController,
                  focusNode: _textFocus,
                  decoration: const InputDecoration(
                    prefixText: 'RM',
                    hintText: ' Custom Amount (RM)',
                    border: InputBorder.none,
                    hintStyle: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    color: AppColors.red500,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isPaying ? null : _paymentAction,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.textMain,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isPaying
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Pay securely',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
