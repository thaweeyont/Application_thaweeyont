import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_filter_panel.dart';
import 'stock_item_api.dart';
import 'stock_part_draft.dart';
import 'stock_part_page.dart';
import 'stock_part_review_page.dart';
import 'stock_scan_draft.dart';

/// ผลค้นหาอะไหล่ (เก็บไว้ที่หน้าหลัก สลับแท็บไปมาแล้วยังอยู่)
class PartSearchState {
  List<PartItem> results = [];
  bool searched = false;
}

/// แท็บ "ตรวจนับอะไหล่": ตัวกรอง สาขา / กลุ่ม / ประเภท / ยี่ห้อ / รุ่น + ชื่ออะไหล่
/// - สาขาเป็นของผู้ใช้ที่ login (ปิดช่อง) ไม่มีช่องคลัง
/// - กลุ่ม / ประเภท / ยี่ห้อ / รุ่น มีปุ่มวงกลมแว่นขยายเหมือนแท็บแรก
///   และเรียก API ของอะไหล่ (itemPartGroupList / itemPartTypeList /
///   itemPartBrandList / itemPartModelList) กฎการเลือกเหมือนหน้าค้นหาสินค้า
/// - ช่องชื่ออะไหล่เป็นช่องพิมพ์ ไม่มีปุ่มแว่นขยาย
/// - ปุ่ม "ค้นหา" ใหญ่ → API inventorycount/part/itemList แล้วแสดงรายการต่อใต้ปุ่ม
/// ตัวกรอง ชื่ออะไหล่ และผลค้นหา เก็บไว้ที่หน้าหลัก
class SparePartsTab extends StatefulWidget {
  final StockFilter filter;
  final TextEditingController nameCtrl;
  final PartSearchState state;
  final PartDraft draft; // ฉบับร่างอะไหล่ที่สแกน/นับไว้ (ยังไม่บันทึก)
  const SparePartsTab({
    super.key,
    required this.filter,
    required this.nameCtrl,
    required this.state,
    required this.draft,
  });

  @override
  State<SparePartsTab> createState() => _SparePartsTabState();
}

class _SparePartsTabState extends State<SparePartsTab> {
  // เปลี่ยนตัวกรอง/ชื่อ → ล้างผลเดิม กันเข้าใจผิดว่าตรงกับเงื่อนไขใหม่
  void _resetResult() {
    widget.state.results = [];
    widget.state.searched = false;
  }

  // ปุ่ม "ค้นหา"
  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    showProgressLoading(context);

    final f = widget.filter;
    List<PartItem>? list;
    Object? error;
    try {
      list = await StockItemApi.partItemList(
        context,
        itemName: widget.nameCtrl.text.trim(),
        groupId: f.itemGroupId ?? '',
        itemTypeId: f.itemTypeId ?? '',
        brandId: f.itemBrandId ?? '',
        modelName: f.model?.name ?? '', // ส่ง "ชื่อ" ของรุ่น ไม่ใช่ id
      );
    } catch (e) {
      error = e;
    }

    if (error is SessionExpiredException) return; // ไปหน้า Login แล้ว
    if (!mounted) return;
    Navigator.pop(context); // ปิด loading

    if (error != null) {
      final msg =
          error is ApiException ? error.message : 'กรุณาแจ้งผู้ดูแลระบบ';
      showAppAlert(context, 'แจ้งเตือน', msg, type: AlertType.error);
      return;
    }
    setState(() {
      widget.state.results = list ?? [];
      widget.state.searched = true;
    });
  }

  // ช่องชื่ออะไหล่ (ไม่มีปุ่มแว่นขยาย แต่เว้นท้ายให้ขอบขวาเสมอกับช่องอื่น)
  Widget _nameField() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: widget.nameCtrl,
            style: appText(),
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(_resetResult),
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'ชื่ออะไหล่',
              hintStyle: appText(color: kNavy.withValues(alpha: 0.5)),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 56),
      ],
    );
  }

  // การ์ดข้อความแนะนำ (ก่อนค้นหา)
  Widget _hintCard() {
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: kBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'กรุณาเลือกอะไหล่เพื่อเริ่มการตรวจนับ',
              style: appText().copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  // การ์ด "ไม่พบข้อมูล" (กดค้นหาแล้วไม่พบ)
  Widget _notFoundCard() {
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: kBlue.withValues(alpha: 0.2)),
            ),
            child: const Icon(Icons.search_off_rounded, color: kBlue, size: 34),
          ),
          const SizedBox(height: 14),
          Text('ไม่พบข้อมูล',
              style: appText(weight: FontWeight.w700, size: 17)),
          const SizedBox(height: 6),
          Text(
            'ลองเปลี่ยนเงื่อนไขการค้นหา\nแล้วค้นหาอีกครั้ง',
            textAlign: TextAlign.center,
            style: appText(size: 13.5, color: Colors.grey.shade700)
                .copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }

  // แตะการ์ด → ไปหน้าบันทึกตรวจนับอะไหล่ พร้อมส่ง PartItem (มี itemId) ไปด้วย
  void _openPart(PartItem it) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StockPartPage(item: it, draft: widget.draft),
      ),
    );
  }

  Widget _pendingChip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1D6),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text,
            style: appText(color: const Color(0xFFB26A00), size: 12)),
      );

  // การ์ดอะไหล่ — ไม่แสดงจำนวนในระบบ (ป้องกันการทุจริต)
  Widget _partCard(PartItem it) {
    final serialN = widget.draft.serialCountOf(it);
    final qty = widget.draft.qtyOf(it);
    final marked = serialN > 0 || qty != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openPart(it),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: marked
                    ? const Color(0xFFF5A623)
                    : kBlue.withValues(alpha: 0.15),
                width: marked ? 1.5 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: kPanel,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.build_outlined, color: kBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        it.itemName.isEmpty ? '-' : it.itemName,
                        style: appText(weight: FontWeight.w700, size: 15),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: kPanel,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                                'รหัส ${it.itemCode.isEmpty ? '-' : it.itemCode}',
                                style: appText(color: kBlue, size: 12)),
                          ),
                          if (serialN > 0)
                            _pendingChip('สแกนแล้ว $serialN รายการ · รอบันทึก'),
                          if (qty != null)
                            _pendingChip('นับแล้ว $qty ชิ้น · รอบันทึก'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.storefront_outlined,
                              size: 16, color: kNavy.withValues(alpha: 0.6)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              it.branchName.isEmpty ? '-' : it.branchName,
                              style: appText(
                                  size: 13, color: Colors.grey.shade700),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Icon(Icons.chevron_right, color: kBlue),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // แถบสรุป "รอบันทึก" (ใต้ปุ่มค้นหา เมื่อมีรายการค้าง)
  // ยกเลิกรายการอะไหล่ที่รอบันทึกทั้งหมด — ถามยืนยันก่อน
  Future<void> _cancelAll() async {
    final d = widget.draft;
    final ok = await showAppConfirm(
      context,
      'ยกเลิกรายการทั้งหมด',
      'ต้องการยกเลิกรายการที่รอบันทึกทั้งหมด ${d.itemCount} อะไหล่ หรือไม่?\n'
          'เลขเครื่องและจำนวนที่สแกน/นับไว้จะถูกลบ',
      confirmText: 'ยกเลิกรายการ',
      cancelText: 'ย้อนกลับ',
      confirmColor: kErrFg,
    );
    if (ok == true) {
      d.note = '';
      d.clear();
    }
  }

  Widget _pendingBar() {
    const brown = Color(0xFF7A4A00);
    final d = widget.draft;
    return Panel(
      color: const Color(0xFFFFF1D6),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Row(
        children: [
          const Icon(Icons.pending_actions, color: Color(0xFFB26A00)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('รอบันทึก ${d.itemCount} อะไหล่',
                    style: appText(
                        color: brown, weight: FontWeight.w700, size: 14)),
                Text(
                  [
                    if (d.serialCount > 0) 'เลขเครื่อง ${d.serialCount} รายการ',
                    if (d.totalQty > 0) 'นับจำนวน ${d.totalQty} ชิ้น',
                  ].join(' · '),
                  style: appText(color: brown, size: 12.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'ยกเลิกรายการทั้งหมด',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, color: kErrFg),
            onPressed: _cancelAll,
          ),
          SizedBox(
            height: 40,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kBlue,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => openPartSaveReview(context, d),
              child: Text('บันทึกทั้งหมด',
                  style: appText(
                      color: Colors.white, weight: FontWeight.w600, size: 14)),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _resultSection() {
    final st = widget.state;
    if (!st.searched) return [_hintCard()];
    if (st.results.isEmpty) return [_notFoundCard()];
    return [
      Row(
        children: [
          const Icon(Icons.list_alt_rounded, color: kNavy, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text('ผลการค้นหา',
                style: appText(weight: FontWeight.w700, size: 15)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: kPanel,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text('จำนวน ${st.results.length} รายการ',
                style: appText(color: kBlue, size: 12.5)),
          ),
        ],
      ),
      const SizedBox(height: 10),
      for (final it in st.results) _partCard(it),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        StockFilterPanel(
          filter: widget.filter,
          onChanged: () => setState(_resetResult),
          showWarehouse: false, // ไม่มีช่องคลัง
          searchers: FilterSearchers.part, // API ของอะไหล่
          footer: _nameField(),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: 'ค้นหา',
          icon: Icons.search,
          onPressed: _search,
        ),
        if (widget.draft.hasUnsaved) ...[
          const SizedBox(height: 12),
          _pendingBar(),
        ],
        const SizedBox(height: 14),
        ..._resultSection(),
      ],
    );
  }
}
