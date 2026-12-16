import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_history_detail_page.dart';
import 'stock_history_models.dart';
import 'stock_item_api.dart';

/// แท็บ "อะไหล่" ของหน้าประวัติการตรวจนับ (เหมือนแท็บสินค้า แต่ไม่มีคลัง และมียี่ห้อ)
/// ตัวกรอง: ช่วงวันที่ / กลุ่ม / ประเภท / ยี่ห้อ → API inventorycount/part/checkHistory
/// กลุ่ม/ประเภท/ยี่ห้อ ใช้ API ของอะไหล่ (itemPartGroupList / itemPartTypeList / itemPartBrandList)
/// กฎการเลือก: ประเภทต้องเลือกกลุ่มก่อน, ยี่ห้อต้องเลือกกลุ่มและประเภทก่อน
class StockPartHistoryTab extends StatefulWidget {
  const StockPartHistoryTab({super.key});

  @override
  State<StockPartHistoryTab> createState() => _StockPartHistoryTabState();
}

class _StockPartHistoryTabState extends State<StockPartHistoryTab> {
  late DateTimeRange _range;
  PickItem? _group; // กลุ่ม (null = ทั้งหมด)
  PickItem? _category; // ประเภท (null = ทั้งหมด) ต้องเลือกกลุ่มก่อน
  PickItem? _brand; // ยี่ห้อ (null = ทั้งหมด) ต้องเลือกกลุ่มและประเภทก่อน

  List<HistorySession> _results = [];
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _range = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 0),
    );
  }

  // เปลี่ยนตัวกรองแล้วล้างผลเดิม (กลับไปแสดงข้อความแนะนำ)
  void _resetResult() {
    _results = [];
    _searched = false;
  }

  Future<void> _pickRange() async {
    FocusScope.of(context).unfocus();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
      initialDateRange: _range,
      helpText: 'เลือกช่วงวันที่',
      saveText: 'ตกลง',
    );
    if (r != null && mounted) {
      setState(() {
        _range = r;
        _resetResult();
      });
    }
  }

  Future<void> _pickGroup() async {
    FocusScope.of(context).unfocus();
    final picked = await Navigator.of(context).push<PickItem>(
      MaterialPageRoute(
        builder: (_) => SearchPickerPage(
          title: 'ค้นหากลุ่ม',
          idHeader: 'รหัส',
          nameHeader: 'ชื่อกลุ่มอะไหล่',
          onSearch: (kw) => StockItemApi.partGroupList(context, kw),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _group = picked;
        _category = null; // เปลี่ยนกลุ่ม → ล้างประเภทและยี่ห้อ
        _brand = null;
        _resetResult();
      });
    }
  }

  Future<void> _pickCategory() async {
    FocusScope.of(context).unfocus();
    final group = _group;
    if (group == null) {
      showAppAlert(context, 'แจ้งเตือน', 'กรุณาเลือกกลุ่มก่อน');
      return;
    }
    final picked = await Navigator.of(context).push<PickItem>(
      MaterialPageRoute(
        builder: (_) => SearchPickerPage(
          title: 'ค้นหาประเภท',
          idHeader: 'รหัส',
          nameHeader: 'ชื่อประเภทอะไหล่',
          onSearch: (kw) =>
              StockItemApi.partTypeList(context, kw, itemGroupId: group.id),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _category = picked;
        _brand = null; // เปลี่ยนประเภท → ล้างยี่ห้อ
        _resetResult();
      });
    }
  }

  Future<void> _pickBrand() async {
    FocusScope.of(context).unfocus();
    final group = _group;
    final category = _category;
    if (group == null) {
      showAppAlert(context, 'แจ้งเตือน', 'กรุณาเลือกกลุ่มก่อน');
      return;
    }
    if (category == null) {
      showAppAlert(context, 'แจ้งเตือน', 'กรุณาเลือกประเภทก่อน');
      return;
    }
    final picked = await Navigator.of(context).push<PickItem>(
      MaterialPageRoute(
        builder: (_) => SearchPickerPage(
          title: 'ค้นหายี่ห้อ',
          idHeader: 'รหัส',
          nameHeader: 'ชื่อยี่ห้อ',
          onSearch: (kw) => StockItemApi.partBrandList(context, kw,
              itemGroupId: group.id, itemTypeId: category.id),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _brand = picked;
        _resetResult();
      });
    }
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    showProgressLoading(context);

    // ดูค่าตัวกรองที่เลือกจริงใน Debug Console
    debugPrint('[ประวัติอะไหล่] ตัวกรอง: '
        'ช่วงวันที่ ${formatBeDate(_range.start)} - ${formatBeDate(_range.end)} '
        '→ startDate=${formatBeApiDate(_range.start)} '
        'endDate=${formatBeApiDate(_range.end)} | '
        'กลุ่ม=${_group?.id ?? '""'} ประเภท=${_category?.id ?? '""'} '
        'ยี่ห้อ=${_brand?.id ?? '""'}');

    Map<String, dynamic>? res;
    Object? error;
    try {
      res = await StockItemApi.partCheckHistory(
        context,
        startDate: formatBeApiDate(_range.start),
        endDate: formatBeApiDate(_range.end),
        groupId: _group?.id ?? '',
        itemTypeId: _category?.id ?? '',
        brandId: _brand?.id ?? '',
      );
    } catch (e) {
      error = e;
    }

    if (error is SessionExpiredException) return;
    if (!mounted) return;
    Navigator.pop(context); // ปิด loading

    if (error != null) {
      final msg =
          error is ApiException ? error.message : 'กรุณาแจ้งผู้ดูแลระบบ';
      showAppAlert(context, 'แจ้งเตือน', msg, type: AlertType.error);
      return;
    }

    if (res == null) {
      setState(() {
        _results = [];
        _searched = true; // แสดงการ์ด "ไม่พบข้อมูล"
      });
      return;
    }

    // สมมติว่า response รูปแบบเดียวกับประวัติสินค้า:
    // { status, data: [ {tranId, date, minTime, maxTime, round, createName, cQty, note} ] }
    // TODO: ปรับถ้า response ของ part/checkHistory ต่างออกไป
    final data = (res['data'] as List?) ?? [];
    final sessions = [
      for (final e in data)
        HistorySession.fromJson(Map<String, dynamic>.from(e as Map)),
    ];
    setState(() {
      _results = sessions;
      _searched = true;
    });
  }

  // แตะการ์ด → หน้ารายละเอียด (เรียก inventorycount/part/checkHistoryDetail ด้วย tranId)
  void _open(HistorySession s) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StockHistoryDetailPage(session: s, isPart: true),
      ),
    );
  }

  // ───────────── ส่วนประกอบ ─────────────
  // แถวตัวกรอง: ไอคอน + ชื่อ + ช่อง
  Widget _row(IconData icon, String label, Widget field) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
            height: 46,
            child: Center(child: Icon(icon, color: kBlue, size: 22))),
        const SizedBox(width: 8),
        SizedBox(
          width: 84,
          height: 46,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(label, style: appText(size: 14)),
          ),
        ),
        Expanded(child: field),
      ],
    );
  }

  Widget _filterPanel() {
    final dateField = Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: _pickRange,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 46,
          padding: const EdgeInsets.only(left: 12, right: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${formatBeDate(_range.start)} - ${formatBeDate(_range.end)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appText(size: 14),
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: kNavy),
            ],
          ),
        ),
      ),
    );

    return Panel(
      child: Column(
        children: [
          _row(Icons.calendar_month_outlined, 'ช่วงวันที่', dateField),
          _row(
            Icons.category_outlined,
            'กลุ่ม',
            PickerField(
              label: 'ทั้งหมด',
              valueText: _group?.name,
              onTap: _pickGroup,
              onClear: () => setState(() {
                _group = null;
                _category = null;
                _brand = null;
                _resetResult();
              }),
            ),
          ),
          _row(
            Icons.qr_code_2,
            'ประเภท',
            PickerField(
              label: 'ทั้งหมด',
              valueText: _category?.name,
              onTap: _pickCategory,
              onClear: () => setState(() {
                _category = null;
                _brand = null;
                _resetResult();
              }),
            ),
          ),
          _row(
            Icons.local_offer_outlined,
            'ยี่ห้อ',
            PickerField(
              label: 'ทั้งหมด',
              valueText: _brand?.name,
              onTap: _pickBrand,
              onClear: () => setState(() {
                _brand = null;
                _resetResult();
              }),
            ),
          ),
        ],
      ),
    );
  }

  // การ์ดรอบการตรวจนับ (ไม่มีป้ายประเภทสินค้า)
  Widget _card(HistorySession s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _open(s),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kBlue.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_month_outlined,
                        color: kBlue, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(TextSpan(
                        text: s.dateText,
                        style: appText(weight: FontWeight.w700, size: 15),
                        children: [
                          TextSpan(
                            text: '  (รอบที่ ${s.round})',
                            style: appText(
                                color: Colors.grey.shade700, size: 13),
                          ),
                        ],
                      )),
                    ),
                    const Icon(Icons.chevron_right, color: kBlue),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 30, top: 6),
                  child: Text('ผู้ตรวจ : ${s.inspector}',
                      style: appText(size: 14)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 30),
                        child:
                            Text('${s.count} รายการ', style: appText(size: 13)),
                      ),
                    ),
                    SizedBox(
                      height: 36,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: kBlue,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => _open(s),
                        child: Text('ดูรายละเอียด',
                            style: appText(color: Colors.white, size: 13)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // การ์ดข้อความแนะนำ (ก่อนกดค้นหา)
  Widget _hintCard() {
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: kBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'กรุณาเลือกข้อมูลที่ต้องการค้นหา',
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
            'ลองเปลี่ยนช่วงวันที่ กลุ่ม ประเภท หรือยี่ห้อ\nแล้วค้นหาอีกครั้ง',
            textAlign: TextAlign.center,
            style: appText(size: 13.5, color: Colors.grey.shade700)
                .copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }

  List<Widget> _resultSection() {
    if (!_searched) return [_hintCard()];
    if (_results.isEmpty) return [_notFoundCard()];
    return [for (final s in _results) _card(s)];
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _filterPanel(),
        const SizedBox(height: 12),
        PrimaryButton(label: 'ค้นหา', icon: Icons.search, onPressed: _search),
        const SizedBox(height: 16),
        ..._resultSection(),
      ],
    );
  }
}