import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../providers/student_providers.dart';
import '../models/fee_assignment.dart';
import '../models/fee_overview.dart';
import '../models/fee_payment.dart';

final feeAcademicYearProvider = StateProvider<String?>((ref) {
  ref.watch(authProvider.select((s) => s.user?.id));
  return null;
});

final feePaymentStatusFilterProvider = StateProvider<String?>((ref) {
  ref.watch(authProvider.select((s) => s.user?.id));
  return null;
});

final feeOverviewProvider = FutureProvider.autoDispose<FeeOverviewData>((
  ref,
) async {
  ref.watch(authProvider.select((s) => s.user?.id));
  final year = ref.watch(feeAcademicYearProvider);
  final raw = await ref
      .watch(studentRepositoryProvider)
      .feeAssignments(1, academicYear: year);
  return FeeOverviewData.fromJson(raw);
});

final feeAssignmentDetailProvider = FutureProvider.autoDispose
    .family<FeeAssignmentDetail, String>((ref, id) async {
      ref.watch(authProvider.select((s) => s.user?.id));
      final raw = await ref.watch(studentRepositoryProvider).feeAssignment(id);
      return FeeAssignmentDetail.fromJson(raw);
    });

final feePaymentsProvider = FutureProvider.autoDispose
    .family<FeePaymentsPage, int>((ref, page) async {
      ref.watch(authProvider.select((s) => s.user?.id));
      final year = ref.watch(feeAcademicYearProvider);
      final status = ref.watch(feePaymentStatusFilterProvider);
      final raw = await ref
          .watch(studentRepositoryProvider)
          .feePayments(page: page, academicYear: year, status: status);
      return FeePaymentsPage.fromJson(raw);
    });

final feePaymentDetailProvider = FutureProvider.autoDispose
    .family<FeePaymentItem, String>((ref, id) async {
      ref.watch(authProvider.select((s) => s.user?.id));
      final raw = await ref
          .watch(studentRepositoryProvider)
          .feePaymentDetails(id);
      return FeePaymentItem.fromJson(raw);
    });

final feeReceiptsProvider = FutureProvider.autoDispose
    .family<FeeReceiptsPage, int>((ref, page) async {
      ref.watch(authProvider.select((s) => s.user?.id));
      final year = ref.watch(feeAcademicYearProvider);
      final raw = await ref
          .watch(studentRepositoryProvider)
          .feeReceipts(page: page, academicYear: year);
      return FeeReceiptsPage.fromJson(raw);
    });
