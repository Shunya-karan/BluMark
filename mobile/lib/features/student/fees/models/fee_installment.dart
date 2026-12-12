import '../../presentation/widgets/student_ui.dart';

class FeeAdjustmentItem {
  const FeeAdjustmentItem({
    required this.id,
    required this.kind,
    required this.amountMinor,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String kind;
  final int amountMinor;
  final String reason;
  final DateTime? createdAt;

  bool get isCharge => kind == 'CHARGE';

  factory FeeAdjustmentItem.fromJson(Map<String, dynamic> json) {
    return FeeAdjustmentItem(
      id: studentString(json['id']),
      kind: studentString(json['kind'], 'CONCESSION'),
      amountMinor: studentInt(json['amountMinor']),
      reason: studentString(json['reason']),
      createdAt: DateTime.tryParse(studentString(json['createdAt'])),
    );
  }
}

class FeeInstallment {
  const FeeInstallment({
    required this.id,
    required this.position,
    required this.label,
    required this.dueOn,
    required this.originalMinor,
    required this.concessionsMinor,
    required this.chargesMinor,
    required this.payableMinor,
    required this.paidMinor,
    required this.outstandingMinor,
    required this.overdueMinor,
    required this.status,
    required this.adjustments,
  });

  final String id;
  final int position;
  final String label;
  final DateTime? dueOn;
  final int originalMinor;
  final int concessionsMinor;
  final int chargesMinor;
  final int payableMinor;
  final int paidMinor;
  final int outstandingMinor;
  final int overdueMinor;
  final String status;
  final List<FeeAdjustmentItem> adjustments;

  bool get isPaid => outstandingMinor == 0;
  bool get isOverdue => overdueMinor > 0;
  bool get hasAdjustments => concessionsMinor > 0 || chargesMinor > 0 || adjustments.isNotEmpty;

  factory FeeInstallment.fromJson(Map<String, dynamic> json) {
    final payable = studentInt(json['payableMinor']);
    final paid = studentInt(json['paidMinor']);
    final outstanding = studentInt(json['outstandingMinor']);
    final overdue = studentInt(json['overdueMinor']);
    final derivedStatus = outstanding == 0
        ? 'PAID'
        : overdue > 0
        ? 'OVERDUE'
        : paid > 0
        ? 'PARTIALLY_PAID'
        : 'UPCOMING';
    return FeeInstallment(
      id: studentString(json['id']),
      position: studentInt(json['position']),
      label: studentString(json['label'], 'Installment'),
      dueOn: DateTime.tryParse(studentString(json['dueOn'])),
      originalMinor: json.containsKey('originalMinor')
          ? studentInt(json['originalMinor'])
          : payable,
      concessionsMinor: studentInt(json['concessionsMinor']),
      chargesMinor: studentInt(json['chargesMinor']),
      payableMinor: payable,
      paidMinor: paid,
      outstandingMinor: outstanding,
      overdueMinor: overdue,
      status: studentString(json['status'], derivedStatus),
      adjustments: studentMaps(json['adjustments'])
          .map(FeeAdjustmentItem.fromJson)
          .toList(),
    );
  }
}
