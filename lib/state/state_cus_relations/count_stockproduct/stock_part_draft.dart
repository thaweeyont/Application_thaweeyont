import 'dart:convert';

import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_item_api.dart';
import 'stock_scan_draft.dart'; // DraftSerial

// ═════════════ ฉบับร่างการตรวจนับอะไหล่ (ยังไม่บันทึก) ═════════════

/// อะไหล่หนึ่งรายการ (itemId) พร้อมเลขเครื่องที่สแกนไว้ และ/หรือจำนวนที่นับ
class PartEntry {
  final PartItem item;
  final List<DraftSerial> serials = []; // เรียงเก่า → ใหม่
  int? qty; // จำนวนที่นับ (null = ยังไม่ได้กรอก)
  final DateTime time; // เวลาที่เริ่มตรวจนับรายการนี้ (ใช้จัดกลุ่มตอนบันทึก)
  PartEntry(this.item) : time = DateTime.now();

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

  /// ยกเลิกรายการของอะไหล่นี้ทั้งหมด (เลขเครื่องและจำนวน)
  void removeItem(PartItem it) {
    if (_entries.remove(it.itemId) != null) notifyListeners();
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}${t.minute.toString().padLeft(2, '0')}';

  /// body ของ inventorycount/part/save:
  /// { note, stockArrs: [ { time: "HHmm", items: [ {id, qty} ] } ] }
  /// - id = itemId ของอะไหล่ (จาก inventorycount/part/itemList)
  /// - จัดกลุ่มตามเวลาที่เริ่มตรวจนับรายการนั้น (ไม่มี whId)
  /// - เลขเครื่อง (ถ้ามี) ส่งเป็น {id, serials: [...]} เหมือนของสินค้า
  ///   TODO: ยืนยันกับ backend ว่า API อะไหล่รับ serials หรือไม่ (ตัวอย่างมีแต่ qty)
  Map<String, dynamic> toBody({String note = ''}) {
    final byTime = <String, List<Map<String, dynamic>>>{};
    for (final e in entries) {
      final list = byTime.putIfAbsent(_hhmm(e.time), () => []);
      if (e.qty != null) list.add({'id': e.item.itemId, 'qty': e.qty});
      if (e.serials.isNotEmpty) {
        list.add({
          'id': e.item.itemId,
          'serials': e.serials.map((s) => s.serial).toList(),
        });
      }
    }
    final times = byTime.keys.toList()..sort();
    return {
      'note': note,
      'stockArrs': [
        for (final t in times) {'time': t, 'items': byTime[t]},
      ],
    };
  }
}

/// เรียก API บันทึก (inventorycount/part/save) พร้อมหน้าโหลดและแจ้งผล
/// ใช้หมายเหตุที่กรอกไว้ใน draft.note — สำเร็จ → ล้างฉบับร่าง แล้วคืน true
Future<bool> savePartDraft(BuildContext context, PartDraft draft) async {
  FocusScope.of(context).unfocus();
  if (!draft.hasUnsaved) {
    showAppAlert(context, 'แจ้งเตือน', 'ยังไม่มีรายการที่ต้องบันทึก',
        type: AlertType.info);
    return false;
  }

  final body = draft.toBody(note: draft.note.trim());
  debugPrint('[บันทึกอะไหล่] ส่ง inventorycount/part/save body:\n'
      '${const JsonEncoder.withIndent('  ').convert(body)}');

  showProgressLoading(context);
  Map<String, dynamic>? res;
  Object? error;
  try {
    res = await StockItemApi.savePartCount(context, body);
  } catch (e) {
    error = e;
  }

  if (error is SessionExpiredException) return false; // ไปหน้า Login แล้ว
  if (!context.mounted) return false;
  Navigator.pop(context); // ปิด loading

  if (error != null) {
    final msg = error is ApiException ? error.message : 'กรุณาแจ้งผู้ดูแลระบบ';
    showAppAlert(context, 'แจ้งเตือน', msg, type: AlertType.error);
    return false;
  }
  if (res?['status'] != 'success') {
    showAppAlert(context, 'บันทึกไม่สำเร็จ',
        '${res?['message'] ?? 'กรุณาแจ้งผู้ดูแลระบบ'}',
        type: AlertType.error);
    return false;
  }

  draft.note =
      ''; // ล้างหมายเหตุก่อน เพื่อให้หน้าจอที่ฟังอยู่ล้างช่องหมายเหตุตามตอน clear()
  draft.clear();
  await showAppAlert(context, 'สำเร็จ', 'บันทึกข้อมูลเรียบร้อย',
      type: AlertType.success);
  return true;
}
