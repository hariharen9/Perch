import 'package:flutter/material.dart';

import '../models/house.dart';

/// Visual language for the house-hunting pipeline. Statuses carry a color,
/// icon, and human explanation everywhere they appear.
extension HouseStatusStyle on HouseStatus {
  String get label => switch (this) {
    HouseStatus.saved => 'Saved',
    HouseStatus.contacted => 'Contacted',
    HouseStatus.tourBooked => 'Tour booked',
    HouseStatus.visited => 'Visited',
    HouseStatus.offerMade => 'Offer made',
    HouseStatus.passed => 'Passed',
  };

  /// Compact label used inside the five-step progress tracker.
  String get stepLabel => switch (this) {
    HouseStatus.saved => 'Saved',
    HouseStatus.contacted => 'Contacted',
    HouseStatus.tourBooked => 'Tour',
    HouseStatus.visited => 'Visited',
    HouseStatus.offerMade => 'Offer',
    HouseStatus.passed => 'Passed',
  };

  String get blurb => switch (this) {
    HouseStatus.saved => 'On your shortlist',
    HouseStatus.contacted => 'You\'ve reached out',
    HouseStatus.tourBooked => 'A visit is lined up',
    HouseStatus.visited => 'You\'ve seen it in person',
    HouseStatus.offerMade => 'Your offer is on the table',
    HouseStatus.passed => 'Not the one for you',
  };

  IconData get icon => switch (this) {
    HouseStatus.saved => Icons.bookmark_outline_rounded,
    HouseStatus.contacted => Icons.forum_outlined,
    HouseStatus.tourBooked => Icons.event_available_rounded,
    HouseStatus.visited => Icons.fact_check_outlined,
    HouseStatus.offerMade => Icons.handshake_outlined,
    HouseStatus.passed => Icons.do_not_disturb_alt_rounded,
  };

  Color get color => switch (this) {
    HouseStatus.saved => const Color(0xFF3A6582),
    HouseStatus.contacted => const Color(0xFF986515),
    HouseStatus.tourBooked => const Color(0xFFB9552E),
    HouseStatus.visited => const Color(0xFF6650A4),
    HouseStatus.offerMade => const Color(0xFF1F7A4D),
    HouseStatus.passed => const Color(0xFF726C63),
  };

  Color get softColor => switch (this) {
    HouseStatus.saved => const Color(0xFFE7F0F6),
    HouseStatus.contacted => const Color(0xFFFBF0D8),
    HouseStatus.tourBooked => const Color(0xFFFBE7DD),
    HouseStatus.visited => const Color(0xFFEEEAF8),
    HouseStatus.offerMade => const Color(0xFFE1F2E8),
    HouseStatus.passed => const Color(0xFFEDE9E3),
  };
}

/// The five active stages shown in the progress tracker. [passed] is a
/// deliberate side-exit, not a stage in the journey.
const List<HouseStatus> kPipelineStatuses = <HouseStatus>[
  HouseStatus.saved,
  HouseStatus.contacted,
  HouseStatus.tourBooked,
  HouseStatus.visited,
  HouseStatus.offerMade,
];
