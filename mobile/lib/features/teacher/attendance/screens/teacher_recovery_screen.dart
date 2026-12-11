import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/verified_recovery_store.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_recovery_provider.dart';
import '../../providers/teacher_providers.dart';

class TeacherRecoveryScreen extends ConsumerWidget {
  const TeacherRecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recovery = ref.watch(teacherRecoveryProvider);
    final sessions = <String, List<VerifiedCheckIn>>{};
    for (final item in recovery.items.reversed) {
      (sessions[item.sessionId] ??= []).add(item);
    }
    for (final session in recovery.legacy.keys) {
      sessions.putIfAbsent(session, () => []);
    }
    final controller = ref.read(teacherRecoveryProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Session recovery')),
      body: RefreshIndicator(
        onRefresh: () => controller.sync(manual: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (recovery.failed)
              const Text(
                'Could not read or update stored attendance. Try again while the device is unlocked.',
              ),
            if (sessions.isEmpty && !recovery.failed)
              const Text('No Bluetooth check-ins are stored on this device.'),
            if (recovery.syncing) const LinearProgressIndicator(),
            OutlinedButton.icon(
              onPressed: recovery.syncing
                  ? null
                  : () => controller.sync(manual: true),
              icon: const Icon(Icons.sync),
              label: const Text('Retry synchronization'),
            ),
            for (final entry in sessions.entries)
              _RecoverySession(
                sessionId: entry.key,
                items: entry.value,
                legacyCount: recovery.legacy[entry.key] ?? 0,
                currentNonce: recovery.currentNonce,
              ),
          ],
        ),
      ),
    );
  }
}

class _RecoverySession extends ConsumerWidget {
  const _RecoverySession({
    required this.sessionId,
    required this.items,
    required this.currentNonce,
    required this.legacyCount,
  });

  final String sessionId;
  final List<VerifiedCheckIn> items;
  final String? currentNonce;
  final int legacyCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remote = ref.watch(recoveredSessionDetailsProvider(sessionId));
    final session = remote.asData?.value;
    final assignment = teacherMap(session?['classSubject']);
    final stored = items.firstOrNull;
    final subject = teacherString(
      teacherMap(assignment['subject'])['name'],
      stored?.subjectName ?? 'Attendance session',
    );
    final className = teacherString(
      teacherMap(assignment['schoolClass'])['name'],
      stored?.className ?? '',
    );
    final started = session?['startsAt'] ?? stored?.startsAt;
    final confirmed = items
        .where((item) => item.status == RecoveryStatus.confirmed)
        .length;
    final pending = items.where((item) => item.needsSync).length;
    final rejected = items
        .where((item) => item.status == RecoveryStatus.rejected)
        .length;
    final review = items
        .where((item) => item.status == RecoveryStatus.requiresReview)
        .length;
    final attempts =
        items.map((item) => item.lastAttempt).whereType<DateTime>().toList()
          ..sort();
    final expires = DateTime.tryParse(teacherString(session?['expiresAt']));
    final canResume =
        session?['status'] == 'ACTIVE' &&
        expires != null &&
        expires.isAfter(DateTime.now());

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TeacherSurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(subject, style: Theme.of(context).textTheme.titleMedium),
            if (className.isNotEmpty) Text(className),
            if (started != null)
              Text('${teacherDate(started)} · ${teacherTime(started)}'),
            Text(
              remote.isLoading
                  ? 'Checking session status…'
                  : session == null
                  ? 'Server session status unavailable'
                  : 'Server status: ${teacherDisplayName(teacherString(session['status']))}',
            ),
            const SizedBox(height: 10),
            if (items.isNotEmpty)
              LinearProgressIndicator(
                value: confirmed / items.length,
                semanticsLabel: 'Server confirmed',
                semanticsValue: '$confirmed of ${items.length}',
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                Chip(label: Text('${items.length} locally accepted')),
                Chip(label: Text('$confirmed confirmed')),
                Chip(label: Text('$pending pending')),
                if (review > 0) Chip(label: Text('$review require review')),
                Chip(label: Text('$rejected rejected')),
              ],
            ),
            if (legacyCount > 0)
              Text(
                canResume
                    ? '$legacyCount legacy check-ins · Resume the session to review and save the roster.'
                    : '$legacyCount legacy check-ins · The register may need manual review.',
              ),
            if (attempts.isNotEmpty)
              Text(
                'Last attempt: ${teacherDate(attempts.last)} · ${teacherTime(attempts.last)}',
              ),
            Wrap(
              spacing: 8,
              children: [
                if (canResume)
                  FilledButton(
                    onPressed: () =>
                        context.push('/teacher/attendance/active/$sessionId'),
                    child: const Text('Resume session'),
                  ),
                if (pending + rejected + review > 0)
                  TextButton(
                    onPressed: () => _showRecords(context),
                    child: const Text('View unresolved records'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showRecords(BuildContext context) {
    final unresolved = items.where(
      (item) => item.status != RecoveryStatus.confirmed,
    );
    final roster = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(teacherSessionRosterProvider(sessionId)).asData?.value;
    final names = <String, String>{
      for (final entry in teacherMaps(roster?['roster']))
        teacherString(teacherMap(entry['student'])['id']): teacherString(
          teacherMap(entry['student'])['fullName'],
        ),
    };
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Unresolved check-ins',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final item in unresolved)
            ListTile(
              leading: Icon(
                item.status == RecoveryStatus.rejected
                    ? Icons.error_outline
                    : Icons.sync,
              ),
              title: Text(names[item.proof['studentId']] ?? 'Student check-in'),
              subtitle: Text(
                item.nonce == currentNonce
                    ? 'Synchronizing'
                    : switch (item.status) {
                        RecoveryStatus.rejected =>
                          'Rejected by server · Review attendance in the register',
                        RecoveryStatus.requiresReview =>
                          'Requires review · Check the attendance register',
                        RecoveryStatus.retry => 'Retry scheduled',
                        _ => 'Pending synchronization',
                      },
              ),
              trailing: Text(
                teacherTime(
                  DateTime.fromMillisecondsSinceEpoch(
                    (item.proof['issuedAt'] as int? ?? 0) * 1000,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
