import 'dart:convert';

import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_scan_draft.dart'; // DraftSerial

// ═════════════ ฉบับร่างการตรวจนับอะไหล่ (ยังไม่บันทึก) ═════════════

/// อะไหล่หนึ่งรายการ (itemId) พร้อมเลขเครื่องที่สแกนไว้ และ/หรือจำนวนที่นับ
class PartEntry {
  final PartItem item;
  final List<DraftSerial> serials = []; // เรียงเก่า → ใหม่
  int? qty; // จำนวนที่นับ (null = ยังไม่ได้กรอก)
  PartEntry(this.item);

  bool get isEmpty => serials.isEmpty && qty == null;
}

/// เก็บรายการอะไหล่ที่สแกน/นับไว้ทั้งหมดก่อนกดบันทึก (หลายรายการ)
/// ทำงานเหมือน [ScanDraft] + [QtyDraft] ของสินค้า แต่อยู่ในที่เดียว
/// เก็บตาม itemId ของอะไหล่ ไม่ปนกับฉบับร่างของสินค้า
class PartDraft extends ChangeNotifier {
  final Map<String, PartEntry> _entries = {}; // key = itemId

  /// หมายเหตุของการบันทึก (ใช้ร่วมกันทุกหน้า) ไม่แจ้งผู้ฟังทุกครั้งที่พิมพ์
  String note = '';

  List<PartEntry> get entries => [
        for (final e in _entries.values)
          if (!e.isEmpty) e
      ];

  bool get hasUnsaved => entries.isNotEmpty;
  int get itemCount => entries.length;
  int get serialCount =>
      _entries.values.fold(0, (sum, e) => sum + e.serials.length);
  int get totalQty => _entries.values.fold(0, (sum, e) => sum + (e.qty ?? 0));

  /// เลขเครื่องของอะไหล่นี้ (ใหม่สุดก่อน)
  List<DraftSerial> serialsOf(PartItem it) {
    final e = _entries[it.itemId];
    return e == null ? [] : e.serials.reversed.toList();
  }

  int serialCountOf(PartItem it) => _entries[it.itemId]?.serials.length ?? 0;
  int? qtyOf(PartItem it) => _entries[it.itemId]?.qty;

  bool _exists(String serial) =>
      _entries.values.any((e) => e.serials.any((s) => s.serial == serial));

  /// เพิ่มเลขเครื่อง — คืน false ถ้าซ้ำกับที่สแกนไว้แล้ว (ทั้งฉบับร่าง)
  bool addSerial(PartItem it, String serial) {
    if (_exists(serial)) return false;
    final e = _entries.putIfAbsent(it.itemId, () => PartEntry(it));
    e.serials.add(DraftSerial(serial, DateTime.now()));
    notifyListeners();
    return true;
  }

  void removeSerial(PartItem it, String serial) {
    final e = _entries[it.itemId];
    if (e == null) return;
    e.serials.removeWhere((s) => s.serial == serial);
    if (e.isEmpty) _entries.remove(it.itemId);
    notifyListeners();
  }

  void setQty(PartItem it, int qty) {
    final e = _entries.putIfAbsent(it.itemId, () => PartEntry(it));
    e.qty = qty;
    notifyListeners();
  }

  void clearQty(PartItem it) {
    final e = _entries[it.itemId];
    if (e == null || e.qty == null) return;
    e.qty = null;
    if (e.isEmpty) _entries.remove(it.itemId);
    notifyListeners();
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  /// body ชั่วคราว (รูปแบบเดียวกับของสินค้า แต่ยังไม่มี whId) — ปรับตาม API บันทึกอะไหล่
  /// { note, items: [ {id: itemId, serials: [...]} | {id: itemId, qty: n} ] }
  /// id = itemId ของอะไหล่ที่ได้จาก inventorycount/part/itemList
  Map<String, dynamic> toBody({String note = ''}) {
    return {
      'note': note,
      'items': [
        for (final e in entries) ...[
          if (e.qty != null) {'id': e.item.itemId, 'qty': e.qty},
          if (e.serials.isNotEmpty)
            {
              'id': e.item.itemId,
              'serials': e.serials.map((s) => s.serial).toList(),
            },
        ]
      ],
    };
  }
}

/// กดบันทึกอะไหล่
/// TODO: ยังไม่ได้เชื่อม API บันทึกอะไหล่ (รอ endpoint และรูปแบบ body)
/// ตอนนี้พิมพ์ body ที่จะส่งใน Debug Console เท่านั้น
Future<bool> savePartDraft(BuildContext context, PartDraft draft) async {
  FocusScope.of(context).unfocus();
  if (!draft.hasUnsaved) {
    showAppAlert(context, 'แจ้งเตือน', 'ยังไม่มีรายการที่ต้องบันทึก',
        type: AlertType.info);
    return false;
  }
  final body = draft.toBody(note: draft.note.trim());
  debugPrint('[บันทึกอะไหล่] body (รูปแบบชั่วคราว รอ API บันทึก):\n'
      '${const JsonEncoder.withIndent('  ').convert(body)}');
  showAppAlert(
    context,
    'แจ้งเตือน',
    'ยังไม่ได้เชื่อม API บันทึกอะไหล่\n(พิมพ์ข้อมูลที่จะส่งไว้ใน Debug Console แล้ว)',
    type: AlertType.info,
  );
  return false;
}