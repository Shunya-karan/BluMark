import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/student_theme.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';

final _feesProvider = FutureProvider.autoDispose.family(
  (ref, int page) => ref.watch(studentRepositoryProvider).feeAssignments(page),
);
final _feeProvider = FutureProvider.autoDispose.family(
  (ref, String id) => ref.watch(studentRepositoryProvider).feeAssignment(id),
);

String _money(Object? minor, Object? currency) {
  final value = studentInt(minor);
  final whole = (value ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(?:\d{2})*\d{3}$)'),
    (_) => ',',
  );
  final fraction = (value % 100).toString().padLeft(2, '0');
  final code = studentString(currency, 'INR');
  return '${code == "INR" ? "₹" : "$code "}$whole.$fraction';
}

String _date(BuildContext context, Object? date) {
  final value = DateTime.tryParse(studentString(date));
  return value == null
      ? ''
      : MaterialLocalizations.of(context).formatMediumDate(value);
}

class StudentFeesScreen extends ConsumerStatefulWidget {
  const StudentFeesScreen({super.key, this.assignmentId});

  final String? assignmentId;

  @override
  ConsumerState<StudentFeesScreen> createState() => _StudentFeesScreenState();
}

class _StudentFeesScreenState extends ConsumerState<StudentFeesScreen> {
  int _page = 1;
  String? _downloading;
  static const _files = MethodChannel('blumark/attendance_reports');

  Future<void> _receipt(String id) async {
    if (_downloading != null) return;
    final generation = SecureStorageService.sessionGeneration;
    setState(() => _downloading = id);
    try {
      final bytes = await ref
          .read(studentRepositoryProvider)
          .downloadFeeReceipt(id);
      if (!mounted || generation != SecureStorageService.sessionGeneration) {
        return;
      }
      final file = await _files.invokeMethod<String>('save', {
        'bytes': bytes,
        'format': 'pdf',
      });
      if (!mounted ||
          generation != SecureStorageService.sessionGeneration ||
          file == null) {
        return;
      }
      await _files.invokeMethod<void>('open', {'id': file, 'feeReceipt': true});
    } catch (_) {
      if (mounted && generation == SecureStorageService.sessionGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to open the receipt. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.assignmentId;
    final provider = id == null ? _feesProvider(_page) : _feeProvider(id);
    final value = ref.watch(provider);
    return StudentPage(
      title: 'My Fees',
      showBack: true,
      actions: [
        IconButton(
          onPressed: () => ref.invalidate(provider),
          tooltip: 'Refresh fees',
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      child: value.when(
        loading: () => const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StudentSkeletonBox(height: 104),
            SizedBox(height: 12),
            StudentSkeletonBox(height: 72),
            SizedBox(height: 12),
            StudentSkeletonBox(height: 72),
          ],
        ),
        error: (_, _) => StudentEmptyCard(
          icon: Icons.cloud_off_outlined,
          title: 'Fees are unavailable',
          message: 'Try again or contact your institution’s accounts office.',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(provider),
        ),
        data: (data) => id == null
            ? _list(context, data)
            : _FeeDetails(data, downloading: _downloading, onReceipt: _receipt),
      ),
    );
  }

  Widget _list(BuildContext context, Map<String, dynamic> data) {
    final assignments = studentMaps(data['assignments']);
    if (assignments.isEmpty) {
      return const StudentEmptyCard(
        icon: Icons.receipt_long_outlined,
        title: 'No fees assigned',
        message: 'Your institution’s fee assignments will appear here.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in assignments)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: StudentSurfaceCard(
              child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(
                  studentString(
                    studentMap(item['snapshot'])['name'],
                    'Assigned fees',
                  ),
                ),
                subtitle: Text(studentString(item['academicYear'])),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/student/fees/${item['id']}'),
              ),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            if (_page > 1)
              TextButton(
                onPressed: () => setState(() => _page--),
                child: const Text('Previous'),
              ),
            if (data['hasMore'] == true)
              TextButton(
                onPressed: () => setState(() => _page++),
                child: const Text('Next'),
              ),
          ],
        ),
      ],
    );
  }
}

class _FeeDetails extends StatelessWidget {
  const _FeeDetails(
    this.data, {
    required this.downloading,
    required this.onReceipt,
  });
  final String? downloading;
  final ValueChanged<String> onReceipt;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final snapshot = studentMap(data['snapshot']);
    final overview = {
      'Assigned': data['originalMinor'],
      'Concessions': data['concessionsMinor'],
      'Additional charges': data['chargesMinor'],
      'Net payable': data['payableMinor'],
      'Paid': data['paidMinor'],
      'Overdue': data['overdueMinor'],
    };
    final status = switch (data['status']) {
      'PAID' => ('Paid', palette.success),
      'PARTIALLY_PAID' => ('Partially paid', palette.warning),
      _ => ('Unpaid', palette.textSecondary),
    };
    final payable = studentInt(data['payableMinor']);
    final paid = studentInt(data['paidMinor']);
    String money(Object? amount) => _money(amount, data['currency']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudentSurfaceCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  studentString(snapshot['name'], 'Assigned fees'),
                  style: StudentTypography.sectionHeading,
                ),
                Text(studentString(data['academicYear'])),
                const SizedBox(height: 12),
                const Text('Outstanding balance'),
                Text(
                  money(data['outstandingMinor']),
                  style: StudentTypography.numericMetric,
                ),
                Text(
                  status.$1,
                  style: StudentTypography.body.copyWith(color: status.$2),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: payable == 0 ? 1 : (paid / payable).clamp(0.0, 1.0),
                  semanticsLabel: 'Payment progress',
                ),
                const SizedBox(height: 12),
                for (final row in overview.entries)
                  Text('${row.key} · ${money(row.value)}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const StudentSectionTitle(title: 'Fee breakdown'),
        for (final item in studentMaps(snapshot['items']))
          ListTile(
            title: Text(studentString(item['label'])),
            subtitle: Text(studentString(item['category'])),
            trailing: Text(money(item['amountMinor'])),
          ),
        const StudentSectionTitle(title: 'Installments'),
        for (final item in studentMaps(data['installments']))
          ListTile(
            title: Text(studentString(item['label'])),
            subtitle: Text(
              'Due ${_date(context, item['dueOn'])} · ${money(item['paidMinor'])} paid of ${money(item['payableMinor'])}'
              '${studentInt(item['overdueMinor']) > 0 ? ' · Overdue' : ''}',
            ),
            trailing: Text(money(item['outstandingMinor'])),
          ),
        const StudentSectionTitle(title: 'Payment history'),
        if (studentMaps(data['payments']).isEmpty)
          const Text('No payments have been recorded.'),
        for (final item in studentMaps(data['payments']))
          ListTile(
            title: Text(money(item['amountMinor'])),
            trailing: item['receiptNumber'] == null
                ? null
                : IconButton(
                    tooltip: 'Download receipt',
                    onPressed: downloading == null
                        ? () => onReceipt(studentString(item['id']))
                        : null,
                    icon: downloading == item['id']
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_outlined),
                  ),
            subtitle: Text(
              '${_date(context, item['paidOn'])} · ${studentString(item['method']).replaceAll('_', ' ')}\n'
              '${studentDisplayName(studentString(item['status']).replaceAll('_', ' '))}'
              '${item['receiptNumber'] == null ? '' : ' · ${item['receiptNumber']}'}',
            ),
          ),
        const SizedBox(height: 12),
        Text(
          'If a payment is missing, contact your institution’s accounts office.',
          style: StudentTypography.secondaryInfo.copyWith(
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}
