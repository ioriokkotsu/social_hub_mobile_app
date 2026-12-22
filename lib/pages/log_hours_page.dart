import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/admin/admin_ops.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';

class _JoinedProject {
  final String id;
  final String title;
  final DateTime? startDate;
  final DateTime? endDate;

  const _JoinedProject({
    required this.id,
    required this.title,
    this.startDate,
    this.endDate,
  });
}

class LogHoursPage extends StatefulWidget {
  final String eventID;
  final String eventTitle;
  final bool? isFromEventDetails;

  const LogHoursPage({
    super.key,
    required this.eventID,
    required this.eventTitle,
    this.isFromEventDetails = false,
  });

  @override
  State<LogHoursPage> createState() => _LogHoursPageState();
}

class _LogHoursPageState extends State<LogHoursPage> {
  static const int _maxTaskLength = 1000;

  String? _selectedEventId;
  DateTime? _selectedEventStartDate;
  DateTime? _selectedEventEndDate;
  final Map<String, DateTime?> _projectStartDates = {};
  final Map<String, DateTime?> _projectEndDates = {};
  final TextEditingController _hoursController = TextEditingController();
  final TextEditingController _taskController = TextEditingController();
  DateTime _dateTime = DateTime.now();
  bool _isSubmitting = false;
  Future<List<_JoinedProject>>? _joinedProjectsFuture;

  bool get _isProjectLocked =>
      widget.isFromEventDetails == true || widget.eventID.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_isProjectLocked) {
      _selectedEventId = widget.eventID.trim();
      _loadLockedEventDates(_selectedEventId!);
    } else {
      _joinedProjectsFuture = _loadJoinedProjects();
    }
  }

  @override
  void dispose() {
    _hoursController.dispose();
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _loadLockedEventDates(String eventId) async {
    if (eventId.isEmpty) return;
    try {
      final eventDoc = await FirebaseFirestore.instance
          .collection('communityEvents')
          .doc(eventId)
          .get();
      if (!mounted || !eventDoc.exists) return;
      final data = eventDoc.data();
      final startDate = asDateTime(data?['startDate']);
      final endDate = asDateTime(data?['endDate']);
      setState(() {
        _projectStartDates[eventId] = startDate;
        _projectEndDates[eventId] = endDate;
        _selectedEventStartDate = startDate;
        _selectedEventEndDate = endDate;
      });
    } catch (_) {
      // Fall back to maxDate-only bounding if metadata fetch fails.
    }
  }

  Future<List<_JoinedProject>> _loadJoinedProjects() async {
    final currentUser = AuthService().currentUser;
    if (currentUser == null || currentUser.uid.isEmpty) {
      return const [];
    }

    final firestore = FirebaseFirestore.instance;
    final userRef = firestore.collection('users').doc(currentUser.uid);
    final appsSnapshot = await firestore
        .collection('volunteerApplication')
        .where('userID', isEqualTo: userRef)
        .where('status', isEqualTo: 'Approved')
        .get();

    if (appsSnapshot.docs.isEmpty) {
      return const [];
    }

    final projects = <_JoinedProject>[];
    final seenIds = <String>{};

    for (final appDoc in appsSnapshot.docs) {
      final rawRef = appDoc.data()['eventID'];
      if (rawRef is! DocumentReference) {
        continue;
      }
      final eventRef = firestore.doc(rawRef.path);
      if (seenIds.contains(eventRef.id)) {
        continue;
      }
      seenIds.add(eventRef.id);

      final eventDoc = await eventRef.get();
      if (!eventDoc.exists) {
        continue;
      }
      final eventData = eventDoc.data();
      final title = eventData?['eventTitle']?.toString().trim();
      final startDate = asDateTime(eventData?['startDate']);
      final endDate = asDateTime(eventData?['endDate']);
      _projectStartDates[eventRef.id] = startDate;
      _projectEndDates[eventRef.id] = endDate;

      projects.add(
        _JoinedProject(
          id: eventRef.id,
          title: (title != null && title.isNotEmpty) ? title : eventRef.id,
          startDate: startDate,
          endDate: endDate,
        ),
      );
    }

    if (mounted &&
        (_selectedEventId == null || _selectedEventId!.isEmpty) &&
        projects.isNotEmpty) {
      setState(() {
        _selectedEventId = projects.first.id;
        _selectedEventStartDate = projects.first.startDate;
        _selectedEventEndDate = projects.first.endDate;
      });
    }

    return projects;
  }

  DateTime _effectiveMaxDate(DateTime? endDate) {
    final nowPlusOneDay = DateTime.now().add(const Duration(days: 1));
    final endPlusOneDay = endDate?.add(const Duration(days: 1));
    if (endPlusOneDay != null && endPlusOneDay.isBefore(nowPlusOneDay)) {
      return endPlusOneDay;
    }
    return nowPlusOneDay;
  }

  void _showDatePicker() {
    final maxDate = _effectiveMaxDate(_selectedEventEndDate);
    DateTime? minDate = _selectedEventStartDate?.subtract(
      const Duration(days: 1),
    );
    if (minDate != null && minDate.isAfter(maxDate)) {
      minDate = maxDate;
    }

    DateTime initialDate = _dateTime;
    if (initialDate.isAfter(maxDate)) {
      initialDate = maxDate;
    }
    if (minDate != null && initialDate.isBefore(minDate)) {
      initialDate = minDate;
    }

    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext context) => Container(
        height: 216,
        padding: const EdgeInsets.only(top: 6.0),
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        color: CupertinoColors.systemBackground.resolveFrom(context),
        child: SafeArea(
          top: false,
          child: CupertinoDatePicker(
            use24hFormat: true,
            mode: CupertinoDatePickerMode.dateAndTime,
            minimumDate: minDate,
            maximumDate: maxDate,
            initialDateTime: initialDate,
            onDateTimeChanged: (DateTime newDateTime) {
              setState(() {
                _dateTime = newDateTime;
              });
            },
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    final currentUser = AuthService().currentUser;
    if (currentUser == null || currentUser.uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Please sign in to log volunteer hours.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final eventId = _isProjectLocked
        ? widget.eventID.trim()
        : (_selectedEventId ?? '').trim();
    if (eventId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Please select a project first.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final hours = int.tryParse(_hoursController.text.trim()) ?? 0;
    if (hours < 1 || hours > 500) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Please enter hours between 1 and 500.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final nowPlusOneDay = DateTime.now().add(const Duration(days: 1));
    if (_dateTime.isAfter(nowPlusOneDay)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Log date cannot be more than 1 day in the future.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final endDate = _projectEndDates[eventId] ?? _selectedEventEndDate;
    if (endDate != null &&
        _dateTime.isAfter(endDate.add(const Duration(days: 1)))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Log date cannot be after the project end date.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final startDate = _projectStartDates[eventId] ?? _selectedEventStartDate;
    if (startDate != null &&
        _dateTime.isBefore(startDate.subtract(const Duration(days: 1)))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Log date cannot be before the project start date.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    final task = _taskController.text.trim();
    if (task.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Please describe the tasks you completed.'),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }
    if (task.length > _maxTaskLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text(
            'Task description must be $_maxTaskLength characters or fewer.',
          ),
          backgroundColor: AppColors.red500,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final firestore = FirebaseFirestore.instance;
      await submitLogHours(
        firestore.collection('users').doc(currentUser.uid),
        firestore.collection('communityEvents').doc(eventId),
        hours,
        task,
        _dateTime,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text(
            'Log hours submitted successfully! Awaiting approval.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text('Failed to submit log hours: $e'),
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
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textMuted),
        title: Text(
          'Log Volunteer Hours',
          style: GoogleFonts.poppins(
            color: AppColors.textMain,
            fontSize: 20,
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
                _buildLabel(_isProjectLocked ? 'Project' : 'Select Project'),
                _buildProjectSelector(),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Date and Time'),
                          InkWell(
                            onTap: _isSubmitting ? null : _showDatePicker,
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                color: AppColors.appBg,
                                border: Border.all(color: AppColors.gray100),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${_dateTime.day}-${_dateTime.month}-${_dateTime.year}, ${_dateTime.hour}:${_dateTime.minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.calendar_today_outlined,
                                    color: AppColors.textMuted,
                                    size: 16,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Hours Spent'),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.appBg,
                              border: Border.all(color: AppColors.gray100),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                              controller: _hoursController,
                              enabled: !_isSubmitting,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'e.g. 4',
                                border: InputBorder.none,
                                hintStyle: TextStyle(
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.normal,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                _buildLabel('Tasks Completed'),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.appBg,
                    border: Border.all(color: AppColors.gray100),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _taskController,
                    enabled: !_isSubmitting,
                    maxLines: 4,
                    maxLength: _maxTaskLength,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Briefly describe what you worked on...',
                      border: InputBorder.none,
                      hintStyle: TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.gray100)),
            ),
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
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
                      'Submit for Approval',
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

  Widget _buildProjectSelector() {
    if (_isProjectLocked) {
      final title = widget.eventTitle.trim().isNotEmpty
          ? widget.eventTitle.trim()
          : 'Selected Project';
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.appBg,
          border: Border.all(color: AppColors.gray100),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.event_outlined,
              size: 18,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMain,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return FutureBuilder<List<_JoinedProject>>(
      future: _joinedProjectsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.appBg,
              border: Border.all(color: AppColors.gray100),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Loading joined projects...',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
          );
        }

        if (snapshot.hasError) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.appBg,
              border: Border.all(color: AppColors.red500),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Failed to load joined projects.',
              style: TextStyle(fontSize: 14, color: AppColors.red500),
            ),
          );
        }

        final projects = snapshot.data ?? const <_JoinedProject>[];
        if (projects.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.appBg,
              border: Border.all(color: AppColors.gray100),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'No joined projects found.',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
          );
        }

        final hasMatch = projects.any((p) => p.id == _selectedEventId);
        final selectedValue = hasMatch ? _selectedEventId : projects.first.id;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.appBg,
            border: Border.all(color: AppColors.gray100),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: selectedValue,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textMain,
              ),
              items: projects.map((project) {
                return DropdownMenuItem<String>(
                  value: project.id,
                  child: Text(project.title, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: _isSubmitting
                  ? null
                  : (value) {
                      setState(() {
                        _selectedEventId = value;
                        _selectedEventStartDate = value != null
                            ? _projectStartDates[value]
                            : null;
                        _selectedEventEndDate = value != null
                            ? _projectEndDates[value]
                            : null;
                      });
                    },
            ),
          ),
        );
      },
    );
  }
}
