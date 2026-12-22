import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:social_hub/pages/home_page.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/services/search_events.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';

class CommunityProjectsPage extends StatefulWidget {
  const CommunityProjectsPage({super.key});

  @override
  State<CommunityProjectsPage> createState() => _CommunityProjectsPageState();
}

class _CommunityProjectsPageState extends State<CommunityProjectsPage> {
  String _debouncedKeyword = '';
  bool isExtendedSearch = false;
  final List<String> filters = const [
    'All',
    'Technology',
    'Education',
    'Healthcare',
    'Environment',
    'Community Welfare',
  ];
  int _selectedFilterIndex = 0;
  final TextEditingController searchController = TextEditingController();
  Timer? _debounce;
  late Future<List<DocumentSnapshot<Map<String, dynamic>>>> _eventsFuture;

  @override
  void initState() {
    super.initState();
    _eventsFuture = _fetchEvents();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  Future<List<DocumentSnapshot<Map<String, dynamic>>>> _fetchEvents() {
    return searchEvents(_debouncedKeyword, 'title', filters[_selectedFilterIndex]);
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final normalized = value.trim();
      if (normalized == _debouncedKeyword) return;
      setState(() {
        _debouncedKeyword = normalized;
        _eventsFuture = _fetchEvents();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.appBg,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textMuted),
          titleSpacing: 0,
          title: Text(
            'Community Events',
            style: GoogleFonts.poppins(
              color: AppColors.textMain,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: Column(
          children: [
            AnimatedContainer(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    offset: const Offset(0, 4),
                    blurRadius: 10,
                  ),
                ],
              ),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOut,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.appBg,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: searchController,
                            onChanged: _onSearchChanged,
                            decoration: const InputDecoration(
                              hintText: 'Search all events...',
                              hintStyle: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 14,
                              ),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.tune),
                          color: AppColors.primary,
                          onPressed: () {
                            setState(() {
                              isExtendedSearch = !isExtendedSearch;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOut,
                    child: isExtendedSearch
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: _buildFilterOptions(),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FirestoreFutureBuilder<
                List<DocumentSnapshot<Map<String, dynamic>>>
              >(
                empty: const Center(
                  child: Text(
                    'No projects found.',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 16,
                    ),
                  ),
                ),
                loading: const Center(child: CircularProgressIndicator()),
                future: _eventsFuture,
                builder: (snapshot) {
                  return ListView.builder(
                    itemCount: snapshot.length,
                    itemBuilder: (context, index) {
                      final event = snapshot[index].data();
                      if (event == null) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        children: [
                          const SizedBox(height: 24),
                          card(
                            context,
                            event['eventTitle']?.toString() ?? 'No Title',
                            event['eventDescription']?.toString() ??
                                'No description available',
                            asDouble(event['amountRaised']),
                            asDouble(event['amountTarget']),
                            snapshot[index].id,
                            event['eventCategory']?.toString() ??
                                'Uncategorized',
                            eventImageUrl(event),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterOptions() {
    return Row(
      children: List.generate(filters.length, (index) {
        final isSelected = _selectedFilterIndex == index;

        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () {
              if (_selectedFilterIndex == index) return;
              setState(() {
                _selectedFilterIndex = index;
                _eventsFuture = _fetchEvents();
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary
                    : AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Text(
                filters[index],
                style: GoogleFonts.poppins(
                  color: isSelected ? Colors.white : AppColors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
