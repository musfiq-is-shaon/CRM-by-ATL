import '../../core/constants/app_constants.dart';

/// A quote (RFQ), invoice, bill, or purchase order waiting for a decision.
enum ApprovalKind { quote, invoice, bill, purchaseOrder }

extension ApprovalKindLabel on ApprovalKind {
  String get label => switch (this) {
        ApprovalKind.quote => 'Quote',
        ApprovalKind.invoice => 'Invoice',
        ApprovalKind.bill => 'Bill',
        ApprovalKind.purchaseOrder => 'Purchase order',
      };
}

class ApprovalFact {
  const ApprovalFact({required this.label, required this.value});

  final String label;
  final String value;
}

class ApprovalLine {
  const ApprovalLine({
    required this.title,
    this.meta,
    this.note,
    this.vendor,
    this.account,
    this.qty,
    this.buying,
    this.rate,
    this.vat,
    this.amount,
    this.gp,
    this.extra,
  });

  final String title;
  final String? meta;
  final String? note;
  final String? vendor;
  final String? account;
  final String? qty;
  final String? buying;
  final String? rate;
  final String? vat;
  final String? amount;
  final String? gp;
  final String? extra;
}

class ApprovalDocument {
  const ApprovalDocument({
    required this.kind,
    required this.id,
    required this.number,
    required this.status,
    this.party,
    this.amount,
    this.dateLabel,
    this.notes,
    this.facts = const [],
    this.lines = const [],
    this.dueLabel,
    this.terms,
    this.termsBody,
    this.subject,
    this.version,
    this.salesperson,
    this.address,
    this.prospect,
    this.currency,
    this.subtotal,
    this.discount,
    this.vatPercent,
    this.vatAmount,
    this.totalGp,
  });

  final ApprovalKind kind;
  final String id;
  final String number;
  final String status;
  final String? party;
  final String? amount;
  final String? dateLabel;
  final String? notes;
  final List<ApprovalFact> facts;
  final List<ApprovalLine> lines;
  final String? dueLabel;
  final String? terms;
  final String? termsBody;
  final String? subject;
  final String? version;
  final String? salesperson;
  final String? address;
  final String? prospect;
  final String? currency;
  final String? subtotal;
  final String? discount;
  final String? vatPercent;
  final String? vatAmount;
  final String? totalGp;

  static const pendingStatuses = {
    'pending',
    'pending_rbac',
    'pending_system',
    'submitted',
    'pending_approval',
    'awaiting_approval',
    'for_approval',
    'in_approval',
  };

  bool get isPending {
    if (_isPendingStatus(status)) return true;
    return kind == ApprovalKind.purchaseOrder &&
        _normalizeStatus(status) == 'sent';
  }

  String? get amountLabel {
    final raw = amount?.trim() ?? '';
    if (raw.isEmpty) return null;
    if (RegExp(r'[^\d\s,.\-]').hasMatch(raw)) return raw;
    final number = num.tryParse(raw.replaceAll(',', ''));
    if (number == null) return raw;
    return '${_currencyMark(currency)}${_formatAmount(number)}';
  }

  /// Company or customer. The document code is only used when neither is known.
  String get headline {
    final name = party?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final code = number.trim();
    if (code.isNotEmpty) return code;
    return id;
  }

  /// Document code, hidden when it is already the [headline].
  String get codeLabel {
    final code = number.trim().isNotEmpty ? number.trim() : id.trim();
    if (code.isEmpty || code == headline) return '';
    return code;
  }

  String? get totalCodeLabel {
    final label = amountLabel;
    if (label == null) return null;
    return approvalMoneyCode(currency, label);
  }

  String get statusLabel {
    final key = _normalizeStatus(status);
    if (kind == ApprovalKind.quote && _isSystemApprovalStatus(status)) {
      return 'Pending approval';
    }
    if (kind == ApprovalKind.purchaseOrder && key == 'sent') {
      return 'Pending approval';
    }
    final raw = status.trim();
    if (raw.isEmpty) return 'Pending';
    return raw
        .replaceAll('_', ' ')
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1).toLowerCase())
        .join(' ');
  }

  factory ApprovalDocument.fromJson(
    Map<String, dynamic> json,
    ApprovalKind kind, {
    bool queuePending = false,
  }) {
    final source = _unwrapDocument(json);
    var status = _documentStatus(source);
    if (queuePending &&
        !_isPendingStatus(status) &&
        !_isTerminalStatus(status)) {
      status = 'pending_approval';
    }
    return ApprovalDocument(
      kind: kind,
      id: _firstString(source, const [
        'id',
        '_id',
        'rfqId',
        'invoiceId',
        'billId',
        'purchaseOrderId',
        'purchase_order_id',
        'poId',
        'po_id',
        'uuid',
      ]),
      number: _firstString(source, const [
        'quotationNumber',
        'quoteNumber',
        'invoiceNumber',
        'billNumber',
        'poNumber',
        'po_number',
        'purchaseOrderNumber',
        'purchase_order_number',
        'orderNumber',
        'order_number',
        'number',
        'docNumber',
        'reference',
        'code',
      ]),
      status: status,
      party: _party(source),
      amount: _amount(source),
      dateLabel: _dateLabel(source),
      notes: _notes(source),
      facts: _facts(source, kind),
      lines: _lines(source, _currencyCode(source)),
      dueLabel: _dueLabel(source),
      terms: _shortTerms(source),
      termsBody: _termsBody(source),
      subject: _optionalText(source, const ['subject']),
      version: _versionLabel(source),
      salesperson: _salesperson(source),
      address: _address(source),
      prospect: _prospect(source),
      currency: _currencyCode(source),
      subtotal: _moneyField(source, const ['subTotal', 'subtotal'], _currencyCode(source)),
      discount: _moneyField(
        source,
        const ['discountAmount', 'discount'],
        _currencyCode(source),
      ),
      vatPercent: _percentField(source, const ['vatPercent', 'taxPercent']),
      vatAmount: _moneyField(
        source,
        const ['vatAmount', 'taxAmount', 'tax'],
        _currencyCode(source),
      ),
      totalGp: _moneyField(
        source,
        const ['totalGp', 'totalGP', 'grossProfit'],
        _currencyCode(source),
      ),
    );
  }
}

bool _isPendingStatus(String raw) {
  final key = _normalizeStatus(raw);
  if (key.isEmpty || _isTerminalStatus(raw)) return false;
  if (ApprovalDocument.pendingStatuses.contains(key)) return true;
  if (key.contains('pending')) return true;
  return key.contains('await') ||
      key.contains('waiting') ||
      key.contains('approval') ||
      key == 'in_review' ||
      key == 'review';
}

/// Quote workflow step the API calls system. Show it as pending approval.
bool _isSystemApprovalStatus(String raw) {
  final key = _normalizeStatus(raw);
  if (key.isEmpty || _isTerminalStatus(raw)) return false;
  return key == 'system' ||
      key == 'pending_system' ||
      key == 'system_pending' ||
      key.contains('pending_system') ||
      (key.contains('pending') && key.contains('system'));
}

bool _isTerminalStatus(String raw) {
  final key = _normalizeStatus(raw);
  if (key.isEmpty || key.contains('pending')) return false;
  const terminal = [
    'approved',
    'rejected',
    'cancelled',
    'canceled',
    'paid',
    'billed',
    'confirmed',
    'draft',
    'closed',
  ];
  return terminal.any(key.contains);
}

Map<String, dynamic> _unwrapDocument(Map<String, dynamic> json) {
  if (_documentId(json).isNotEmpty) return json;
  for (final key in const [
    'purchaseOrder',
    'purchase_order',
    'order',
    'document',
    'po',
    'rfq',
    'invoice',
    'bill',
  ]) {
    final nested = json[key];
    if (nested is! Map) continue;
    final inner = Map<String, dynamic>.from(nested);
    if (_documentId(inner).isEmpty) continue;
    return {...inner, ...json}..remove(key);
  }
  return json;
}

String _documentId(Map<String, dynamic> json) {
  return _firstString(json, const [
    'id',
    '_id',
    'rfqId',
    'invoiceId',
    'billId',
    'purchaseOrderId',
    'purchase_order_id',
    'poId',
    'po_id',
    'uuid',
  ]);
}

String _normalizeStatus(String raw) {
  return raw
      .replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (match) => '${match[1]}_${match[2]}',
      )
      .replaceAll(RegExp(r'[\s-]+'), '_')
      .toLowerCase();
}

String _documentStatus(Map<String, dynamic> json) {
  const flags = [
    'pendingApproval',
    'pending_approval',
    'isPending',
    'is_pending',
    'isPendingApproval',
    'is_pending_approval',
    'awaitingApproval',
    'awaiting_approval',
  ];
  for (final key in flags) {
    final value = json[key];
    if (value == true || value == 1 || value == 'true' || value == '1') {
      return 'pending_approval';
    }
  }

  const keys = [
    'approvalStatus',
    'approval_status',
    'status',
    'poStatus',
    'po_status',
    'orderStatus',
    'order_status',
    'state',
    'workflowStatus',
    'workflow_status',
    'documentStatus',
  ];
  final found = <String>[];
  for (final key in keys) {
    final text = _statusText(json[key]);
    if (text != null && text.isNotEmpty) found.add(text);
  }
  for (final text in found) {
    if (_isPendingStatus(text)) return text;
  }
  return found.isEmpty ? '' : found.first;
}

String? _statusText(dynamic value) {
  if (value is Map) {
    return _firstNonEmpty([
      _plain(value['label']),
      _plain(value['name']),
      _plain(value['code']),
      _plain(value['key']),
      _plain(value['value']),
      _plain(value['status']),
    ]);
  }
  if (value is bool || value is num) return null;
  return _plain(value);
}

String _firstString(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value == null) continue;
    final text = value.toString().trim();
    if (text.isNotEmpty && text != 'null') return text;
  }
  return '';
}

String? _party(Map<String, dynamic> json) {
  final name = _partyName(json);
  if (name != null) return name;
  final sale = json['sale'];
  if (sale is Map) {
    final fromSale = _partyName(Map<String, dynamic>.from(sale));
    if (fromSale != null) return fromSale;
  }
  final prospect = _prospect(json);
  if (_isPartyName(prospect) && !_looksLikeDocCode(prospect!)) return prospect;
  return null;
}

String? _partyName(Map<String, dynamic> json) {
  final direct = _firstString(json, const [
    'companyName',
    'company_name',
    'customerName',
    'customer_name',
    'vendorName',
    'vendor_name',
    'clientName',
    'client_name',
    'partyName',
    'party_name',
  ]);
  if (_isPartyName(direct)) return direct;
  for (final key in const ['company', 'customer', 'vendor', 'client', 'party']) {
    final name = _nestedName(json[key]);
    if (_isPartyName(name)) return name;
  }
  return null;
}

bool _isPartyName(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty || text == 'null') return false;
  if (RegExp(r'^\d+$').hasMatch(text)) return false;
  if (RegExp(r'^[0-9a-fA-F]{16,}$').hasMatch(text)) return false;
  if (RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F-]{13,}$').hasMatch(text)) return false;
  if (_looksLikeDocCode(text)) return false;
  return true;
}

bool _looksLikeDocCode(String text) {
  return RegExp(r'^[A-Za-z]{1,8}[-_/]\d').hasMatch(text.trim());
}

String? _amount(Map<String, dynamic> json) {
  for (final key in const [
    'grandTotal',
    'totalAmount',
    'invoiceTotal',
    'netTotal',
    'total',
    'amount',
  ]) {
    final value = json[key];
    if (value is num) {
      final text = value == value.roundToDouble()
          ? value.toStringAsFixed(0)
          : value.toStringAsFixed(2);
      return text;
    }
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

String? _dateLabel(Map<String, dynamic> json) {
  final raw = _firstString(json, const [
    'invoiceDate',
    'billDate',
    'quotationDate',
    'orderDate',
    'date',
    'createdAt',
  ]);
  if (raw.isEmpty) return null;
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  final local = parsed.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}

String? _notes(Map<String, dynamic> json) {
  final parts = <String>[];
  for (final key in const [
    'notesOverall',
    'notes_overall',
    'customerNotes',
    'customerNote',
    'internalNote',
    'internal_note',
    'notes',
    'note',
    'remarks',
  ]) {
    for (final text in _notePieces(json[key])) {
      if (parts.contains(text)) continue;
      parts.add(text);
    }
  }
  if (parts.isEmpty) return null;
  return parts.join('\n\n');
}

Iterable<String> _notePieces(dynamic value) sync* {
  if (value == null) return;
  if (value is List) {
    for (final entry in value) {
      yield* _notePieces(entry);
    }
    return;
  }
  if (value is Map) {
    final map = Map<String, dynamic>.from(value);
    for (final key in const [
      'text',
      'body',
      'content',
      'note',
      'notes',
      'message',
      'value',
    ]) {
      if (!map.containsKey(key)) continue;
      yield* _notePieces(map[key]);
      return;
    }
    return;
  }
  var text = value.toString().trim();
  if (text.isEmpty || text == 'null' || text == '[]' || text == '{}') return;
  text = text
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  const skip = {
    'no note',
    'no notes',
    'n/a',
    'na',
    'none',
    '-',
    'null',
    'undefined',
  };
  if (skip.contains(text.toLowerCase())) return;
  if (text.length > 2000) {
    text = '${text.substring(0, 2000).trim()}…';
  }
  if (text.isNotEmpty) yield text;
}

List<ApprovalLine> _lines(Map<String, dynamic> json, String? currency) {
  List<dynamic>? raw;
  for (final key in const [
    'items',
    'lineItems',
    'lines',
    'products',
    'entries',
    'invoiceItems',
    'billItems',
    'purchaseOrderItems',
  ]) {
    final value = json[key];
    if (value is List && value.isNotEmpty) {
      raw = value;
      break;
    }
  }
  if (raw == null) return const [];
  final lines = <ApprovalLine>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final item = Map<String, dynamic>.from(entry);
    final nestedItem = _nestedName(item['item'] ?? item['product']);
    final description = _plain(item['description'] ?? item['particular']);
    final title = _firstNonEmpty([
      nestedItem,
      description,
      _plain(item['name']),
      _plain(item['itemName']),
      _plain(item['title']),
      _plain(item['productName']),
    ]);
    final rawNote = _plain(item['lineNote'] ?? item['note'] ?? item['remarks']);
    final note = rawNote ??
        (description != null && description != title ? description : null);
    final vendor = _firstNonEmpty([
      _nestedName(item['vendor']),
      _plain(item['vendorName']),
      _nestedName(item['supplier']),
      _plain(item['supplierName']),
    ]);
    final account = _firstNonEmpty([
      _nestedName(item['account']),
      _plain(item['accountName']),
      _plain(item['expenseAccount']),
    ]);
    final qty = _qtyLabel(item);
    final buying = _moneyOf(
      item['unitBuyingPrice'] ?? item['unitBuying'] ?? item['buyingPrice'],
      currency,
    );
    final rate = _moneyOf(
      item['unitSellingPrice'] ??
          item['unitSelling'] ??
          item['unitPrice'] ??
          item['rate'] ??
          item['price'],
      currency,
    );
    final vat = _percentOf(item['vatPercent'] ?? item['vat'] ?? item['taxPercent']);
    final amount = _moneyOf(
      item['lineTotal'] ??
          item['totalSelling'] ??
          item['amount'] ??
          item['total'] ??
          item['lineAmount'],
      currency,
    );
    final gp = _moneyOf(
      item['totalGp'] ?? item['totalGP'] ?? item['unitGp'] ?? item['profitPerUnit'],
      currency,
    );
    final extra = _lineExtra(item);
    final meta = _lineMeta(item);
    if (title == null &&
        note == null &&
        vendor == null &&
        account == null &&
        meta == null) {
      continue;
    }
    lines.add(
      ApprovalLine(
        title: title ?? 'Item',
        meta: meta,
        note: note,
        vendor: vendor,
        account: account,
        qty: qty,
        buying: buying,
        rate: rate,
        vat: vat,
        amount: amount,
        gp: gp,
        extra: extra,
      ),
    );
  }
  return lines;
}

String? _lineMeta(Map<String, dynamic> item) {
  final parts = <String>[];
  final qty = item['quantity'] ?? item['qty'];
  if (qty != null) {
    final unit = _plain(item['unit'] ?? item['uom']);
    final qtyText = qty is num && qty == qty.roundToDouble()
        ? qty.toInt().toString()
        : qty.toString();
    parts.add(unit == null ? 'Qty $qtyText' : 'Qty $qtyText $unit');
  }
  final price = item['unitSellingPrice'] ??
      item['unitPrice'] ??
      item['rate'] ??
      item['price'];
  if (price is num) parts.add(_money(price));
  final total = item['lineTotal'] ?? item['total'] ?? item['amount'];
  if (total is num && total != price) parts.add('Total ${_money(total)}');
  if (parts.isEmpty) return null;
  return parts.join(' · ');
}

List<ApprovalFact> _facts(Map<String, dynamic> json, ApprovalKind kind) {
  final facts = <ApprovalFact>[];
  void add(String label, String? value) {
    var text = value?.trim() ?? '';
    if (text.isEmpty || text == 'None') return;
    if (kind == ApprovalKind.quote && _isSystemApprovalStatus(text)) {
      text = 'Pending approval';
    }
    if (facts.any((fact) => fact.label == label && fact.value == text)) return;
    facts.add(ApprovalFact(label: label, value: text));
  }

  void absorb(String label, dynamic value) {
    if (value == null || _isEmptyField(value)) return;
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final bits = <String>[];
      final nested = <MapEntry<String, dynamic>>[];
      for (final entry in map.entries) {
        if (_skipFact(entry.key) || entry.value == null) continue;
        if (entry.value is Map || entry.value is List) {
          nested.add(MapEntry(entry.key, entry.value));
          continue;
        }
        final bit = _factValue(entry.key, entry.value);
        if (bit == null || bit == 'None') continue;
        bits.add('${_humanKey(entry.key)}: $bit');
      }
      if (bits.isNotEmpty) {
        add(label, bits.join('\n'));
      } else {
        add(label, _person(map));
      }
      for (final entry in nested) {
        absorb('$label ${_humanKey(entry.key)}', entry.value);
      }
      return;
    }
    if (value is List) {
      final scalars = <String>[];
      var index = 1;
      for (final entry in value) {
        if (entry is Map || entry is List) {
          absorb(value.length == 1 ? label : '$label $index', entry);
          index++;
          continue;
        }
        final bit = _factValue(label, entry);
        if (bit != null && bit != 'None') scalars.add(bit);
      }
      if (scalars.isNotEmpty) add(label, scalars.join(', '));
      return;
    }
    add(label, _factValue(label, value));
  }

  final sale = json['sale'];
  if (sale is Map) {
    final map = Map<String, dynamic>.from(sale);
    add('Deal', _plain(map['prospect'] ?? map['title'] ?? map['name']));
    absorb('Deal details', map);
  }
  add('Created by', _person(json['createdByUser'] ?? json['createdBy']));
  add('Approved by', _person(json['approvedByUser'] ?? json['approvedBy']));

  for (final entry in json.entries) {
    if (_skipFact(entry.key) || entry.key == 'sale') continue;
    absorb(_humanKey(entry.key), entry.value);
  }
  return facts;
}

String? _lineExtra(Map<String, dynamic> item) {
  const used = {
    'item',
    'product',
    'description',
    'particular',
    'name',
    'itemName',
    'title',
    'productName',
    'lineNote',
    'note',
    'remarks',
    'vendor',
    'vendorName',
    'supplier',
    'supplierName',
    'account',
    'accountName',
    'expenseAccount',
    'quantity',
    'qty',
    'unit',
    'uom',
    'unitBuyingPrice',
    'unitBuying',
    'buyingPrice',
    'unitSellingPrice',
    'unitSelling',
    'unitPrice',
    'rate',
    'price',
    'vatPercent',
    'vat',
    'taxPercent',
    'lineTotal',
    'totalSelling',
    'amount',
    'total',
    'lineAmount',
    'totalGp',
    'totalGP',
    'unitGp',
    'profitPerUnit',
  };
  final parts = <String>[];
  for (final entry in item.entries) {
    if (used.contains(entry.key) || _skipFact(entry.key)) continue;
    final text = _factValue(entry.key, entry.value);
    if (text == null || text == 'None') continue;
    parts.add('${_humanKey(entry.key)}: $text');
  }
  if (parts.isEmpty) return null;
  return parts.join('\n');
}

bool _skipFact(String key) {
  const blocked = {
    'id',
    '_id',
    'status',
    'approvalStatus',
    'state',
    'items',
    'lineItems',
    'lines',
    'products',
    'entries',
    'invoiceItems',
    'billItems',
    'purchaseOrderItems',
    'notes',
    'note',
    'notesOverall',
    'remarks',
    'internalNote',
    'password',
    'token',
    'createdAt',
    'updatedAt',
    'deletedAt',
    'company',
    'customer',
    'vendor',
    'client',
    'sale',
    'createdBy',
    'createdByUser',
    'pricingAssigneeUser',
    'assignee',
    'assigneeUser',
    'approvedBy',
    'approvedByUser',
    'companyName',
    'customerName',
    'vendorName',
    'clientName',
    'partyName',
    'prospect',
    'grandTotal',
    'totalAmount',
    'invoiceTotal',
    'netTotal',
    'total',
    'amount',
    'quotationNumber',
    'quoteNumber',
    'invoiceNumber',
    'billNumber',
    'poNumber',
    'purchaseOrderNumber',
    'number',
    'docNumber',
    'code',
    'invoiceDate',
    'billDate',
    'quotationDate',
    'orderDate',
    'date',
    'dueDate',
    'validUntil',
    'paymentTerms',
    'paymentTerm',
    'terms',
    'termsAndConditions',
    'termsConditions',
    'subject',
    'version',
    'revision',
    'quoteVersion',
    'salesPerson',
    'salesperson',
    'salesPersonName',
    'kam',
    'kamName',
    'billingAddress',
    'shippingAddress',
    'address',
    'companyAddress',
    'currency',
    'currencyCode',
    'subTotal',
    'subtotal',
    'discount',
    'discountAmount',
    'discountPercent',
    'vatPercent',
    'vatAmount',
    'tax',
    'taxAmount',
    'taxPercent',
    'totalGp',
    'totalGP',
    'grossProfit',
    'prospectName',
    'title',
  };
  if (blocked.contains(key)) return true;
  final lower = key.toLowerCase();
  return lower == 'id' || lower.endsWith('id');
}

String? _factValue(String key, dynamic value) {
  if (value == null || _isEmptyField(value)) return null;
  if (value is Map) return _person(value);
  if (value is List) {
    final parts = value
        .map((entry) => _factValue(key, entry))
        .whereType<String>()
        .toList();
    if (parts.isEmpty) return null;
    return parts.join(', ');
  }
  if (value is bool) return value ? 'Yes' : 'No';
  if (key.toLowerCase().contains('percent') && value is num) {
    final shown =
        value == value.roundToDouble() ? value.toInt().toString() : '$value';
    return '$shown%';
  }
  if (value is num) {
    if (_isMoneyKey(key)) return _money(value);
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }
  var text = _plain(value);
  if (text == null) return null;
  if (text.contains('<')) {
    text = text
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .trim();
    if (text.isEmpty) return null;
  }
  final parsed = DateTime.tryParse(text);
  if (parsed != null && text.contains('-') && text.length >= 8 && text.length <= 40) {
    return _formatDay(parsed);
  }
  return text;
}

bool _isMoneyKey(String key) {
  final lower = key.toLowerCase();
  return lower.contains('amount') ||
      lower.contains('total') ||
      lower.contains('price') ||
      lower.contains('cost');
}

String _money(num value) {
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return '${AppConstants.currencySymbol}$text';
}

String? _person(dynamic value) {
  if (value is Map) {
    final name = _firstString(
      Map<String, dynamic>.from(value),
      const ['name', 'fullName', 'displayName', 'email'],
    );
    return name.isEmpty ? null : name;
  }
  final text = _plain(value);
  if (text == null) return null;
  if (text.contains('-') && text.length > 20) return null;
  return text;
}

bool _isEmptyField(dynamic value) {
  if (value == null) return false;
  if (value is List) return value.isEmpty;
  if (value is Map) return value.isEmpty;
  final text = value.toString().trim();
  return text.isEmpty || text == '[]' || text == '{}' || text == 'null';
}

String? _plain(dynamic value) {
  if (value == null) return null;
  if (value is List) {
    final parts = <String>[];
    for (final entry in value) {
      final text = _plain(entry);
      if (text == null || text == 'None') continue;
      parts.add(text);
    }
    return parts.isEmpty ? null : parts.join(', ');
  }
  if (value is Map) {
    if (value.isEmpty) return null;
    return _nestedName(value);
  }
  final text = value.toString().trim();
  if (text.isEmpty || text == 'null' || text == '[]' || text == '{}') {
    return null;
  }
  return text;
}

String _humanKey(String key) {
  final spaced = key
      .replaceAll('_', ' ')
      .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}');
  if (spaced.isEmpty) return key;
  return spaced[0].toUpperCase() + spaced.substring(1);
}

String _formatDay(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = date.toLocal();
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}

String? _firstNonEmpty(List<String?> values) {
  for (final value in values) {
    final text = value?.trim() ?? '';
    if (text.isNotEmpty) return text;
  }
  return null;
}

String? _nestedName(dynamic value) {
  if (value is Map) {
    return _firstNonEmpty([
      _plain(value['name']),
      _plain(value['companyName']),
      _plain(value['displayName']),
      _plain(value['title']),
      _plain(value['label']),
    ]);
  }
  return _plain(value);
}

String? _optionalText(Map<String, dynamic> json, List<String> keys) {
  final text = _firstString(json, keys);
  return text.isEmpty ? null : text;
}

String? _currencyCode(Map<String, dynamic> json) {
  final raw = _firstString(json, const ['currencyCode', 'currency']);
  if (raw.isEmpty) return null;
  final code = raw.trim().toUpperCase();
  if (code.length > 4) return null;
  return code;
}

String? _dueLabel(Map<String, dynamic> json) {
  final raw = _firstString(json, const ['dueDate', 'validUntil']);
  if (raw.isEmpty) return null;
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  return _formatDay(parsed);
}

String? _versionLabel(Map<String, dynamic> json) {
  final raw = _firstString(json, const ['version', 'revision', 'quoteVersion']);
  if (raw.isEmpty) return null;
  final lower = raw.toLowerCase();
  if (lower.startsWith('v')) return raw;
  return 'v$raw';
}

String? _salesperson(Map<String, dynamic> json) {
  return _person(
    json['salesPerson'] ??
        json['salesperson'] ??
        json['salesPersonUser'] ??
        json['kam'] ??
        json['kamUser'] ??
        json['pricingAssigneeUser'] ??
        json['assigneeUser'] ??
        json['assignee'],
  );
}

String? _address(Map<String, dynamic> json) {
  for (final key in const [
    'billingAddress',
    'companyAddress',
    'address',
    'shippingAddress',
  ]) {
    final value = json[key];
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final line = _firstNonEmpty([
        _plain(map['fullAddress']),
        _plain(map['formatted']),
        _plain(map['line1']),
        _plain(map['street']),
        _plain(map['address']),
      ]);
      if (line != null) return line;
    }
    final text = _plain(value);
    if (text != null && !text.startsWith('{')) return text;
  }
  return null;
}

String? _prospect(Map<String, dynamic> json) {
  final direct = _firstNonEmpty([
    _plain(json['prospect']),
    _plain(json['prospectName']),
    _nestedName(json['prospect']),
  ]);
  if (direct != null) return direct;
  final sale = json['sale'];
  if (sale is Map) {
    return _plain(sale['prospect'] ?? sale['title'] ?? sale['name']);
  }
  return null;
}

String? _shortTerms(Map<String, dynamic> json) {
  final text = _blockText(json['paymentTerms'] ?? json['paymentTerm']);
  if (text == null || text.length > 80) return null;
  return text;
}

String? _termsBody(Map<String, dynamic> json) {
  final dedicated =
      _blockText(json['termsAndConditions'] ?? json['termsConditions']);
  if (dedicated != null) return dedicated;
  final terms = _blockText(json['terms']);
  if (terms != null && terms.length > 80) return terms;
  final payment = _blockText(json['paymentTerms'] ?? json['paymentTerm']);
  if (payment != null && payment.length > 80) return payment;
  return null;
}

String? _blockText(dynamic value) {
  if (value is List) {
    final lines = value.map(_plain).whereType<String>().toList();
    if (lines.isEmpty) return null;
    return lines.map((line) => line.startsWith('-') ? line : '- $line').join('\n');
  }
  if (value is Map) return _nestedName(value);
  return _plain(value);
}

String? _moneyField(
  Map<String, dynamic> json,
  List<String> keys,
  String? currency,
) {
  for (final key in keys) {
    if (!json.containsKey(key)) continue;
    final shown = _moneyOf(json[key], currency);
    if (shown != null) return shown;
  }
  return null;
}

String? _percentField(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    if (!json.containsKey(key)) continue;
    final shown = _percentOf(json[key]);
    if (shown != null) return shown;
  }
  return null;
}

String? _qtyLabel(Map<String, dynamic> item) {
  final qty = item['quantity'] ?? item['qty'];
  if (qty == null) return null;
  final number = qty is num ? qty : num.tryParse(qty.toString());
  if (number == null) return qty.toString();
  final qtyText = number == number.roundToDouble()
      ? number.toInt().toString()
      : number.toString();
  final unit = _plain(item['unit'] ?? item['uom']);
  return unit == null ? qtyText : '$qtyText $unit';
}

String? _moneyOf(dynamic value, String? currency) {
  final number = _asNum(value);
  if (number == null) return null;
  return '${_currencyMark(currency)}${_formatAmount(number)}';
}

String? _percentOf(dynamic value) {
  if (value is String && value.contains('%')) return value.trim();
  final number = _asNum(value);
  if (number == null) return null;
  final shown = number == number.roundToDouble()
      ? number.toInt().toString()
      : number.toString();
  return '$shown%';
}

num? _asNum(dynamic value) {
  if (value is num) return value;
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.\-]'), '');
    if (cleaned.isEmpty || cleaned == '-' || cleaned == '.') return null;
    return num.tryParse(cleaned);
  }
  return null;
}

String _currencyMark(String? code) {
  switch ((code ?? '').toUpperCase()) {
    case 'USD':
      return '\$';
    case 'EUR':
      return '€';
    case 'GBP':
      return '£';
    case 'BDT':
    case '':
      return AppConstants.currencySymbol;
    default:
      return '$code ';
  }
}

String _formatAmount(num value) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    final remaining = whole.length - i;
    if (i > 0 && remaining % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  final text = '${buf.toString()}.${parts[1]}';
  return negative ? '-$text' : text;
}

String approvalMoneyCode(String? currency, String amount) {
  final code = (currency ?? '').trim().toUpperCase();
  if (code.isEmpty) return amount;
  final number = amount.replaceFirst(RegExp(r'^[^\d-]+'), '').trim();
  return '$code $number';
}
