import '../../presentation/widgets/student_ui.dart';

class FeePaymentAllocationItem {
  const FeePaymentAllocationItem({
    required this.installmentId,
    required this.label,
    required this.amountMinor,
    this.dueOn,
  });

  final String installmentId;
  final String label;
  final int amountMinor;
  final DateTime? dueOn;

  factory FeePaymentAllocationItem.fromJson(Map<String, dynamic> json) {
    return FeePaymentAllocationItem(
      installmentId: studentString(json['installmentId']),
      label: studentString(json['label'], 'Installment'),
      amountMinor: studentInt(json['amountMinor']),
      dueOn: DateTime.tryParse(studentString(json['dueOn'])),
    );
  }
}

class FeePaymentItem {
  const FeePaymentItem({
    required this.id,
    required this.assignmentId,
    required this.structureName,
    required this.academicYear,
    required this.institutionName,
    required this.className,
    required this.currency,
    required this.status,
    required this.amountMinor,
    required this.paidOn,
    required this.method,
    required this.reference,
    required this.remarks,
    required this.receiptNumber,
    required this.createdAt,
    required this.reversedAt,
    required this.allocations,
  });

  final String id;
  final String assignmentId;
  final String structureName;
  final String academicYear;
  final String institutionName;
  final String className;
  final String currency;
  final String status;
  final int amountMinor;
  final DateTime? paidOn;
  final String method;
  final String? reference;
  final String? remarks;
  final String? receiptNumber;
  final DateTime? createdAt;
  final DateTime? reversedAt;
  final List<FeePaymentAllocationItem> allocations;

  bool get isConfirmed => status == 'CONFIRMED';
  bool get isPending => status == 'PENDING_CLEARANCE';
  bool get isReversed => status == 'REVERSED';
  bool get hasReceipt => receiptNumber != null && receiptNumber!.isNotEmpty;

  factory FeePaymentItem.fromJson(Map<String, dynamic> json) {
    return FeePaymentItem(
      id: studentString(json['id']),
      assignmentId: studentString(json['assignmentId']),
      structureName: studentString(json['structureName'], 'Assigned fees'),
      academicYear: studentString(json['academicYear']),
      institutionName: studentString(json['institutionName']),
      className: studentString(json['className']),
      currency: studentString(json['currency'], 'INR'),
      status: studentString(json['status'], 'CONFIRMED'),
      amountMinor: studentInt(json['amountMinor']),
      paidOn: DateTime.tryParse(studentString(json['paidOn'])),
      method: studentString(json['method'], 'CASH'),
      reference: json['reference']?.toString(),
      remarks: json['remarks']?.toString(),
      receiptNumber: json['receiptNumber']?.toString(),
      createdAt: DateTime.tryParse(studentString(json['createdAt'])),
      reversedAt: DateTime.tryParse(studentString(json['reversedAt'])),
      allocations: studentMaps(json['allocations'])
          .map(FeePaymentAllocationItem.fromJson)
          .toList(),
    );
  }
}

class FeePaymentsPage {
  const FeePaymentsPage({
    required this.page,
    required this.total,
    required this.hasMore,
    required this.payments,
  });

  final int page;
  final int total;
  final bool hasMore;
  final List<FeePaymentItem> payments;

  factory FeePaymentsPage.fromJson(Map<String, dynamic> json) {
    final rows = studentMaps(json['payments']).map(FeePaymentItem.fromJson).toList();
    return FeePaymentsPage(
      page: studentInt(json['page']) == 0 ? 1 : studentInt(json['page']),
      total: studentInt(json['total']) == 0 ? rows.length : studentInt(json['total']),
      hasMore: json['hasMore'] == true,
      payments: rows,
    );
  }
}

class FeeReceiptItem {
  const FeeReceiptItem({
    required this.id,
    required this.assignmentId,
    required this.structureName,
    required this.academicYear,
    required this.currency,
    required this.receiptNumber,
    required this.status,
    required this.amountMinor,
    required this.paidOn,
    required this.method,
    required this.reference,
    required this.issuedAt,
    required this.reversedAt,
  });

  final String id;
  final String assignmentId;
  final String structureName;
  final String academicYear;
  final String currency;
  final String receiptNumber;
  final String status;
  final int amountMinor;
  final DateTime? paidOn;
  final String method;
  final String? reference;
  final DateTime? issuedAt;
  final DateTime? reversedAt;

  bool get isReversed => status == 'REVERSED';

  factory FeeReceiptItem.fromJson(Map<String, dynamic> json) {
    return FeeReceiptItem(
      id: studentString(json['id']),
      assignmentId: studentString(json['assignmentId']),
      structureName: studentString(json['structureName'], 'Assigned fees'),
      academicYear: studentString(json['academicYear']),
      currency: studentString(json['currency'], 'INR'),
      receiptNumber: studentString(json['receiptNumber']),
      status: studentString(json['status'], 'CONFIRMED'),
      amountMinor: studentInt(json['amountMinor']),
      paidOn: DateTime.tryParse(studentString(json['paidOn'])),
      method: studentString(json['method'], 'CASH'),
      reference: json['reference']?.toString(),
      issuedAt: DateTime.tryParse(studentString(json['issuedAt'])),
      reversedAt: DateTime.tryParse(studentString(json['reversedAt'])),
    );
  }
}

class FeeReceiptsPage {
  const FeeReceiptsPage({
    required this.page,
    required this.total,
    required this.hasMore,
    required this.receipts,
  });

  final int page;
  final int total;
  final bool hasMore;
  final List<FeeReceiptItem> receipts;

  factory FeeReceiptsPage.fromJson(Map<String, dynamic> json) {
    final rows = studentMaps(json['receipts']).map(FeeReceiptItem.fromJson).toList();
    return FeeReceiptsPage(
      page: studentInt(json['page']) == 0 ? 1 : studentInt(json['page']),
      total: studentInt(json['total']) == 0 ? rows.length : studentInt(json['total']),
      hasMore: json['hasMore'] == true,
      receipts: rows,
    );
  }
}
