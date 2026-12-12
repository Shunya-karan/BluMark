import '../../presentation/widgets/student_ui.dart';
import 'fee_installment.dart';
import 'fee_payment.dart';

class FeeAssignmentSummary {
  const FeeAssignmentSummary({
    required this.id,
    required this.academicYear,
    required this.className,
    required this.currency,
    required this.name,
    required this.originalMinor,
    required this.concessionsMinor,
    required this.chargesMinor,
    required this.payableMinor,
    required this.paidMinor,
    required this.outstandingMinor,
    required this.overdueMinor,
    required this.status,
    required this.nextDueOn,
    required this.installmentCount,
    required this.paidInstallmentCount,
    required this.assignedAt,
  });

  final String id;
  final String academicYear;
  final String className;
  final String currency;
  final String name;
  final int originalMinor;
  final int concessionsMinor;
  final int chargesMinor;
  final int payableMinor;
  final int paidMinor;
  final int outstandingMinor;
  final int overdueMinor;
  final String status;
  final DateTime? nextDueOn;
  final int installmentCount;
  final int paidInstallmentCount;
  final DateTime? assignedAt;

  factory FeeAssignmentSummary.fromJson(Map<String, dynamic> json) {
    final snapshot = studentMap(json['snapshot']);
    final original = studentInt(json['originalMinor']);
    final payable = json.containsKey('payableMinor')
        ? studentInt(json['payableMinor'])
        : original;
    final paid = studentInt(json['paidMinor']);
    final outstanding = json.containsKey('outstandingMinor')
        ? studentInt(json['outstandingMinor'])
        : (payable - paid).clamp(0, payable);
    return FeeAssignmentSummary(
      id: studentString(json['id']),
      academicYear: studentString(json['academicYear']),
      className: studentString(json['className']),
      currency: studentString(json['currency'], 'INR'),
      name: studentString(snapshot['name'], 'Assigned fees'),
      originalMinor: original,
      concessionsMinor: studentInt(json['concessionsMinor']),
      chargesMinor: studentInt(json['chargesMinor']),
      payableMinor: payable,
      paidMinor: paid,
      outstandingMinor: outstanding,
      overdueMinor: studentInt(json['overdueMinor']),
      status: studentString(
        json['status'],
        outstanding == 0 && payable > 0
            ? 'PAID'
            : paid > 0
            ? 'PARTIALLY_PAID'
            : 'UNPAID',
      ),
      nextDueOn: DateTime.tryParse(studentString(json['nextDueOn'])),
      installmentCount: studentInt(json['installmentCount']),
      paidInstallmentCount: studentInt(json['paidInstallmentCount']),
      assignedAt: DateTime.tryParse(studentString(json['assignedAt'])),
    );
  }
}

class FeeStructureItemSnapshot {
  const FeeStructureItemSnapshot({
    required this.category,
    required this.label,
    required this.amountMinor,
    required this.mandatory,
  });

  final String category;
  final String label;
  final int amountMinor;
  final bool mandatory;

  factory FeeStructureItemSnapshot.fromJson(Map<String, dynamic> json) {
    return FeeStructureItemSnapshot(
      category: studentString(json['category'], 'Fee item'),
      label: studentString(json['label'], 'Component'),
      amountMinor: studentInt(json['amountMinor']),
      mandatory: json['mandatory'] != false,
    );
  }
}

class FeeAssignmentDetail {
  const FeeAssignmentDetail({
    required this.id,
    required this.name,
    required this.academicYear,
    required this.className,
    required this.institutionName,
    required this.studentName,
    required this.studentNumber,
    required this.currency,
    required this.status,
    required this.originalMinor,
    required this.concessionsMinor,
    required this.chargesMinor,
    required this.payableMinor,
    required this.paidMinor,
    required this.outstandingMinor,
    required this.overdueMinor,
    required this.assignedAt,
    required this.items,
    required this.installments,
    required this.payments,
  });

  final String id;
  final String name;
  final String academicYear;
  final String className;
  final String institutionName;
  final String studentName;
  final String studentNumber;
  final String currency;
  final String status;
  final int originalMinor;
  final int concessionsMinor;
  final int chargesMinor;
  final int payableMinor;
  final int paidMinor;
  final int outstandingMinor;
  final int overdueMinor;
  final DateTime? assignedAt;
  final List<FeeStructureItemSnapshot> items;
  final List<FeeInstallment> installments;
  final List<FeePaymentItem> payments;

  List<FeeAdjustmentWithInstallment> get allAdjustments => [
    for (final inst in installments)
      for (final adj in inst.adjustments)
        FeeAdjustmentWithInstallment(installmentLabel: inst.label, adjustment: adj),
  ];

  factory FeeAssignmentDetail.fromJson(Map<String, dynamic> json) {
    final snapshot = studentMap(json['snapshot']);
    final currency = studentString(json['currency'], 'INR');
    final academicYear = studentString(json['academicYear']);
    final structureName = studentString(snapshot['name'], 'Assigned fees');
    return FeeAssignmentDetail(
      id: studentString(json['id']),
      name: structureName,
      academicYear: academicYear,
      className: studentString(json['className']),
      institutionName: studentString(json['institutionName']),
      studentName: studentString(json['studentName']),
      studentNumber: studentString(json['studentNumber']),
      currency: currency,
      status: studentString(json['status'], 'UNPAID'),
      originalMinor: studentInt(json['originalMinor']),
      concessionsMinor: studentInt(json['concessionsMinor']),
      chargesMinor: studentInt(json['chargesMinor']),
      payableMinor: studentInt(json['payableMinor']),
      paidMinor: studentInt(json['paidMinor']),
      outstandingMinor: studentInt(json['outstandingMinor']),
      overdueMinor: studentInt(json['overdueMinor']),
      assignedAt: DateTime.tryParse(studentString(json['assignedAt'])),
      items: studentMaps(snapshot['items'])
          .map(FeeStructureItemSnapshot.fromJson)
          .toList(),
      installments: studentMaps(json['installments'])
          .map(FeeInstallment.fromJson)
          .toList(),
      payments: studentMaps(json['payments'])
          .map(
            (row) => FeePaymentItem.fromJson({
              ...row,
              if (!row.containsKey('currency')) 'currency': currency,
              if (!row.containsKey('academicYear')) 'academicYear': academicYear,
              if (!row.containsKey('structureName')) 'structureName': structureName,
            }),
          )
          .toList(),
    );
  }
}

class FeeAdjustmentWithInstallment {
  const FeeAdjustmentWithInstallment({
    required this.installmentLabel,
    required this.adjustment,
  });

  final String installmentLabel;
  final FeeAdjustmentItem adjustment;
}
