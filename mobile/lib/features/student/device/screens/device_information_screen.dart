import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/storage/secure_storage_service.dart';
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
      final controller = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Request device replacement'),
          content: TextField(
            controller: controller,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Reason (at least 3 characters)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (controller.text.trim().length >= 3) {
                  Navigator.pop(context, controller.text.trim());
                }
              },
              child: const Text('Request'),
            ),
          ],
        ),
      );
      controller.dispose();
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              replacement
                  ? 'Replacement request submitted for administrator review.'
                  : 'Registration submitted for administrator review.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to submit your device request. Check your connection and device status, then try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StudentAsyncPage(
    value: ref.watch(deviceProvider),
    onRefresh: () async => ref.invalidate(deviceProvider),
    builder: (data) {
      final active = studentMap(data['activeDevice']);
      final pending = studentMap(data['pendingDevice']);
      final device = active.isNotEmpty ? active : pending;
      return StudentPage(
        title: 'Device information',
        showBack: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Register the device you intend to use for marking attendance. A new device requires an administrator-approved replacement.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Text(
              device.isEmpty
                  ? 'No device registered'
                  : active.isNotEmpty
                  ? 'Approved device'
                  : 'Approval pending',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (device.isEmpty)
              ElevatedButton(
                onPressed: busy ? null : () => submit(replacement: false),
                child: Text(busy ? 'Submitting…' : 'Register this device'),
              ),
            if (active.isNotEmpty)
              OutlinedButton(
                onPressed: busy ? null : () => submit(replacement: true),
                child: const Text('Request replacement with this device'),
              ),
            if (pending.isNotEmpty)
              const Text(
                'Your registration is awaiting administrator approval.',
              ),
          ],
        ),
      );
    },
  );
}
