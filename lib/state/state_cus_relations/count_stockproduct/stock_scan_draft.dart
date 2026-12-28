import 'dart:convert';

import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_item_api.dart';

/// รวมฉบับร่างของทั้งสองแท็บเป็น body เดียว
/// API บันทึกรับหลายรายการ หลายคลังในคำขอเดียว: แต่ละคลัง (whId) มี items ทั้งแบบ
/// {id, qty} (นับจำนวน) และ {id, serials} (สแกนเลขเครื่อง) รวมอยู่ด้วยกัน
Map<String, dynamic> buildCombinedBody(
  ScanDraft scan,
  QtyDraft qty, {
  String note = '',
}) {
  final byWh = <String, Map<String, dynamic>>{}; // whId → {whId, time, items}

  void merge(Map<String, dynamic> body) {
    for (final a in (body['stockArrs'] as List)) {
      final m = a as Map<String, dynamic>;
      final wh = m['whId'] as String;
      final cur = byWh.putIfAbsent(
          wh, () => {'whId': wh, 'time': m['time'], 'items': <dynamic>[]});
      // เวลา "HHmm" เทียบเป็นข้อความได้ → เก็บเวลาที่เร็วที่สุดของคลังนั้น
      if ((m['time'] as String).compareTo(cur['time'] as String) < 0) {
        cur['time'] = m['time'];
      }
      (cur['items'] as List).addAll(m['items'] as List);
    }
  }

  merge(qty.toBody());
  merge(scan.toBody());

  final whIds = byWh.keys.toList()..sort();
  return {
    'note': note,
    'stockArrs': [for (final k in whIds) byWh[k]!],
  };
}

/// จำนวนสินค้าที่รอบันทึก (นับสินค้าที่มีทั้งเลขเครื่องและจำนวนเป็น 1 รายการ)
int combinedItemCount(ScanDraft scan, QtyDraft qty) =>
    {...scan.keys, ...qty.keys}.length;

/// พิมพ์ฉบับร่างรวม (ทั้งสองแท็บ ทุกคลัง) ในรูปแบบ body ที่พร้อมส่ง API
/// ใช้ตรวจว่าข้อมูลครบก่อนต่อ API — หมายเหตุ (note) จะใส่ตอนกดบันทึกทั้งหมด
void printCombinedDraft(ScanDraft scan, QtyDraft qty) {
  final body = buildCombinedBody(scan, qty);
  final whCount = (body['stockArrs'] as List).length;
  debugPrint('[ฉบับร่างรวม] $whCount คลัง | '
      'สแกนเลขเครื่อง ${scan.serialCount} เลขเครื่อง / ${scan.itemCount} สินค้า | '
      'นับจำนวน ${qty.itemCount} สินค้า (${qty.totalQty} ชิ้น)\n'
      'พร้อมส่ง API:\n${const JsonEncoder.withIndent('  ').convert(body)}');
}

// ═════════════ ฉบับร่างการสแกน (ยังไม่บันทึก) ═════════════

/// เลขเครื่องหนึ่งตัวที่สแกน/กรอกแล้ว
class DraftSerial {
  final String serial;
  final DateTime time;
  const DraftSerial(this.serial, this.time);
}

/// สินค้าหนึ่งรายการ (itemId + whId) พร้อมเลขเครื่องที่สแกนไว้
class DraftEntry {
  final StockItem item;
  final List<DraftSerial> serials = []; // เรียงเก่า → ใหม่
  DraftEntry(this.item);
}

/// เก็บรายการที่สแกนไว้ทั้งหมดก่อนกดบันทึกครั้งเดียว (สแกนได้หลายสินค้า หลายคลัง)
/// อยู่ที่หน้าหลักของเมนู ส่งต่อให้หน้าสแกนผ่าน constructor
class ScanDraft extends ChangeNotifier {
  final Map<String, DraftEntry> _entries = {};

  /// หมายเหตุของการบันทึก (ใช้ร่วมกันทุกหน้า เพราะ API รับ note ชุดเดียว)
  /// เก็บเป็นฟิลด์ธรรมดา ไม่แจ้งเตือนผู้ฟังทุกครั้งที่พิมพ์
  String note = '';

  /// คีย์ (whId|itemId) ของสินค้าที่มีเลขเครื่องค้างอยู่
  Set<String> get keys => {
        for (final e in _entries.entries)
          if (e.value.serials.isNotEmpty) e.key
      };

  String _key(StockItem it) => '${it.whId}|${it.itemId}';

  /// เลขเครื่องของสินค้านี้ (เรียกใหม่สุดก่อน)
  List<DraftSerial> serialsOf(StockItem it) {
    final e = _entries[_key(it)];
    return e == null ? [] : e.serials.reversed.toList();
  }

  int countOf(StockItem it) => _entries[_key(it)]?.serials.length ?? 0;

  bool get hasUnsaved => _entries.values.any((e) => e.serials.isNotEmpty);

  /// สินค้าที่มีเลขเครื่องค้างอยู่ (ใช้แสดงในหน้าตรวจสอบก่อนบันทึก)
  List<DraftEntry> get entries => [
        for (final e in _entries.values)
          if (e.serials.isNotEmpty) e
      ];
  int get itemCount =>
      _entries.values.where((e) => e.serials.isNotEmpty).length;
  int get serialCount =>
      _entries.values.fold(0, (sum, e) => sum + e.serials.length);

  /// ยกเลิกรายการของสินค้านี้ทั้งหมด (เลขเครื่องทุกตัวที่สแกนไว้)
  void removeItem(StockItem it) {
    if (_entries.remove(_key(it)) != null) notifyListeners();
  }

  bool _exists(String serial) =>
      _entries.values.any((e) => e.serials.any((s) => s.serial == serial));

  /// เพิ่มเลขเครื่อง — คืน false ถ้าซ้ำกับที่สแกนไว้แล้ว (ทั้งฉบับร่าง ไม่เฉพาะสินค้านี้)
  bool add(StockItem it, String serial) {
    if (_exists(serial)) return false;
    final e = _entries.putIfAbsent(_key(it), () => DraftEntry(it));
    e.serials.add(DraftSerial(serial, DateTime.now()));
    notifyListeners();
    return true;
  }

  void remove(StockItem it, String serial) {
    final k = _key(it);
    final e = _entries[k];
    if (e == null) return;
    e.serials.removeWhere((s) => s.serial == serial);
    if (e.serials.isEmpty) _entries.remove(k);
    notifyListeners();
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}${t.minute.toString().padLeft(2, '0')}';

  /// สร้าง body ตามรูปแบบตัวอย่างของ API บันทึก:
  /// { note, stockArrs: [ { whId, time: "HHmm", items: [ {id, serials:[...]} ] } ] }
  Map<String, dynamic> toBody({String note = ''}) {
    final byWh = <String, List<DraftEntry>>{};
    for (final e in _entries.values) {
      if (e.serials.isEmpty) continue;
      byWh.putIfAbsent(e.item.whId, () => []).add(e);
    }
    return {
      'note': note,
      'stockArrs': [
        for (final wh in byWh.entries)
          {
            'whId': wh.key,
            // เวลาที่สแกนรายการแรกของคลังนั้น
            'time': _hhmm(wh.value
                .expand((e) => e.serials)
                .map((s) => s.time)
                .reduce((a, b) => a.isBefore(b) ? a : b)),
            'items': [
              for (final e in wh.value)
                {
                  'id': e.item.itemId,
                  'serials': e.serials.map((s) => s.serial).toList(),
                }
            ],
          }
      ],
    };
  }
}

// ═════════════ ฉบับร่างการนับจำนวน (แท็บนับจำนวนสินค้า ไม่มีเลขเครื่อง) ═════════════

/// สินค้าหนึ่งรายการ (itemId + whId) ที่นับจำนวนไว้แล้ว รอบันทึก
class QtyEntry {
  final StockItem item;
  int qty; // จำนวนที่ตรวจจริง
  String
      note; // หมายเหตุของสินค้านี้ (API รับ note ชุดเดียวระดับบนสุด จึงยังไม่ได้ส่งค่านี้)
  final DateTime time;
  QtyEntry(this.item, this.qty, this.note, this.time);
}

/// เก็บจำนวนที่นับไว้ทั้งหมดก่อนกดบันทึกครั้งเดียว (หลายสินค้า หลายคลัง)
/// ทำงานเหมือน [ScanDraft] แต่เก็บเป็นจำนวน ไม่ใช่เลขเครื่อง
class QtyDraft extends ChangeNotifier {
  final Map<String, QtyEntry> _entries = {};

  /// คีย์ (whId|itemId) ของสินค้าที่กรอกจำนวนไว้
  Set<String> get keys => _entries.keys.toSet();

  String _key(StockItem it) => '${it.whId}|${it.itemId}';

  QtyEntry? entryOf(StockItem it) => _entries[_key(it)];

  bool get hasUnsaved => _entries.isNotEmpty;

  /// สินค้าที่กรอกจำนวนไว้ (ใช้แสดงในหน้าตรวจสอบก่อนบันทึก)
  List<QtyEntry> get entries => _entries.values.toList();
  int get itemCount => _entries.length;
  int get totalQty => _entries.values.fold(0, (sum, e) => sum + e.qty);

  /// เพิ่มหรือแก้ไขจำนวนของสินค้า (นับซ้ำ = ทับค่าเดิม)
  void setQty(StockItem it, int qty, {String note = ''}) {
    final k = _key(it);
    final old = _entries[k];
    if (old == null) {
      _entries[k] = QtyEntry(it, qty, note, DateTime.now());
    } else {
      old.qty = qty;
      old.note = note;
    }
    notifyListeners();
  }

  void remove(StockItem it) {
    if (_entries.remove(_key(it)) != null) notifyListeners();
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  /// body ตามรูปแบบตัวอย่างของ API บันทึก:
  /// { note, stockArrs: [ { whId, time: "HHmm", items: [ {id, qty} ] } ] }
  Map<String, dynamic> toBody({String note = ''}) {
    final byWh = <String, List<QtyEntry>>{};
    for (final e in _entries.values) {
      byWh.putIfAbsent(e.item.whId, () => []).add(e);
    }
    String hhmm(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}${t.minute.toString().padLeft(2, '0')}';
    return {
      'note': note,
      'stockArrs': [
        for (final wh in byWh.entries)
          {
            'whId': wh.key,
            // เวลาที่นับรายการแรกของคลังนั้น
            'time': hhmm(wh.value
                .map((e) => e.time)
                .reduce((a, b) => a.isBefore(b) ? a : b)),
            'items': [
              for (final e in wh.value) {'id': e.item.itemId, 'qty': e.qty}
            ],
          }
      ],
    };
  }
}

// ═════════════ กล่องข้อความ 2 ปุ่ม (ยืนยัน/ยกเลิก) ═════════════
/// กล่องยืนยันหน้าตาเดียวกับ showAppAlert แต่มี 2 ปุ่ม คืน true เมื่อกดปุ่มยืนยัน
Future<bool?> showAppConfirm(
  BuildContext context,
  String title,
  String message, {
  String confirmText = 'ตกลง',
  String cancelText = 'ยกเลิก',
  Color confirmColor = kBlue,
}) {
  final base = MyContant().h4normalStyle();
  const accent = Color(0xFFF5A623);
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                      color: accent, shape: BoxShape.circle),
                  child: const Icon(Icons.priority_high_rounded,
                      color: Colors.white, size: 34),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style: base.copyWith(
                    fontSize: 20, fontWeight: FontWeight.w600, color: kNavy)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: base.copyWith(
                    fontSize: 15, height: 1.5, color: Colors.grey.shade700)),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey.shade400),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text(cancelText,
                          style: base.copyWith(
                              fontSize: 16, color: Colors.grey.shade800)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: confirmColor,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text(confirmText,
                          style: base.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// ยกเลิกรายการที่รอบันทึกทั้งหมดของสินค้า (เลขเครื่อง + จำนวน + หมายเหตุ)
void clearCountDrafts(ScanDraft scan, QtyDraft qty) {
  scan.note =
      ''; // ล้างหมายเหตุก่อน เพื่อให้หน้าจอที่ฟังอยู่ล้างช่องหมายเหตุตามตอน clear()
  scan.clear();
  qty.clear();
}

// ═════════════ บันทึก (หน้าตรวจสอบและหน้าสินค้าเรียกใช้ร่วมกัน) ═════════════

/// เรียก API บันทึก (inventorycount/save) ด้วยฉบับร่างรวมทั้งสองแบบ (เลขเครื่อง + จำนวน)
/// ทุกสินค้า ทุกคลัง พร้อมหน้าโหลดและแจ้งผล สำเร็จ → ล้างฉบับร่าง แล้วคืน true
Future<bool> submitCountDraft(
  BuildContext context,
  ScanDraft scan,
  QtyDraft qty, {
  String note = '',
}) async {
  final body = buildCombinedBody(scan, qty, note: note);
  debugPrint('[บันทึก] ส่ง inventorycount/save body:\n'
      '${const JsonEncoder.withIndent('  ').convert(body)}');

  showProgressLoading(context);
  Map<String, dynamic>? res;
  Object? error;
  try {
    res = await StockItemApi.saveInventoryCount(context, body);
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

  scan.note =
      ''; // ล้างหมายเหตุก่อน เพื่อให้หน้าจอที่ฟังอยู่ล้างช่องหมายเหตุตามตอน clear()
  scan.clear();
  qty.clear();
  await showAppAlert(context, 'สำเร็จ', 'บันทึกข้อมูลเรียบร้อย',
      type: AlertType.success);
  return true;
}

/// กดบันทึกจากหน้าสินค้า: ใช้หมายเหตุที่กรอกไว้ในหน้านั้น แล้วบันทึกเลย
/// (ไม่ผ่านหน้าตรวจสอบ) — บันทึกฉบับร่างรวมทุกสินค้า ทุกคลัง
Future<bool> saveCountDraft(
    BuildContext context, ScanDraft scan, QtyDraft qty) async {
  FocusScope.of(context).unfocus();
  if (!(scan.hasUnsaved || qty.hasUnsaved)) {
    showAppAlert(context, 'แจ้งเตือน', 'ยังไม่มีรายการที่ต้องบันทึก',
        type: AlertType.info);
    return false;
  }
  return submitCountDraft(context, scan, qty, note: scan.note.trim());
}
