import '../../presentation/widgets/student_ui.dart';
import 'fee_assignment.dart';

class FeeInstallmentSummary {
  const FeeInstallmentSummary({
    required this.id,
    required this.assignmentId,
    required this.assignmentName,
    required this.academicYear,
    required this.currency,
    required this.position,
    required this.label,
    required this.dueOn,
    required this.payableMinor,
    required this.paidMinor,
    required this.outstandingMinor,
    required this.overdueMinor,
    required this.status,
  });

  final String id;
  final String assignmentId;
  final String assignmentName;
  final String academicYear;
  final String currency;
  final int position;
  final String label;
  final DateTime? dueOn;
  final int payableMinor;
  final int paidMinor;
  final int outstandingMinor;
  final int overdueMinor;
  final String status;

  bool get isOverdue => overdueMinor > 0;

  factory FeeInstallmentSummary.fromJson(Map<String, dynamic> json) {
    return FeeInstallmentSummary(
      id: studentString(json['id']),
      assignmentId: studentString(json['assignmentId']),
      assignmentName: studentString(json['assignmentName'], 'Assigned fees'),
      academicYear: studentString(json['academicYear']),
      currency: studentString(json['currency'], 'INR'),
      position: studentInt(json['position']),
      label: studentString(json['label'], 'Installment'),
      dueOn: DateTime.tryParse(studentString(json['dueOn'])),
      payableMinor: studentInt(json['payableMinor']),
      paidMinor: studentInt(json['paidMinor']),
      outstandingMinor: studentInt(json['outstandingMinor']),
      overdueMinor: studentInt(json['overdueMinor']),
      status: studentString(json['status'], 'UPCOMING'),
    );
  }
}

class FeeSummary {
  const FeeSummary({
    required this.currency,
    required this.academicYear,
    required this.assignmentCount,
    required this.originalMinor,
    required this.concessionsMinor,
    required this.chargesMinor,
    required this.payableMinor,
    required this.paidMinor,
    required this.outstandingMinor,
    required this.overdueMinor,
    required this.completionPercent,
    required this.status,
    required this.nextInstallment,
    required this.earliestOverdueInstallment,
  });

  final String currency;
  final String? academicYear;
  final int assignmentCount;
  final int originalMinor;
  final int concessionsMinor;
  final int chargesMinor;
  final int payableMinor;
  final int paidMinor;
  final int outstandingMinor;
  final int overdueMinor;
  final int completionPercent;
  final String status;
  final FeeInstallmentSummary? nextInstallment;
  final FeeInstallmentSummary? earliestOverdueInstallment;

  factory FeeSummary.fromJson(
    Map<String, dynamic> json,
    List<FeeAssignmentSummary> assignments,
  ) {
    if (json.isEmpty) {
      final original = assignments.fold(0, (s, a) => s + a.originalMinor);
      final payable = assignments.fold(0, (s, a) => s + a.payableMinor);
      final paid = assignments.fold(0, (s, a) => s + a.paidMinor);
      final outstanding = assignments.fold(0, (s, a) => s + a.outstandingMinor);
      final overdue = assignments.fold(0, (s, a) => s + a.overdueMinor);
      final pct = payable == 0
          ? (assignments.isNotEmpty ? 100 : 0)
          : ((paid * 100) / payable).round().clamp(0, 100);
      return FeeSummary(
        currency: assignments.firstOrNull?.currency ?? 'INR',
        academicYear: null,
        assignmentCount: assignments.length,
        originalMinor: original,
        concessionsMinor: 0,
        chargesMinor: 0,
        payableMinor: payable,
        paidMinor: paid,
        outstandingMinor: outstanding,
        overdueMinor: overdue,
        completionPercent: pct,
        status: assignments.isEmpty
            ? 'NO_FEES'
            : outstanding == 0
            ? 'PAID'
            : paid == 0
            ? 'UNPAID'
            : 'PARTIALLY_PAID',
        nextInstallment: null,
        earliestOverdueInstallment: null,
      );
    }

    final nextRaw = studentMap(json['nextInstallment']);
    final overdueRaw = studentMap(json['earliestOverdueInstallment']);
    return FeeSummary(
      currency: studentString(json['currency'], 'INR'),
      academicYear: json['academicYear']?.toString(),
      assignmentCount: studentInt(json['assignmentCount']),
      originalMinor: studentInt(json['originalMinor']),
      concessionsMinor: studentInt(json['concessionsMinor']),
      chargesMinor: studentInt(json['chargesMinor']),
      payableMinor: studentInt(json['payableMinor']),
      paidMinor: studentInt(json['paidMinor']),
      outstandingMinor: studentInt(json['outstandingMinor']),
      overdueMinor: studentInt(json['overdueMinor']),
      completionPercent: studentInt(json['completionPercent']).clamp(0, 100),
      status: studentString(json['status'], 'NO_FEES'),
      nextInstallment: nextRaw.isEmpty
          ? null
          : FeeInstallmentSummary.fromJson(nextRaw),
      earliestOverdueInstallment: overdueRaw.isEmpty
          ? null
          : FeeInstallmentSummary.fromJson(overdueRaw),
    );
  }
}

class FeeOverviewData {
  const FeeOverviewData({
    required this.page,
    required this.total,
    required this.hasMore,
    required this.availableAcademicYears,
    required this.summary,
    required this.assignments,
  });

  final int page;
  final int total;
  final bool hasMore;
  final List<String> availableAcademicYears;
  final FeeSummary summary;
  final List<FeeAssignmentSummary> assignments;

  factory FeeOverviewData.fromJson(Map<String, dynamic> json) {
    final rawAssignments = studentMaps(json['assignments']);
    final assignments = rawAssignments
        .map(FeeAssignmentSummary.fromJson)
        .toList();
    final yearsRaw = json['availableAcademicYears'];
    final years = yearsRaw is List
        ? yearsRaw
              .map((e) => studentString(e))
              .where((e) => e.isNotEmpty)
              .toList()
        : assignments.map((e) => e.academicYear).toSet().toList();
    return FeeOverviewData(
      page: studentInt(json['page']) == 0 ? 1 : studentInt(json['page']),
      total: studentInt(json['total']) == 0
          ? assignments.length
          : studentInt(json['total']),
      hasMore: json['hasMore'] == true,
      availableAcademicYears: years,
      summary: FeeSummary.fromJson(studentMap(json['summary']), assignments),
      assignments: assignments,
    );
  }
}
