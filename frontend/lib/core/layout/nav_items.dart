import 'package:flutter/material.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.path, {this.phase, this.adminOnly = false});

  final String label;
  final IconData icon;
  final String path;

  /// Build phase in which the screen becomes functional (null = already live).
  final int? phase;

  /// Only shown to users whose role == 'admin'.
  final bool adminOnly;
}

class NavGroup {
  const NavGroup(this.title, this.items);

  final String title;
  final List<NavItem> items;
}

const navGroups = <NavGroup>[
  NavGroup('Overview', [NavItem('Dashboard', Icons.grid_view_rounded, '/')]),
  NavGroup('Assessments', [
    NavItem('Personality', Icons.person_outline, '/personality'),
    NavItem('Skills', Icons.star_outline_rounded, '/skills'),
    NavItem('Interests', Icons.favorite_border, '/interests'),
    NavItem('Mock interview', Icons.mic_none_rounded, '/interview'),
  ]),
  NavGroup('Results', [
    NavItem('Career matches', Icons.work_outline, '/careers'),
    NavItem('Compare careers', Icons.compare_arrows_rounded, '/compare'),
    NavItem('Skill gaps', Icons.bar_chart_rounded, '/gaps'),
    NavItem('Learning roadmap', Icons.alt_route_rounded, '/roadmap'),
    NavItem('My analytics', Icons.insights_rounded, '/analytics'),
    NavItem('Reports', Icons.description_outlined, '/reports'),
  ]),
  NavGroup('Tools', [
    NavItem('Career Coach', Icons.smart_toy_outlined, '/coach'),
    NavItem('Daily Digest', Icons.auto_stories_outlined, '/digest'),
    NavItem('Resume Builder', Icons.description_outlined, '/resume'),
    NavItem('Study Timer', Icons.timer_outlined, '/study'),
    NavItem('Achievements', Icons.emoji_events_outlined, '/achievements'),
  ]),
  NavGroup('Explore', [
    NavItem('Internships', Icons.work_outline_rounded, '/internships'),
    NavItem('Mentors', Icons.handshake_outlined, '/mentors'),
    NavItem('Events', Icons.event_outlined, '/events'),
    NavItem('Certifications', Icons.verified_outlined, '/certifications'),
    NavItem('Market insights', Icons.trending_up_rounded, '/insights'),
    NavItem('Scholarships', Icons.school_outlined, '/scholarships'),
    NavItem('Universities', Icons.account_balance_outlined, '/universities'),
  ]),
  NavGroup('Extras', [NavItem('Numerology', Icons.pin_outlined, '/numerology')]),
  NavGroup('Account', [
    NavItem('Profile', Icons.person_pin_rounded, '/profile'),
    NavItem('Settings', Icons.settings_outlined, '/settings'),
  ]),
  NavGroup('Admin', [
    NavItem('Admin dashboard', Icons.dashboard_rounded, '/admin', adminOnly: true),
    NavItem('Manage users', Icons.supervisor_account_rounded, '/admin/users', adminOnly: true),
    NavItem('Manage careers', Icons.library_books_rounded, '/admin/careers', adminOnly: true),
  ]),
];

List<NavItem> get allNavItems => [for (final g in navGroups) ...g.items];

/// Bottom bar on phones: the five most-used destinations, the last one opens "More".
const bottomNavPaths = ['/', '/personality', '/careers', '/interview'];
