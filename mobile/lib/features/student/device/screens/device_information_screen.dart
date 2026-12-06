import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';

class DeviceInformationScreen extends ConsumerStatefulWidget {
  const DeviceInformationScreen({super.key});

  @override
  ConsumerState<DeviceInformationScreen> createState() =>
      _DeviceInformationScreenState();
}

class _DeviceInformationScreenState
    extends ConsumerState<DeviceInformationScreen> {
  bool busy = false;

  Future<void> submit({required bool replacement}) async {
    String? reason;
    if (replacement) {
      reason = await showDialog<String>(
        context: context,
        builder: (context) => const _ReplacementReasonDialog(),
      );
      if (reason == null || !mounted) return;
    }

    setState(() => busy = true);
    try {
      final id = await SecureStorageService().deviceIdentifier();
      if (!mounted) return;
      final repository = ref.read(studentRepositoryProvider);
      if (replacement) {
        await repository.requestReplacement(id, reason!);
      } else {
        await repository.registerDevice(id);
      }
      if (mounted) {
        ref.invalidate(deviceProvider);
        showStudentSnackBar(
          context,
          message: replacement
              ? 'Replacement request submitted for administrator review.'
              : 'Registration submitted for administrator review.',
          isSuccess: true,
        );
      }
    } catch (error) {
      if (mounted) {
        showStudentSnackBar(
          context,
          message: studentFriendlyError(
            error,
            'Unable to submit your device request. Check your connection and try again.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return StudentAsyncPage(
      value: ref.watch(deviceProvider),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 3)),
      onRefresh: () async => ref.invalidate(deviceProvider),
      builder: (data) {
        final active = studentMap(data['activeDevice']);
        final pending = studentMap(data['pendingDevice']);
        final device = active.isNotEmpty ? active : pending;
        final isApproved = active.isNotEmpty;
        final isPending = pending.isNotEmpty;

        final (statusTitle, statusDesc, statusColor, statusBg, statusIcon) =
            isApproved
            ? (
                'Approved attendance device',
                'This device is approved for marking Bluetooth attendance.',
                palette.success,
                palette.green,
                Icons.verified_user_rounded,
              )
            : isPending
            ? (
                'Approval pending',
                'Your registration is awaiting administrator review.',
                palette.warning,
                palette.amber,
                Icons.schedule_rounded,
              )
            : (
                'No device registered',
                'Register this phone to mark attendance via Bluetooth.',
                palette.textSecondary,
                palette.field,
                Icons.phonelink_setup_rounded,
              );

        return StudentPage(
          title: 'Registered device',
          subtitle: 'Attendance device security',
          showBack: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudentSurfaceCard(
                padding: const EdgeInsets.all(18),
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(statusIcon, color: statusColor, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                statusTitle,
                                style: StudentTypography.cardTitle.copyWith(
                                  fontSize: 16,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                statusDesc,
                                style: StudentTypography.secondaryInfo.copyWith(
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (device.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      const SizedBox(height: 14),
                      if (device['identifierSuffix'] != null)
                        _DeviceDetailLine(
                          label: 'Device identifier',
                          value: '•••• ${device['identifierSuffix']}',
                        ),
                      if (device['registeredAt'] != null)
                        _DeviceDetailLine(
                          label: 'Registered on',
                          value: studentDate(device['registeredAt']),
                        ),
                      if (device['reviewedAt'] != null)
                        _DeviceDetailLine(
                          label: 'Reviewed on',
                          value: studentDate(device['reviewedAt']),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              StudentSurfaceCard(
                padding: const EdgeInsets.all(14),
                color: palette.lightBlue,
                borderColor: palette.info.withValues(alpha: 0.25),
                elevated: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 19,
                      color: palette.info,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Each student account can only use one approved device at a time. Switching phones requires an administrator-approved replacement.',
                        style: StudentTypography.secondaryInfo.copyWith(
                          color: palette.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              if (device.isEmpty)
                FilledButton.icon(
                  onPressed: busy ? null : () => submit(replacement: false),
                  icon: const Icon(Icons.phonelink_lock_rounded),
                  label: Text(busy ? 'Submitting…' : 'Register this device'),
                ),
              if (isApproved)
                OutlinedButton.icon(
                  onPressed: busy ? null : () => submit(replacement: true),
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: Text(
                    busy
                        ? 'Submitting…'
                        : 'Request replacement with this device',
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DeviceDetailLine extends StatelessWidget {
  const _DeviceDetailLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: StudentTypography.secondaryInfo.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplacementReasonDialog extends StatefulWidget {
  const _ReplacementReasonDialog();

  @override
  State<_ReplacementReasonDialog> createState() =>
      _ReplacementReasonDialogState();
}

class _ReplacementReasonDialogState extends State<_ReplacementReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return AlertDialog(
      title: const Text('Request device replacement'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tell your institution administrator why you need to register this device.',
                style: StudentTypography.body.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _controller,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Reason (at least 3 characters)',
                  hintText: 'e.g. Switched to a new phone',
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.length < 3) {
                    return 'Enter a reason with at least 3 characters.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Submit request'),
        ),
      ],
    );
  }
}
