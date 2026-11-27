import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_filter_panel.dart';

/// แท็บ "ค้นหาอะไหล่": ตัวกรอง สาขา / กลุ่ม / ประเภท / ยี่ห้อ / รุ่น + ชื่ออะไหล่
/// - สาขาเป็นของผู้ใช้ที่ login (ปิดช่อง) ไม่มีช่องคลัง
/// - กลุ่ม / ประเภท / ยี่ห้อ / รุ่น มีปุ่มวงกลมแว่นขยายเหมือนแท็บแรก
/// - ช่องชื่ออะไหล่เป็นช่องพิมพ์ ไม่มีปุ่มแว่นขยาย
/// - ปุ่ม "ค้นหา" ใหญ่อยู่ด้านล่าง และมีกล่องข้อความแนะนำใต้ปุ่ม
/// - กฎการเลือก กลุ่ม → ประเภท → ยี่ห้อ → รุ่น เหมือนหน้าค้นหารายการสินค้า
/// ตัวกรองและชื่ออะไหล่เก็บไว้ที่หน้าหลัก สลับแท็บไปมาแล้วค่ายังอยู่
class SparePartsTab extends StatefulWidget {
  final StockFilter filter;
  final TextEditingController nameCtrl;
  const SparePartsTab({
    super.key,
    required this.filter,
    required this.nameCtrl,
  });

  @override
  State<SparePartsTab> createState() => _SparePartsTabState();
}

class _SparePartsTabState extends State<SparePartsTab> {
  void _search() {
    FocusScope.of(context).unfocus();
    final f = widget.filter;
    // ตัวกรองที่ไม่ได้เลือกส่งเป็น "" (เหมือน API ค้นหารายการสินค้า)
    debugPrint('[ค้นหาอะไหล่] สาขา=${f.branchId ?? ''} '
        'กลุ่ม=${f.itemGroupId ?? ''} ประเภท=${f.itemTypeId ?? ''} '
        'ยี่ห้อ=${f.itemBrandId ?? ''} รุ่น=${f.itemModelId ?? ''} '
        'ชื่ออะไหล่="${widget.nameCtrl.text.trim()}"');

    // TODO: เรียก API ค้นหาอะไหล่ แล้วแสดงรายการต่อใต้ปุ่มค้นหา
    showAppAlert(
      context,
      'แจ้งเตือน',
      'ยังไม่ได้เชื่อม API ค้นหาอะไหล่\n(พิมพ์ตัวกรองที่เลือกไว้ใน Debug Console แล้ว)',
      type: AlertType.info,
    );
  }

  // ช่องชื่ออะไหล่ (พิมพ์ข้อความ)
  Widget _nameField() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: widget.nameCtrl,
            style: appText(),
            textInputAction: TextInputAction.search,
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
        const SizedBox(width: 56), // เว้นให้ขอบขวาเสมอกับช่องที่มีปุ่มแว่นขยาย
      ],
    );
  }

  // การ์ดข้อความแนะนำ (ใต้ปุ่มค้นหา)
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        StockFilterPanel(
          filter: widget.filter,
          onChanged: () => setState(() {}),
          showWarehouse: false, // ไม่มีช่องคลัง
          footer: _nameField(),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: 'ค้นหา',
          icon: Icons.search,
          onPressed: _search,
        ),
        const SizedBox(height: 14),
        _hintCard(),
      ],
    );
  }
}
