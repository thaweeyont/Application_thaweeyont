import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:application_thaweeyont/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_scan_draft.dart';

/// เปิดหน้า "ตรวจสอบก่อนบันทึก" (ใช้เมื่อกด "บันทึกทั้งหมด" จากหน้ารายการ)
Future<void> openSaveReview(
    BuildContext context, ScanDraft scan, QtyDraft qty) async {
  if (!(scan.hasUnsaved || qty.hasUnsaved)) {
    showAppAlert(context, 'แจ้งเตือน', 'ยังไม่มีรายการที่ต้องบันทึก',
        type: AlertType.info);
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => StockSaveReviewPage(scan: scan, qty: qty),
    ),
  );
}

class _WhGroup {
  final String whId;
  final String whName;
  final String branchName;
  final List<QtyEntry> qty = [];
  final List<DraftEntry> scan = [];
  _WhGroup(this.whId, this.whName, this.branchName);
}

/// แสดงรายการที่รอบันทึกทั้งหมด (ทั้งสองแท็บ) แยกตามคลัง ก่อนกดยืนยันบันทึก
class StockSaveReviewPage extends StatefulWidget {
  final ScanDraft scan;
  final QtyDraft qty;
  const StockSaveReviewPage({super.key, required this.scan, required this.qty});

  @override
  State<StockSaveReviewPage> createState() => _StockSaveReviewPageState();
}

class _StockSaveReviewPageState extends State<StockSaveReviewPage> {
  late final _noteCtrl = TextEditingController(text: widget.scan.note);
  final _scroll = ScrollController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    FocusScope.of(context).unfocus();
    final ok = await submitCountDraft(
      context,
      widget.scan,
      widget.qty,
      note: _noteCtrl.text.trim(),
    );
    if (ok && mounted)
      Navigator.of(context).pop(); // บันทึกสำเร็จ → กลับหน้ารายการ
  }

  Widget _chip(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: appText(color: fg, size: 12)),
      );

  Widget _card(Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kBlue.withValues(alpha: 0.12)),
        ),
        child: child,
      );

  // หัวการ์ด: ชื่อสินค้า + ปุ่มลบรายการนี้
  Widget _titleRow(StockItem it, VoidCallback onDelete) => Row(
        children: [
          Expanded(
            child: Text(_title(it),
                style: appText(
                    weight: FontWeight.w700, size: 14.5, color: Colors.black)),
          ),
          IconButton(
            tooltip: 'ยกเลิกรายการนี้',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, color: kErrFg, size: 22),
            onPressed: onDelete,
          ),
        ],
      );

  // หลังลบรายการ: ถ้าไม่เหลืออะไรให้บันทึกแล้ว กลับหน้ารายการ
  void _afterRemove() {
    if (!(widget.scan.hasUnsaved || widget.qty.hasUnsaved)) {
      Navigator.of(context).pop();
    } else {
      setState(() {});
    }
  }

  Future<bool> _confirmCancel(String title, String message) async {
    final ok = await showAppConfirm(
      context,
      title,
      message,
      confirmText: 'ยกเลิกรายการ',
      cancelText: 'ย้อนกลับ',
      confirmColor: kErrFg,
    );
    return ok == true && mounted;
  }

  Future<void> _removeQty(QtyEntry e) async {
    if (!await _confirmCancel(
        'ยกเลิกรายการนี้', 'ต้องการยกเลิกจำนวนที่นับไว้ของสินค้านี้หรือไม่?'))
      return;
    widget.qty.remove(e.item);
    _afterRemove();
  }

  Future<void> _removeScan(DraftEntry e) async {
    if (!await _confirmCancel('ยกเลิกรายการนี้',
        'ต้องการยกเลิกเลขเครื่องที่สแกนไว้ ${e.serials.length} รายการ ของสินค้านี้หรือไม่?')) {
      return;
    }
    widget.scan.removeItem(e.item);
    _afterRemove();
  }

  Future<void> _cancelAll() async {
    if (!await _confirmCancel('ยกเลิกรายการทั้งหมด',
        'ต้องการยกเลิกรายการที่รอบันทึกทั้งหมดหรือไม่?\nเลขเครื่องและจำนวนที่สแกน/นับไว้จะถูกลบ')) {
      return;
    }
    clearCountDrafts(widget.scan, widget.qty);
    if (mounted) Navigator.of(context).pop();
  }

  String _title(StockItem it) {
    final t = '${it.brandName} ${it.modelName}'.trim();
    return t.isEmpty
        ? (it.itemTypeName.isEmpty ? it.itemId : it.itemTypeName)
        : t;
  }

  // สินค้าที่นับจำนวน
  Widget _qtyCard(QtyEntry e) {
    final it = e.item;
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titleRow(it, () => _removeQty(e)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: [
          _chip('นับจำนวน', kPanel, kBlue),
          if (it.itemTypeName.isNotEmpty) _chip(it.itemTypeName, kPanel, kNavy),
        ]),
        const SizedBox(height: 8),
        Wrap(children: [_chip('นับได้ ${e.qty} ชิ้น', kOkBg, kOkFg)]),
      ],
    ));
  }

  // สินค้าที่สแกนเลขเครื่อง
  Widget _scanCard(DraftEntry e) {
    final it = e.item;
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titleRow(it, () => _removeScan(e)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: [
          _chip('สแกนเลขเครื่อง', Colors.white, kBlue),
          _chip('${e.serials.length} เลขเครื่อง', kPanel, kNavy),
        ]),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in e.serials)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: kBlue.withValues(alpha: 0.15)),
                ),
                child: Text(s.serial,
                    style: appText(size: 12.5, color: Colors.black)),
              ),
          ],
        ),
      ],
    ));
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(
          children: [
            Text(value, style: appText(weight: FontWeight.w700, size: 20)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: appText(size: 12, color: Colors.grey.shade700)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final groups = <String, _WhGroup>{};
    _WhGroup groupOf(StockItem it) => groups.putIfAbsent(
        it.whId, () => _WhGroup(it.whId, it.whName, it.branchName));

    for (final e in widget.qty.entries) {
      groupOf(e.item).qty.add(e);
    }
    for (final e in widget.scan.entries) {
      groupOf(e.item).scan.add(e);
    }
    final ids = groups.keys.toList()..sort();

    final productCount = widget.qty.itemCount + widget.scan.itemCount;

    return Scaffold(
      appBar: const CustomAppbar(title: 'ตรวจสอบก่อนบันทึก'),
      floatingActionButton: BackToTopButton(controller: _scroll),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          children: [
            // สรุปรวม
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              child: Row(
                children: [
                  _stat('คลัง', '${ids.length}'),
                  _stat('สินค้า', '$productCount'),
                  _stat('นับจำนวน\n(ชิ้น)', '${widget.qty.totalQty}'),
                  _stat('เลขเครื่อง', '${widget.scan.serialCount}'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // แยกตามคลัง
            for (final id in ids) ...[
              Panel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warehouse_outlined,
                              color: kBlue, size: 22),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'คลัง ${groups[id]!.whName.isEmpty ? '-' : groups[id]!.whName} (รหัส $id)',
                                  style: appText(
                                      weight: FontWeight.w700, size: 15),
                                ),
                                if (groups[id]!.branchName.isNotEmpty)
                                  Text(groups[id]!.branchName,
                                      style: appText(
                                          size: 12.5,
                                          color: Colors.grey.shade700)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final e in groups[id]!.qty) _qtyCard(e),
                    for (final e in groups[id]!.scan) _scanCard(e),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // หมายเหตุ + ยืนยัน
            Text('หมายเหตุ (ถ้ามี)',
                style: appText(weight: FontWeight.w600, size: 16)),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              onChanged: (v) => widget.scan.note = v, // ใช้ร่วมกับหน้าสินค้า
              maxLines: 3,
              style: appText(),
              decoration: InputDecoration(
                hintText: 'ระบุเพิ่มเติม (ถ้ามี)',
                hintStyle: appText(color: kNavy.withValues(alpha: 0.4)),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: kBlue.withValues(alpha: 0.25)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: kBlue.withValues(alpha: 0.25)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'ยืนยันบันทึก',
              icon: Icons.check_circle_outline,
              onPressed: _confirm,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 46,
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: kErrFg,
                  side: const BorderSide(color: kErrFg),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.delete_outline),
                label: Text('ยกเลิกรายการทั้งหมด',
                    style: appText(color: kErrFg, size: 15)),
                onPressed: _cancelAll,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
