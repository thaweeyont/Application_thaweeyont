import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:application_thaweeyont/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_part_draft.dart';
import 'stock_scan_draft.dart';

/// เปิดหน้า "ตรวจสอบก่อนบันทึก" ของอะไหล่ (ใช้เมื่อกด "บันทึกทั้งหมด" จากหน้ารายการ)
Future<void> openPartSaveReview(BuildContext context, PartDraft draft) async {
  if (!draft.hasUnsaved) {
    showAppAlert(context, 'แจ้งเตือน', 'ยังไม่มีรายการที่ต้องบันทึก',
        type: AlertType.info);
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => StockPartReviewPage(draft: draft)),
  );
}

/// แสดงรายการอะไหล่ที่รอบันทึกทั้งหมด ก่อนกดยืนยันบันทึก (ไม่แสดงจำนวนในระบบ)
class StockPartReviewPage extends StatefulWidget {
  final PartDraft draft;
  const StockPartReviewPage({super.key, required this.draft});

  @override
  State<StockPartReviewPage> createState() => _StockPartReviewPageState();
}

class _StockPartReviewPageState extends State<StockPartReviewPage> {
  late final _noteCtrl = TextEditingController(text: widget.draft.note);
  final _scroll = ScrollController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    FocusScope.of(context).unfocus();
    widget.draft.note = _noteCtrl.text;
    final ok = await savePartDraft(context, widget.draft);
    if (ok && mounted)
      Navigator.of(context).pop(); // บันทึกสำเร็จ → กลับหน้ารายการ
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

  // ยกเลิกรายการของอะไหล่นี้ (ถ้าไม่เหลือรายการ กลับหน้ารายการ)
  Future<void> _removeItem(PartEntry e) async {
    if (!await _confirmCancel('ยกเลิกรายการนี้',
        'ต้องการยกเลิกเลขเครื่องและจำนวนที่สแกน/นับไว้ของอะไหล่นี้หรือไม่?')) {
      return;
    }
    widget.draft.removeItem(e.item);
    if (!widget.draft.hasUnsaved) {
      Navigator.of(context).pop();
    } else {
      setState(() {});
    }
  }

  Future<void> _cancelAll() async {
    if (!await _confirmCancel('ยกเลิกรายการทั้งหมด',
        'ต้องการยกเลิกรายการที่รอบันทึกทั้งหมดหรือไม่?\nเลขเครื่องและจำนวนที่สแกน/นับไว้จะถูกลบ')) {
      return;
    }
    widget.draft.note = '';
    widget.draft.clear();
    if (mounted) Navigator.of(context).pop();
  }

  Widget _chip(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: appText(color: fg, size: 12)),
      );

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

  Widget _partCard(PartEntry e) {
    final it = e.item;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBlue.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(it.itemName.isEmpty ? it.itemId : it.itemName,
                    style: appText(
                        weight: FontWeight.w700,
                        size: 14.5,
                        color: Colors.black)),
              ),
              IconButton(
                tooltip: 'ยกเลิกรายการนี้',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline, color: kErrFg, size: 22),
                onPressed: () => _removeItem(e),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 4, children: [
            _chip('รหัส ${it.itemCode.isEmpty ? '-' : it.itemCode}', kPanel,
                kBlue),
            if (it.branchName.isNotEmpty) _chip(it.branchName, kPanel, kNavy),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            if (e.qty != null) _chip('นับได้ ${e.qty} ชิ้น', kOkBg, kOkFg),
            if (e.serials.isNotEmpty)
              _chip('${e.serials.length} เลขเครื่อง', kPanel, kNavy),
          ]),
          if (e.serials.isNotEmpty) ...[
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final entries = d.entries;

    return Scaffold(
      appBar: const CustomAppbar(title: 'ตรวจสอบก่อนบันทึก (อะไหล่)'),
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
                  _stat('อะไหล่', '${d.itemCount}'),
                  _stat('นับจำนวน\n(ชิ้น)', '${d.totalQty}'),
                  _stat('เลขเครื่อง', '${d.serialCount}'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Panel(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                    child: Row(
                      children: [
                        const Icon(Icons.build_outlined,
                            color: kBlue, size: 22),
                        const SizedBox(width: 8),
                        Text('รายการอะไหล่',
                            style: appText(weight: FontWeight.w700, size: 15)),
                      ],
                    ),
                  ),
                  for (final e in entries) _partCard(e),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // หมายเหตุ + ยืนยัน
            Text('หมายเหตุ (ถ้ามี)',
                style: appText(weight: FontWeight.w600, size: 16)),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              onChanged: (v) => d.note = v, // ใช้ร่วมกับหน้าอะไหล่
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
