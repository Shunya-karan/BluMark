import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../providers/student_providers.dart';

class StudentDeviceSetupScreen extends ConsumerStatefulWidget {
  const StudentDeviceSetupScreen({
    super.key,
    this.mismatch,
    this.requestReplacement,
  });

  final String? mismatch;
  final Future<void> Function(String reason)? requestReplacement;

  @override
  ConsumerState<StudentDeviceSetupScreen> createState() =>
      _StudentDeviceSetupScreenState();
}

class _StudentDeviceSetupScreenState
    extends ConsumerState<StudentDeviceSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _busy = false;
  bool _submitted = false;
  String? _error;
  String? _status;

  bool get _isRegistration => widget.mismatch == null;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _status = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_isRegistration && !_formKey.currentState!.validate()) return;
    await _run(() async {
      if (_isRegistration) {
        final repository = ref.read(studentRepositoryProvider);
        final identifier = await SecureStorageService().deviceIdentifier();
        if (!mounted) return;
        await repository.registerDevice(identifier);
      } else {
        try {
          await widget.requestReplacement!(_reason.text.trim());
        } on ApiException catch (error) {
          if (error.statusCode != 409 ||
              (error.deviceSetup != 'registration' &&
                  error.message != 'No active device is registered.')) {
            rethrow;
          }
          if (mounted) Navigator.of(context).pop(true);
          return;
        }
      }
      if (mounted) setState(() => _submitted = true);
    });
  }

  Future<void> _checkApproval() => _run(() async {
    final data = await ref.refresh(deviceProvider.future);
    if (!mounted) return;
    if (data['attendanceDeviceApproved'] == true) {
      await ref.read(authProvider.notifier).restore();
    } else if (data['pendingDevice'] != null) {
      setState(() => _status = 'Your request is still awaiting approval.');
    } else {
      setState(() {
        _submitted = false;
        _status = 'There is no pending request for this device.';
      });
    }
  });

  @override
  Widget build(BuildContext context) {
    final device = _isRegistration ? ref.watch(deviceProvider) : null;
    final data = device?.valueOrNull;
    final pending = _submitted || data?['pendingDevice'] != null;
    final approved = data?['attendanceDeviceApproved'] == true;
    final isAvailable = _isRegistration
        ? device?.hasValue == true
        : widget.requestReplacement != null;
    final title = widget.mismatch == 'deviceOwnedByAnotherStudent'
        ? 'This device is already registered'
        : approved
        ? 'Device approved'
        : pending
        ? 'Awaiting administrator approval'
        : _isRegistration
        ? 'Register your device'
        : 'This device is not registered to your account';
    final description = approved
        ? 'This phone is approved for Bluetooth attendance.'
        : pending
        ? 'Your request has been submitted. Your institution’s administrator will review it before this device can be used for attendance.'
        : _isRegistration
        ? 'Register this phone to mark your attendance using Bluetooth. Your institution’s administrator must approve the phone first.'
        : switch (widget.mismatch) {
            'deviceOwnedByAnotherStudent' =>
              'This phone is registered to another student. Each student must use their own approved device. Contact your administrator if this phone was reassigned.',
            'pendingElsewhere' =>
              'A device registration is already awaiting approval for your account. Contact your institution’s administrator if you need to change it.',
            'unavailable' =>
              'This phone cannot be registered to your account. Contact your institution’s administrator for help.',
            _ =>
              'Your account is linked to another phone. Request a device change to use this phone for Bluetooth attendance.',
          };

    return Scaffold(
      backgroundColor: StudentPalette.of(context).background,
      appBar: AppBar(title: const Text('Attendance device')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Icon(
                            pending
                                ? Icons.schedule
                                : Icons.phonelink_lock_outlined,
                            color: StudentPalette.of(context).teal,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(description),
                        const SizedBox(height: 16),
                        if (_error != null)
                          Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        if (_status != null) Text(_status!),
                        if (device?.isLoading == true && !_busy)
                          const LinearProgressIndicator(),
                        if (device?.hasError == true && !_submitted)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => ref.invalidate(deviceProvider),
                            child: const Text('Retry device check'),
                          ),
                        if (!pending && !approved && isAvailable) ...[
                          if (!_isRegistration)
                            TextFormField(
                              controller: _reason,
                              enabled: !_busy,
                              decoration: const InputDecoration(
                                labelText: 'Reason for changing device',
                              ),
                              maxLength: 500,
                              minLines: 2,
                              maxLines: 4,
                              validator: (value) =>
                                  (value?.trim().length ?? 0) < 3
                                  ? 'Enter a reason with at least 3 characters.'
                                  : null,
                            ),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: Text(
                              _busy
                                  ? 'Submitting…'
                                  : _isRegistration
                                  ? 'Register this device'
                                  : 'Request device change',
                            ),
                          ),
                        ],
                        if (_isRegistration && (pending || approved))
                          FilledButton(
                            onPressed: _busy ? null : _checkApproval,
                            child: Text(
                              _busy
                                  ? 'Checking…'
                                  : approved
                                  ? 'Continue to BluMark'
                                  : 'Check approval status',
                            ),
                          ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () {
                                  if (_isRegistration) {
                                    ref.read(authProvider.notifier).logout();
                                  } else {
                                    Navigator.of(context).pop();
                                  }
                                },
                          child: Text(
                            _isRegistration ? 'Sign out' : 'Back to sign in',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
