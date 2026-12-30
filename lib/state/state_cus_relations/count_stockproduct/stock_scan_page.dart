import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:application_thaweeyont/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'stock_count_common.dart';
import 'stock_scan_draft.dart';
import 'stock_scanner_page.dart';

/// หน้าสินค้า (รวมการสแกนเลขเครื่อง + การนับจำนวน):
/// - สแกน/กรอกเลขเครื่อง → ลงรายการ "รายการที่สแกนในรอบนี้"
/// - ปุ่ม "นับจำนวน" เปิดช่องกรอกจำนวน สำหรับสินค้าที่ไม่มีเลขเครื่อง
///   (API ค้นหาสินค้าไม่บอกว่าสินค้าไหนมีเลขเครื่อง จึงให้ผู้ใช้เลือกเองด้วยปุ่ม)
/// - หมายเหตุ + ปุ่มบันทึก อยู่ล่างสุดของหน้า
/// ทั้งเลขเครื่องและจำนวนเก็บเข้าฉบับร่างทันที กดย้อนกลับแล้วยังอยู่ ขึ้นเป็นรายการรอบันทึก
class StockScanPage extends StatefulWidget {
  final StockItem item;
  final ScanDraft draft; // ฉบับร่างเลขเครื่อง (+ หมายเหตุ)
  final QtyDraft qtyDraft; // ฉบับร่างจำนวน
  const StockScanPage({
    super.key,
    required this.item,
    required this.draft,
    required this.qtyDraft,
  });

  @override
  State<StockScanPage> createState() => _StockScanPageState();
}

class _StockScanPageState extends State<StockScanPage> {
  static const _warnBg = Color(0xFFFFF1D6);
  static const _warnFg = Color(0xFFB26A00);

  final _ctrl = TextEditingController(); // เลขเครื่อง
  final _qtyCtrl = TextEditingController(); // จำนวนที่ตรวจจริง
  late final _noteCtrl = TextEditingController(text: widget.draft.note);
  late bool _showCount; // เปิดช่องนับจำนวนอยู่หรือไม่

  @override
  void initState() {
    super.initState();
    // เคยกรอกจำนวนสินค้านี้ไว้แล้ว → เปิดช่องนับจำนวนพร้อมค่าเดิม
    final e = widget.qtyDraft.entryOf(widget.item);
    _showCount = e != null;
    if (e != null) _qtyCtrl.text = '${e.qty}';

    widget.draft.addListener(_onDraftChanged);
    widget.qtyDraft.addListener(_onDraftChanged);

    // ตรวจสอบว่าหน้านี้ได้รับ itemId จากหน้าค้นหาแล้ว (ดูใน Debug Console)
    debugPrint('StockScanPage รับ itemId: ${widget.item.itemId} '
        '(whId: ${widget.item.whId}, branchId: ${widget.item.branchId})');
  }

  @override
  void dispose() {
    widget.draft.removeListener(_onDraftChanged);
    widget.qtyDraft.removeListener(_onDraftChanged);
    _ctrl.dispose();
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (!mounted) return;
    // บันทึกสำเร็จ → ฉบับร่างถูกล้าง: ล้างหมายเหตุ/จำนวนบนหน้าจอตามไปด้วย
    if (widget.draft.note != _noteCtrl.text) _noteCtrl.text = widget.draft.note;
    if (widget.qtyDraft.entryOf(widget.item) == null &&
        _qtyCtrl.text.isNotEmpty) {
      _qtyCtrl.clear();
    }
    setState(() {});
  }

  // ───────────── เลขเครื่อง ─────────────
  // เปิดกล้องสแกน แล้วนำค่าที่อ่านได้ไปใส่ในช่องเลขเครื่อง
  Future<void> _scan() async {
    if (_blockSerialIfCounted()) return;
    FocusScope.of(context).unfocus();
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const StockScannerPage()),
    );
    debugPrint('[หน้าสินค้า] ได้รับค่าจากกล้อง: $code');
    if (code != null && mounted) {
      setState(() {
        _ctrl.value = TextEditingValue(
          text: code,
          selection: TextSelection.collapsed(offset: code.length),
        );
      });
    }
  }

  // กดไอคอนเช็คถูก (หรือ Enter) → เพิ่มเลขเครื่องลงฉบับร่าง
  // คืน false ถ้าเพิ่มไม่ได้ (ซ้ำ)
  bool _addSerial() {
    final serial = _ctrl.text.trim();
    if (serial.isEmpty) return true;
    if (_blockSerialIfCounted()) return false;

    final ok = widget.draft.add(widget.item, serial);
    if (!ok) {
      showAppAlert(context, 'แจ้งเตือน', 'เลขเครื่อง $serial ถูกสแกนแล้ว');
      return false;
    }
    _ctrl.clear();
    return true;
  }

  // ───────────── ใช้ได้อย่างใดอย่างหนึ่ง: เลขเครื่อง หรือ จำนวน ─────────────
  // นับจำนวนไว้แล้ว → ไม่ให้สแกนเลขเครื่อง (คืน true ถ้าถูกบล็อก)
  bool _blockSerialIfCounted() {
    final q = widget.qtyDraft.entryOf(widget.item)?.qty;
    if (q == null) return false;
    showAppAlert(
      context,
      'แจ้งเตือน',
      'สินค้านี้นับจำนวนไว้แล้ว ($q ชิ้น)\n'
          'ใช้ได้เพียงอย่างใดอย่างหนึ่ง หากต้องการสแกนเลขเครื่อง ให้กด "ล้างจำนวน" ก่อน',
    );
    return true;
  }

  // มีเลขเครื่องที่สแกนไว้แล้ว → ไม่ให้นับจำนวน (คืน true ถ้าถูกบล็อก)
  bool _blockCountIfScanned() {
    final n = widget.draft.countOf(widget.item);
    if (n == 0) return false;
    showAppAlert(
      context,
      'แจ้งเตือน',
      'สินค้านี้มีเลขเครื่องที่สแกนไว้แล้ว ($n รายการ)\n'
          'ใช้ได้เพียงอย่างใดอย่างหนึ่ง หากต้องการนับจำนวน ให้ลบเลขเครื่องที่สแกนไว้ก่อน',
    );
    return true;
  }

  // ───────────── นับจำนวน ─────────────
  // เก็บจำนวนเข้าฉบับร่างทันทีที่พิมพ์ (ช่องว่าง = เอาออกจากฉบับร่าง)
  void _syncQty() {
    final qty = int.tryParse(_qtyCtrl.text.trim());
    if (qty == null) {
      widget.qtyDraft.remove(widget.item);
    } else {
      widget.qtyDraft.setQty(widget.item, qty);
    }
  }

  void _bump(int delta) {
    final cur = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final next = (cur + delta).clamp(0, 999999);
    _qtyCtrl.value = TextEditingValue(
      text: '$next',
      selection: TextSelection.collapsed(offset: '$next'.length),
    );
    _syncQty();
  }

  void _clearQty() {
    _qtyCtrl.clear();
    widget.qtyDraft.remove(widget.item);
    setState(() => _showCount = false);
  }

  // ───────────── บันทึก ─────────────
  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    // เลขเครื่องที่พิมพ์ค้างไว้แต่ยังไม่กดยืนยัน → เพิ่มให้ก่อนบันทึก
    if (_ctrl.text.trim().isNotEmpty && !_addSerial()) return;
    final ok = await saveCountDraft(context, widget.draft, widget.qtyDraft);
    // บันทึกสำเร็จ (กดตกลงที่กล่อง "สำเร็จ" แล้ว) → กลับหน้ารายการ ไม่ค้างที่หน้านี้
    if (ok && mounted) Navigator.of(context).pop();
  }

  // ยกเลิกรายการของสินค้านี้ (เลขเครื่องทุกตัว + จำนวน) — ถามยืนยันก่อน
  Future<void> _cancelItem() async {
    FocusScope.of(context).unfocus();
    final ok = await showAppConfirm(
      context,
      'ยกเลิกรายการนี้',
      'ต้องการยกเลิกเลขเครื่องและจำนวนที่สแกน/นับไว้ของสินค้านี้หรือไม่?',
      confirmText: 'ยกเลิกรายการ',
      cancelText: 'ย้อนกลับ',
      confirmColor: kErrFg,
    );
    if (ok != true || !mounted) return;
    widget.draft.removeItem(widget.item);
    widget.qtyDraft.remove(widget.item);
    _qtyCtrl.clear();
    setState(() => _showCount = false);
  }

  String _v(String s) => s.isEmpty ? '-' : s;

  String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  // ───────────── ส่วนประกอบ ─────────────
  Widget _entryRow(int index, int total, DraftSerial e) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: kBlue.withValues(alpha: 0.12))),
      ),
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text('${total - index}', style: appText(size: 12.5)),
          ),
          Expanded(
            child:
                Text(e.serial, style: appText(size: 13, color: Colors.black)),
          ),
          Text(_hm(e.time),
              style: appText(size: 12, color: Colors.grey.shade600)),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'ลบ',
            icon: Icon(Icons.close, size: 18, color: Colors.grey.shade600),
            onPressed: () => widget.draft.remove(widget.item, e.serial),
          ),
        ],
      ),
    );
  }

  // ปุ่มเปิด/ปิดช่องนับจำนวน — เป็นปุ่มรอง (ขอบบาง) ใต้ช่องเลขเครื่อง
  // ยังไม่ได้นับ: สีฟ้า "นับจำนวน (สินค้าไม่มีเลขเครื่อง)"
  // นับแล้ว: เปลี่ยนเป็นสีส้ม "นับจำนวนแล้ว N ชิ้น · รอบันทึก" ให้เห็นสถานะแม้พับช่องอยู่
  Widget _countToggle() {
    final e = widget.qtyDraft.entryOf(widget.item);
    final counted = e != null;
    final fg = counted ? _warnFg : kBlue;
    return Material(
      color: counted ? _warnBg : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          if (!_showCount && _blockCountIfScanned()) return;
          setState(() => _showCount = !_showCount);
        },
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: counted
                  ? const Color(0xFFF5A623)
                  : kBlue.withValues(alpha: 0.45),
              width: counted ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.calculate_outlined, color: fg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  counted
                      ? 'นับจำนวนแล้ว ${e.qty} ชิ้น · รอบันทึก'
                      : 'นับจำนวน (สินค้าไม่มีเลขเครื่อง)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      appText(color: fg, weight: FontWeight.w600, size: 14.5),
                ),
              ),
              Icon(
                _showCount
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: fg,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap) => Material(
        color: Colors.white,
        shape: CircleBorder(
            side: BorderSide(color: kBlue.withValues(alpha: 0.35))),
        child: IconButton(
          icon: Icon(icon, color: kBlue),
          onPressed: onTap,
        ),
      );

  Widget _countCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kPanel.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kBlue.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('จำนวนที่ตรวจจริง',
              style: appText(weight: FontWeight.w600, size: 14)),
          const SizedBox(height: 8),
          Row(
            children: [
              _stepBtn(Icons.remove, () => _bump(-1)),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => _syncQty(),
                  style: appText(weight: FontWeight.w600, size: 18),
                  decoration: InputDecoration(
                    hintText: '0',
                    hintStyle:
                        appText(color: kNavy.withValues(alpha: 0.3), size: 18),
                    suffixText: 'ชิ้น',
                    suffixStyle: appText(size: 14),
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide:
                          BorderSide(color: kBlue.withValues(alpha: 0.25)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide:
                          BorderSide(color: kBlue.withValues(alpha: 0.25)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _stepBtn(Icons.add, () => _bump(1)),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _clearQty,
              icon: const Icon(Icons.delete_outline, size: 18, color: kErrFg),
              label:
                  Text('ล้างจำนวน', style: appText(color: kErrFg, size: 13.5)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final scanned = widget.draft.serialsOf(it);
    final hasPending = widget.draft.hasUnsaved || widget.qtyDraft.hasUnsaved;

    return Scaffold(
      appBar: const CustomAppbar(title: 'ตรวจนับสต็อคสินค้า'),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentTabs(index: 0, onChanged: (_) {}),
            const SizedBox(height: 16),

            // การ์ดสินค้า
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    SizedBox(
                        width: 56, child: Text('สินค้า :', style: appText())),
                    Expanded(
                        child: Text(_v(it.itemTypeName),
                            style: appText(weight: FontWeight.w700))),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    SizedBox(
                        width: 56, child: Text('ยี่ห้อ :', style: appText())),
                    Text(_v(it.brandName), style: appText()),
                    const SizedBox(width: 24),
                    Expanded(
                        child: Text('รุ่น : ${_v(it.modelName)}',
                            style: appText())),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // เลขเครื่อง
            SerialField(
              controller: _ctrl,
              hint: 'สแกนเลขเครื่อง',
              readOnly: true,
              onScanTap: _scan,
              onSubmit: () => _addSerial(),
            ),

            // นับจำนวน (ปุ่มเปิดช่อง)
            const SizedBox(height: 10),
            _countToggle(),
            if (_showCount) _countCard(),
            const SizedBox(height: 16),

            // รายการที่สแกนในรอบนี้
            Panel(
              color: Colors.white,
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.assignment_outlined, color: kNavy),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('รายการที่สแกนในรอบนี้',
                            style: appText(weight: FontWeight.w700, size: 15)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: kPanel,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text('จำนวน ${scanned.length} รายการ',
                            style: appText(color: kBlue, size: 12.5)),
                      ),
                    ],
                  ),
                  if (scanned.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (var i = 0; i < scanned.length; i++)
                      _entryRow(i, scanned.length, scanned[i]),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // หมายเหตุ (ใช้ร่วมกับทั้งรอบที่จะบันทึก)
            Text('หมายเหตุ (ถ้ามี)',
                style: appText(weight: FontWeight.w600, size: 16)),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              onChanged: (v) => widget.draft.note = v,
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
            const SizedBox(height: 20),

            // ปุ่มบันทึก (ล่างสุด)
            if (hasPending)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'จะบันทึกทุกรายการที่รอบันทึก '
                  '${combinedItemCount(widget.draft, widget.qtyDraft)} สินค้า '
                  '(ทุกคลัง) พร้อมกัน',
                  textAlign: TextAlign.center,
                  style: appText(size: 13, color: Colors.grey.shade700),
                ),
              ),
            PrimaryButton(
              label: 'บันทึก',
              icon: Icons.save_outlined,
              onPressed: _save,
            ),
            if (scanned.isNotEmpty || widget.qtyDraft.entryOf(it) != null) ...[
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
                  label: Text('ยกเลิกรายการนี้',
                      style: appText(color: kErrFg, size: 15)),
                  onPressed: _cancelItem,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
