import '../../core/constants/app_constants.dart';
import 'company_model.dart';
import 'user_model.dart';

class Expense {
  final String id;
  final String? companyId;
  final Company? company;
  final DateTime? date;
  final double amount;
  final double? amountReturn;
  final String? fromLocation;
  final String? toLocation;
  final String? purposeId;
  /// Catalog label from `/api/expense-purposes` when the expense is linked.
  final String? purposeName;
  /// Free-form notes (Postman: e.g. transport or extra detail alongside [purposeId]).
  final String? purpose;
  final String? tripType;
  final String status;
  final String? createdByUserId;
  final User? createdByUser;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Expense({
    required this.id,
    this.companyId,
    this.company,
    this.date,
    required this.amount,
    this.amountReturn,
    this.fromLocation,
    this.toLocation,
    this.purposeId,
    this.purposeName,
    this.purpose,
    this.tripType,
    this.status = 'unpaid',
    this.createdByUserId,
    this.createdByUser,
    this.createdAt,
    this.updatedAt,
  });

  factory Expense.fromJson(Map<String, dynamic> json) {
    return Expense(
      id: json['id']?.toString() ?? '',
      companyId: json['companyId']?.toString() ??
          json['company_id']?.toString() ??
          _companyIdFrom(json['company']),
      company: _companyFromExpenseJson(json),
      date: json['date'] != null
          ? DateTime.tryParse(json['date'].toString())
          : null,
      amount: json['amount'] != null
          ? double.tryParse(json['amount'].toString()) ?? 0.0
          : 0.0,
      amountReturn: json['amountReturn'] != null
          ? double.tryParse(json['amountReturn'].toString())
          : null,
      fromLocation: json['fromLocation'],
      toLocation: json['toLocation'],
      purposeId: _nonEmptyString(json['purposeId']),
      purposeName: _nonEmptyString(json['purposeName']),
      purpose: json['purpose']?.toString(),
      tripType: json['tripType'],
      status: json['status'] ?? 'unpaid',
      createdByUserId: json['createdByUserId']?.toString(),
      createdByUser: json['createdByUser'] != null
          ? User.fromJson(json['createdByUser'])
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }

  /// Line for list tiles: catalog name + optional notes.
  String get purposeSummaryLine {
    final cat = purposeName?.trim();
    final note = purpose?.trim();
    if (cat != null && cat.isNotEmpty) {
      if (note != null && note.isNotEmpty && note != cat) {
        return '$cat · $note';
      }
      return cat;
    }
    if (note != null && note.isNotEmpty) return note;
    return '';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'companyId': companyId,
      'date': date?.toIso8601String().split('T')[0],
      'amount': amount,
      'amountReturn': amountReturn,
      'fromLocation': fromLocation,
      'toLocation': toLocation,
      'purposeId': purposeId,
      'purposeName': purposeName,
      'purpose': purpose,
      'tripType': tripType,
      'status': status,
      'createdByUserId': createdByUserId,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  bool get isUnpaid => status == 'unpaid';
  bool get isPaid => status == 'paid';
  bool get isRoundTrip => tripType == 'round_trip';
  bool get isSingleTrip => tripType == 'single_trip';

  double get totalAmount => amount + (amountReturn ?? 0);

  String get formattedAmount =>
      '${AppConstants.currencySymbol}${amount.toStringAsFixed(2)}';
  String get formattedTotalAmount =>
      '${AppConstants.currencySymbol}${totalAmount.toStringAsFixed(2)}';
}

String? _nonEmptyString(dynamic value) {
  if (value == null) return null;
  final s = value.toString().trim();
  return s.isEmpty ? null : s;
}

String? _companyIdFrom(dynamic raw) {
  if (raw is! Map) return null;
  return raw['id']?.toString() ?? raw['_id']?.toString();
}

/// The API sends `companyName` on each expense. A nested `company` object is optional.
Company? _companyFromExpenseJson(Map<String, dynamic> json) {
  final flat = _nonEmptyString(json['companyName']) ??
      _nonEmptyString(json['company_name']);
  final raw = json['company'];
  final id = json['companyId']?.toString() ??
      json['company_id']?.toString() ??
      _companyIdFrom(raw) ??
      '';
  if (raw is Map) {
    final parsed = Company.fromJson(Map<String, dynamic>.from(raw));
    final name = parsed.name.trim().isNotEmpty ? parsed.name.trim() : flat;
    if (name == null || name.isEmpty) return null;
    if (parsed.name.trim() == name && parsed.id.isNotEmpty) return parsed;
    return Company(
      id: parsed.id.isNotEmpty ? parsed.id : id,
      name: name,
      location: parsed.location,
      country: parsed.country,
      kamUserId: parsed.kamUserId,
      kamUser: parsed.kamUser,
      currencyId: parsed.currencyId,
      currency: parsed.currency,
      createdAt: parsed.createdAt,
      updatedAt: parsed.updatedAt,
    );
  }
  final named = flat ?? (raw is String ? _nonEmptyString(raw) : null);
  if (named == null) return null;
  return Company(id: id, name: named);
}

class ExpensePurpose {
  final String id;
  final String name;
  final int? sortOrder;
  final bool isActive;

  ExpensePurpose({
    required this.id,
    required this.name,
    this.sortOrder,
    this.isActive = true,
  });

  factory ExpensePurpose.fromJson(Map<String, dynamic> json) {
    return ExpensePurpose(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      sortOrder: json['sortOrder'],
      isActive: json['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'sortOrder': sortOrder,
      'isActive': isActive,
    };
  }
}
