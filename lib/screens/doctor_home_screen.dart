/// Clinic console for doctors — caseload, prescriptions, injury cohorts.
/// Not the patient fitness app: no XP, streaks, or workout play UI.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/exercise.dart';
import '../models/injury_group.dart';
import '../models/therapy_conditions.dart';
import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../providers/care_provider.dart';
import '../providers/dummy_data.dart';
import '../providers/role_provider.dart';
import '../providers/user_profile_provider.dart';
import '../widgets/user_avatar.dart';

const _kClinic = Color(0xFF0F3D3E);
const _kClinicSoft = Color(0xFF1A5C5E);
const _kClinicBg = Color(0xFFEEF4F4);
const _kAccent = Color(0xFF2A9D8F);

class DoctorHomeScreen extends ConsumerStatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  ConsumerState<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends ConsumerState<DoctorHomeScreen> {
  int _section = 0;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final patients = ref.watch(doctorPatientsProvider).valueOrNull ?? const [];
    final filtered = patients.where((p) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return p.displayName.toLowerCase().contains(q) ||
          (p.injuryTag?.toLowerCase().contains(q) ?? false) ||
          p.email.toLowerCase().contains(q);
    }).toList(growable: false);
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final groups = ref.watch(doctorGroupsProvider).valueOrNull ?? const [];

    final pages = [
      _ClinicOverview(
        doctorName: profile?.effectiveDisplayName ?? 'Doctor',
        patientCount: patients.length,
        groupCount: groups.length,
        recentPatients: patients.take(4).toList(),
        onOpenPatients: () => setState(() => _section = 1),
        onOpenGroups: () => setState(() => _section = 2),
        onPrescribe: () => setState(() => _section = 1),
        onOpenPatient: (p) => _openCarePlan(context, p),
      ),
      _CaseloadPage(
        patients: filtered,
        search: _search,
        onSearch: (v) => setState(() => _query = v),
        onAdd: () => _openAddPatient(context),
        onOpen: (p) => _openCarePlan(context, p),
        onPrescribe: (p) => _openPrescribe(context, p),
      ),
      _CohortsPage(
        onCreate: () => _openCreateGroup(context),
      ),
      _ProtocolsPage(
        onPrescribeToPatient: (exercise) async {
          if (patients.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Add a patient before prescribing.')),
            );
            return;
          }
          await _pickPatientThenPrescribe(context, patients, exercise);
        },
      ),
      _ClinicAccountPage(
        doctorName: profile?.effectiveDisplayName ?? 'Doctor',
        email: profile?.email ?? '',
        onSignOut: () async {
          ref.read(sessionRoleProvider.notifier).state = null;
          await ref.read(authProvider.notifier).signOut();
          if (context.mounted) context.go('/auth');
        },
      ),
    ];

    return Scaffold(
      backgroundColor: _kClinicBg,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              color: _kClinic,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CLINIC CONSOLE',
                    style: TextStyle(
                      color: Color(0xFF9AD5CF),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    profile?.effectiveDisplayName ?? 'Doctor',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Assign care · Group by injury · Track compliance',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: pages[_section]),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: _kAccent.withValues(alpha: 0.18),
        selectedIndex: _section,
        onDestinationSelected: (i) => setState(() => _section = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Caseload',
          ),
          NavigationDestination(
            icon: Icon(Icons.hub_outlined),
            selectedIcon: Icon(Icons.hub_rounded),
            label: 'Cohorts',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication_rounded),
            label: 'Protocols',
          ),
          NavigationDestination(
            icon: Icon(Icons.manage_accounts_outlined),
            selectedIcon: Icon(Icons.manage_accounts_rounded),
            label: 'Account',
          ),
        ],
      ),
    );
  }

  Future<void> _pickPatientThenPrescribe(
    BuildContext context,
    List<CarePatient> patients,
    Exercise exercise,
  ) async {
    final chosen = await showModalBottomSheet<CarePatient>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          children: [
            const ListTile(
              title: Text(
                'Prescribe to…',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            for (final p in patients)
              ListTile(
                leading: UserAvatar(
                  radius: 20,
                  initials: p.initials,
                  photoUrl: p.photoUrl,
                  photoBase64: p.photoBase64,
                  avatarColorHex: p.avatarColor,
                ),
                title: Text(p.displayName),
                subtitle: Text(p.injuryTag ?? ''),
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    await _openPrescribe(context, chosen, preset: exercise);
  }

  Future<void> _openAddPatient(BuildContext context) async {
    final care = ref.read(careServiceProvider);
    final controller = TextEditingController();
    List<UserProfile> results = [];
    String? injury = kTherapyConditions.first;
    var searching = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * 0.72,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Add to caseload',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Search a patient account, set their injury, then add them.',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      decoration: InputDecoration(
                        hintText: 'Patient name',
                        filled: true,
                        fillColor: Colors.white,
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.search_rounded),
                          onPressed: () async {
                            setModal(() => searching = true);
                            results = await care
                                .searchPatients(controller.text.trim());
                            setModal(() => searching = false);
                          },
                        ),
                      ),
                      onSubmitted: (_) async {
                        setModal(() => searching = true);
                        results =
                            await care.searchPatients(controller.text.trim());
                        setModal(() => searching = false);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: injury,
                      items: [
                        for (final tag in kTherapyConditions)
                          DropdownMenuItem(value: tag, child: Text(tag)),
                      ],
                      onChanged: (v) => setModal(() => injury = v),
                      decoration: const InputDecoration(
                        labelText: 'Injury / diagnosis group',
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (searching)
                      const Center(child: CircularProgressIndicator())
                    else
                      Expanded(
                        child: results.isEmpty
                            ? const Center(
                                child: Text(
                                  'No patient accounts found.\nAsk them to create a Patient login first.',
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : ListView.builder(
                                itemCount: results.length,
                                itemBuilder: (_, i) {
                                  final p = results[i];
                                  return Card(
                                    child: ListTile(
                                      leading: UserAvatar(
                                        radius: 22,
                                        initials: p.initials,
                                        photoUrl: p.photoUrl,
                                        photoBase64: p.customPhotoBase64,
                                        avatarColorHex: p.avatarColor,
                                      ),
                                      title: Text(p.effectiveDisplayName),
                                      subtitle: Text(p.email),
                                      trailing: FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: _kAccent,
                                        ),
                                        onPressed: () async {
                                          await care.addPatient(
                                            patient: p,
                                            injuryTag: injury,
                                          );
                                          if (ctx.mounted) Navigator.pop(ctx);
                                        },
                                        child: const Text('Add'),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openCarePlan(BuildContext context, CarePatient patient) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kClinicBg,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (ctx, scroll) {
            return Consumer(
              builder: (ctx, ref, _) {
                final assignments = ref
                        .watch(patientAssignmentsProvider(patient.uid))
                        .valueOrNull ??
                    const [];
                final active =
                    assignments.where((a) => a.isActive).toList(growable: false);
                final done = assignments
                    .where((a) => !a.isActive)
                    .toList(growable: false);

                return ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        UserAvatar(
                          radius: 28,
                          initials: patient.initials,
                          photoUrl: patient.photoUrl,
                          photoBase64: patient.photoBase64,
                          avatarColorHex: patient.avatarColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                patient.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                ),
                              ),
                              Text(
                                patient.injuryTag ?? 'Unspecified injury',
                                style: const TextStyle(
                                  color: _kClinicSoft,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (patient.email.isNotEmpty)
                                Text(
                                  patient.email,
                                  style: const TextStyle(color: Colors.black54),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openPrescribe(context, patient);
                      },
                      icon: const Icon(Icons.medication_rounded),
                      label: const Text('Prescribe exercise'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _kAccent,
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Active care plan',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (active.isEmpty)
                      const _EmptyHint('No active prescriptions yet.')
                    else
                      for (final a in active)
                        _CarePlanTile(
                          title: a.exerciseName,
                          body: a.instructions.isEmpty
                              ? 'No special instructions'
                              : a.instructions,
                          meta: [
                            if (a.targetReps != null)
                              'Target ${a.targetReps} reps',
                            'By ${a.assignedByName}',
                          ].join(' · '),
                        ),
                    const SizedBox(height: 16),
                    const Text(
                      'Completed',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (done.isEmpty)
                      const _EmptyHint('Nothing marked done yet.')
                    else
                      for (final a in done.take(8))
                        _CarePlanTile(
                          title: a.exerciseName,
                          body: a.instructions,
                          meta: 'Done',
                          muted: true,
                        ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _openPrescribe(
    BuildContext context,
    CarePatient patient, {
    Exercise? preset,
  }) async {
    final exercises =
        ref.read(exercisesProvider).where((e) => e.available).toList();
    String? exerciseId = preset?.id ??
        (exercises.isEmpty ? null : exercises.first.id);
    final notes = TextEditingController();
    final reps = TextEditingController(text: '10');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (ctx, setModal) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Prescribe for ${patient.displayName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Patient will see this on their Home screen with your notes.',
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: exerciseId,
                    items: [
                      for (final e in exercises)
                        DropdownMenuItem(value: e.id, child: Text(e.name)),
                    ],
                    onChanged: (v) => setModal(() => exerciseId = v),
                    decoration: const InputDecoration(labelText: 'Protocol'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Clinical instructions',
                      hintText: 'Tempo, pain limits, sets, precautions…',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reps,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Target reps (optional)',
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: exerciseId == null
                        ? null
                        : () async {
                            final ex = exercises
                                .firstWhere((e) => e.id == exerciseId);
                            await ref.read(careServiceProvider).assignExercise(
                                  patientUid: patient.uid,
                                  exerciseId: ex.id,
                                  exerciseName: ex.name,
                                  instructions: notes.text,
                                  targetReps: int.tryParse(reps.text.trim()),
                                  injuryTag: patient.injuryTag,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${ex.name} prescribed to ${patient.displayName}',
                                  ),
                                ),
                              );
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: _kAccent,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Send to patient'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _openCreateGroup(BuildContext context) async {
    final patients = ref.read(doctorPatientsProvider).valueOrNull ?? const [];
    final name = TextEditingController();
    final desc = TextEditingController();
    String injury = kTherapyConditions.first;
    final selected = <String>{};

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * 0.78,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Create injury cohort',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Patients with the same injury can connect and compete together.',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Cohort name',
                        hintText: 'e.g. ACL – Spring cohort',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: injury,
                      items: [
                        for (final tag in kTherapyConditions)
                          DropdownMenuItem(value: tag, child: Text(tag)),
                      ],
                      onChanged: (v) {
                        if (v != null) setModal(() => injury = v);
                      },
                      decoration: const InputDecoration(labelText: 'Injury'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: desc,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Include patients',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Expanded(
                      child: patients.isEmpty
                          ? const Center(
                              child: Text('Add patients to caseload first.'),
                            )
                          : ListView.builder(
                              itemCount: patients.length,
                              itemBuilder: (_, i) {
                                final p = patients[i];
                                return CheckboxListTile(
                                  value: selected.contains(p.uid),
                                  onChanged: (v) {
                                    setModal(() {
                                      if (v == true) {
                                        selected.add(p.uid);
                                      } else {
                                        selected.remove(p.uid);
                                      }
                                    });
                                  },
                                  title: Text(p.displayName),
                                  subtitle: Text(p.injuryTag ?? ''),
                                );
                              },
                            ),
                    ),
                    FilledButton(
                      onPressed: () async {
                        if (name.text.trim().isEmpty) return;
                        await ref.read(careServiceProvider).createInjuryGroup(
                              name: name.text,
                              injuryTag: injury,
                              description: desc.text,
                              memberIds: selected.toList(),
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: _kAccent,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Create cohort'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ClinicOverview extends StatelessWidget {
  const _ClinicOverview({
    required this.doctorName,
    required this.patientCount,
    required this.groupCount,
    required this.recentPatients,
    required this.onOpenPatients,
    required this.onOpenGroups,
    required this.onPrescribe,
    required this.onOpenPatient,
  });

  final String doctorName;
  final int patientCount;
  final int groupCount;
  final List<CarePatient> recentPatients;
  final VoidCallback onOpenPatients;
  final VoidCallback onOpenGroups;
  final VoidCallback onPrescribe;
  final ValueChanged<CarePatient> onOpenPatient;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFD8EFEA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _kAccent.withValues(alpha: 0.35)),
          ),
          child: const Row(
            children: [
              Icon(Icons.medical_information_rounded, color: _kClinic),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Doctor mode — this is not the patient fitness app. Patients log in separately and only see their assigned care.',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _kClinic,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Caseload snapshot',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: _kClinic,
              ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _MetricCard(
              label: 'Patients',
              value: '$patientCount',
              onTap: onOpenPatients,
            ),
            const SizedBox(width: 12),
            _MetricCard(
              label: 'Injury cohorts',
              value: '$groupCount',
              onTap: onOpenGroups,
            ),
          ],
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onPrescribe,
          icon: const Icon(Icons.medication_rounded),
          label: const Text('Go to caseload to prescribe'),
          style: FilledButton.styleFrom(
            backgroundColor: _kAccent,
            minimumSize: const Size.fromHeight(48),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Recent patients',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: _kClinic,
          ),
        ),
        const SizedBox(height: 10),
        if (recentPatients.isEmpty)
          const _EmptyHint(
            'Your caseload is empty. Open Caseload and add a patient account.',
          )
        else
          for (final p in recentPatients)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                tileColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: UserAvatar(
                  radius: 22,
                  initials: p.initials,
                  photoUrl: p.photoUrl,
                  photoBase64: p.photoBase64,
                  avatarColorHex: p.avatarColor,
                ),
                title: Text(
                  p.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(p.injuryTag ?? 'No injury tagged'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => onOpenPatient(p),
              ),
            ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: _kClinic,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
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

class _CaseloadPage extends StatelessWidget {
  const _CaseloadPage({
    required this.patients,
    required this.search,
    required this.onSearch,
    required this.onAdd,
    required this.onOpen,
    required this.onPrescribe,
  });

  final List<CarePatient> patients;
  final TextEditingController search;
  final ValueChanged<String> onSearch;
  final VoidCallback onAdd;
  final ValueChanged<CarePatient> onOpen;
  final ValueChanged<CarePatient> onPrescribe;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Caseload',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    color: _kClinic,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Add'),
                style: FilledButton.styleFrom(backgroundColor: _kAccent),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: search,
            onChanged: onSearch,
            decoration: InputDecoration(
              hintText: 'Search caseload…',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: patients.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No patients in your caseload yet.\nAdd a patient account, then prescribe exercises.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  itemCount: patients.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final p = patients[i];
                    return Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        onTap: () => onOpen(p),
                        leading: UserAvatar(
                          radius: 24,
                          initials: p.initials,
                          photoUrl: p.photoUrl,
                          photoBase64: p.photoBase64,
                          avatarColorHex: p.avatarColor,
                        ),
                        title: Text(
                          p.displayName,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(p.injuryTag ?? 'No injury tag'),
                        trailing: IconButton(
                          tooltip: 'Prescribe',
                          onPressed: () => onPrescribe(p),
                          icon: const Icon(
                            Icons.medication_rounded,
                            color: _kAccent,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CohortsPage extends ConsumerWidget {
  const _CohortsPage({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(doctorGroupsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Injury cohorts',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    color: _kClinic,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.group_add_rounded, size: 18),
                label: const Text('New'),
                style: FilledButton.styleFrom(backgroundColor: _kAccent),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Same injury → one group. Patients in a cohort can connect and compete with each other in their app.',
            style: TextStyle(color: Colors.black54, height: 1.35),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: groups.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (list) {
              if (list.isEmpty) {
                return const Center(
                  child: Text('No cohorts yet. Create one for an injury type.'),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final g = list[i];
                  return ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: CircleAvatar(
                      backgroundColor: _kAccent.withValues(alpha: 0.15),
                      child: const Icon(Icons.hub_rounded, color: _kClinic),
                    ),
                    title: Text(
                      g.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${g.injuryTag} · ${g.memberCount} members',
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProtocolsPage extends ConsumerWidget {
  const _ProtocolsPage({required this.onPrescribeToPatient});

  final ValueChanged<Exercise> onPrescribeToPatient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercises = ref.watch(exercisesProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        const Text(
          'Exercise protocols',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 22,
            color: _kClinic,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Browse protocols to prescribe. Doctors do not train here — patients perform the exercises in their own app.',
          style: TextStyle(color: Colors.black54, height: 1.35),
        ),
        const SizedBox(height: 14),
        for (final e in exercises)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: Icon(e.icon, color: _kAccent),
              title: Text(
                e.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(e.subtitle ?? 'Rehab protocol'),
              trailing: e.available
                  ? TextButton(
                      onPressed: () => onPrescribeToPatient(e),
                      child: const Text('Prescribe'),
                    )
                  : const Text('Soon'),
            ),
          ),
      ],
    );
  }
}

class _ClinicAccountPage extends StatelessWidget {
  const _ClinicAccountPage({
    required this.doctorName,
    required this.email,
    required this.onSignOut,
  });

  final String doctorName;
  final String email;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        const Text(
          'Clinic account',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 22,
            color: _kClinic,
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          leading: const Icon(Icons.badge_rounded, color: _kClinic),
          title: Text(doctorName, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(email.isEmpty ? 'Doctor role' : email),
        ),
        const SizedBox(height: 10),
        const ListTile(
          tileColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          leading: Icon(Icons.info_outline_rounded, color: _kClinic),
          title: Text('Role'),
          subtitle: Text('Doctor / clinician console'),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: onSignOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out of clinic'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _kClinic,
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ],
    );
  }
}

class _CarePlanTile extends StatelessWidget {
  const _CarePlanTile({
    required this.title,
    required this.body,
    required this.meta,
    this.muted = false,
  });

  final String title;
  final String body;
  final String meta;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: muted ? const Color(0xFFE8EEEE) : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(body),
          ],
          const SizedBox(height: 4),
          Text(
            meta,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        text,
        style: const TextStyle(color: Colors.black54, height: 1.35),
      ),
    );
  }
}
