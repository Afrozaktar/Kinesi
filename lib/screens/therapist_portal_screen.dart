import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/friend.dart';
import '../providers/dashboard_stats_provider.dart';
import '../providers/dummy_data.dart';
import '../providers/social_provider.dart';
import '../providers/user_profile_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/user_avatar.dart';

/// Therapist-style portal UI. Patients are your connected friends —
/// same social data, no new backend.
class TherapistPortalScreen extends ConsumerStatefulWidget {
  const TherapistPortalScreen({super.key});

  @override
  ConsumerState<TherapistPortalScreen> createState() =>
      _TherapistPortalScreenState();
}

class _TherapistPortalScreenState extends ConsumerState<TherapistPortalScreen> {
  int _section = 1; // Patients selected by default (matches mockup)
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final friends = ref.watch(friendsProvider).valueOrNull ?? const [];
    final filtered = friends.where((f) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      final tags = f.conditionTags.join(' ').toLowerCase();
      return f.displayName.toLowerCase().contains(q) || tags.contains(q);
    }).toList(growable: false);

    final body = switch (_section) {
      0 => const _DashboardPane(),
      1 => _PatientsPane(
          patients: filtered,
          search: _search,
          onSearch: (v) => setState(() => _query = v),
          onAdd: () => context.push('/friends'),
          onOpen: (uid) => context.push('/user/$uid'),
        ),
      2 => const _LibraryPane(),
      3 => const _PlaceholderPane(
          title: 'Appointments',
          message: 'Schedule and review sessions here. Coming soon.',
          icon: Icons.calendar_month_rounded,
        ),
      4 => const _PlaceholderPane(
          title: 'Messages',
          message: 'Secure patient messages will appear here. Coming soon.',
          icon: Icons.chat_bubble_outline_rounded,
        ),
      _ => _SettingsPane(onExit: () => context.go('/profile')),
    };

    if (wide) {
      return Scaffold(
        backgroundColor: const Color(0xFFF4F7FC),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _Sidebar(
                  selected: _section,
                  onSelect: (i) => setState(() => _section = i),
                  onBack: () => context.go('/profile'),
                ),
                const SizedBox(width: 16),
                Expanded(child: body),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E4A8C),
        foregroundColor: Colors.white,
        title: const Text('Gamified Fit'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/profile'),
        ),
      ),
      drawer: Drawer(
        backgroundColor: const Color(0xFF1E4A8C),
        child: SafeArea(
          child: _SidebarContent(
            selected: _section,
            onSelect: (i) {
              setState(() => _section = i);
              Navigator.of(context).pop();
            },
            onBack: () {
              Navigator.of(context).pop();
              context.go('/profile');
            },
          ),
        ),
      ),
      body: body,
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selected,
    required this.onSelect,
    required this.onBack,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: const Color(0xFF1E4A8C),
        borderRadius: BorderRadius.circular(28),
      ),
      child: _SidebarContent(
        selected: selected,
        onSelect: onSelect,
        onBack: onBack,
      ),
    );
  }
}

class _SidebarContent extends StatelessWidget {
  const _SidebarContent({
    required this.selected,
    required this.onSelect,
    required this.onBack,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onBack;

  static const _items = [
    (Icons.home_rounded, 'Dashboard'),
    (Icons.person_rounded, 'Patients'),
    (Icons.menu_book_rounded, 'Exercise Library'),
    (Icons.calendar_month_rounded, 'Appointments'),
    (Icons.chat_bubble_rounded, 'Messages'),
    (Icons.settings_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.eco_rounded, color: Color(0xFF22C58B)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Gamified Fit',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          for (var i = 0; i < _items.length; i++) ...[
            _NavItem(
              icon: _items[i].$1,
              label: _items[i].$2,
              selected: selected == i,
              onTap: () => onSelect(i),
            ),
            const SizedBox(height: 6),
          ],
          const Spacer(),
          TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white70),
            label: const Text(
              'Patient app',
              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          const Icon(Icons.spa_rounded, color: Color(0xFF3DDC97), size: 36),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF2F6BFF) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 14,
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

class _PatientsPane extends StatelessWidget {
  const _PatientsPane({
    required this.patients,
    required this.search,
    required this.onSearch,
    required this.onAdd,
    required this.onOpen,
  });

  final List<Friend> patients;
  final TextEditingController search;
  final ValueChanged<String> onSearch;
  final VoidCallback onAdd;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: Text(
              'My Patients',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1B2A4A),
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
            child: TextField(
              controller: search,
              onChanged: onSearch,
              decoration: InputDecoration(
                hintText: 'Search patients...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: const Color(0xFFF2F5FA),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: patients.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No patients yet.\nAdd friends from Community and they will show up here.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: const Color(0xFF7B879C),
                            ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                    itemCount: patients.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final p = patients[i];
                      final condition = p.conditionTags.isNotEmpty
                          ? p.conditionTags.first
                          : 'General physiotherapy';
                      return Material(
                        color: const Color(0xFFF7F9FC),
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          onTap: () => onOpen(p.uid),
                          borderRadius: BorderRadius.circular(18),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                UserAvatar(
                                  radius: 26,
                                  initials: p.initials,
                                  photoUrl: p.photoUrl,
                                  photoBase64: p.photoBase64,
                                  avatarColorHex: p.avatarColor,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                          color: Color(0xFF1B2A4A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        condition,
                                        style: const TextStyle(
                                          color: Color(0xFF7B879C),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Color(0xFF9AA3B2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: FilledButton(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text('+ Add Patient'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardPane extends ConsumerWidget {
  const _DashboardPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider).valueOrNull ?? const [];
    final stats = ref.watch(dashboardStatsProvider);
    final profile = ref.watch(userProfileProvider).valueOrNull;

    return _PaneShell(
      title: 'Dashboard',
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              _DashCard(
                label: 'Patients',
                value: '${friends.length}',
                icon: Icons.groups_rounded,
              ),
              const SizedBox(width: 12),
              _DashCard(
                label: 'Your sessions',
                value: '${profile?.workoutsCount ?? stats.totalWorkouts}',
                icon: Icons.fitness_center_rounded,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _DashCard(
                label: 'Your points',
                value: '${profile?.totalPoints ?? 0}',
                icon: Icons.stars_rounded,
              ),
              const SizedBox(width: 12),
              _DashCard(
                label: 'Day streak',
                value: '${stats.currentStreak}',
                icon: Icons.local_fire_department_rounded,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Open Patients to review connected athletes and their rehab focus.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class _DashCard extends StatelessWidget {
  const _DashCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F5FA),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.accent),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _LibraryPane extends ConsumerWidget {
  const _LibraryPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercises = ref.watch(exercisesProvider);
    return _PaneShell(
      title: 'Exercise Library',
      child: ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: exercises.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final e = exercises[i];
          return ListTile(
            tileColor: const Color(0xFFF7F9FC),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            leading: Icon(e.icon, color: AppColors.accent),
            title: Text(
              e.name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(e.subtitle ?? ''),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: e.available
                ? () => context.push('/exercise/${e.id}/detail')
                : null,
          );
        },
      ),
    );
  }
}

class _SettingsPane extends StatelessWidget {
  const _SettingsPane({required this.onExit});

  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return _PaneShell(
      title: 'Settings',
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          ListTile(
            leading: const Icon(Icons.person_outline_rounded),
            title: const Text('Open patient profile'),
            onTap: onExit,
          ),
          ListTile(
            leading: const Icon(Icons.group_outlined),
            title: const Text('Manage connections'),
            onTap: () => context.go('/friends'),
          ),
        ],
      ),
    );
  }
}

class _PlaceholderPane extends StatelessWidget {
  const _PlaceholderPane({
    required this.title,
    required this.message,
    required this.icon,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return _PaneShell(
      title: title,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: AppColors.accent.withValues(alpha: 0.7)),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaneShell extends StatelessWidget {
  const _PaneShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1B2A4A),
                  ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
