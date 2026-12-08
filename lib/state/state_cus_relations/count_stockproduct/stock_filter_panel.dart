import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_item_api.dart';

// ───────────── ชุดฟังก์ชันค้นหา กลุ่ม/ประเภท/ยี่ห้อ/รุ่น ─────────────
typedef GroupSearchFn = Future<List<PickItem>> Function(
    BuildContext context, String kw);
typedef TypeSearchFn = Future<List<PickItem>> Function(
    BuildContext context, String kw,
    {required String itemGroupId});
typedef BrandSearchFn = Future<List<PickItem>> Function(
    BuildContext context, String kw,
    {required String itemGroupId, required String itemTypeId});
typedef ModelSearchFn = Future<List<PickItem>> Function(
    BuildContext context, String kw,
    {required String itemGroupId,
    required String itemTypeId,
    required String itemBrandId});

/// กำหนดว่าตัวกรองชุดนี้เรียก API ชุดไหน (สินค้า หรือ อะไหล่)
class FilterSearchers {
  final GroupSearchFn group;
  final TypeSearchFn type;
  final BrandSearchFn brand;
  final ModelSearchFn model;
  const FilterSearchers({
    required this.group,
    required this.type,
    required this.brand,
    required this.model,
  });

  /// สินค้า: setup/itemGroupList, itemTypeList, itemBrandList, itemModelList
  static const product = FilterSearchers(
    group: StockItemApi.groupList,
    type: StockItemApi.typeList,
    brand: StockItemApi.brandList,
    model: StockItemApi.modelList,
  );

  /// อะไหล่: setup/itemPartGroupList, itemPartTypeList, itemPartBrandList, itemPartModelList
  static const part = FilterSearchers(
    group: StockItemApi.partGroupList,
    type: StockItemApi.partTypeList,
    brand: StockItemApi.partBrandList,
    model: StockItemApi.partModelList,
  );
}

/// ค่าตัวกรองที่ใช้ร่วมกันทั้งสองแท็บ (เก็บไว้ที่หน้าแม่)
class StockFilter {
  // สาขา = สาขาของผู้ใช้ที่ login (id/ชื่อจาก SharedPreferences) เปลี่ยนไม่ได้
  PickItem? branch;
  PickItem? warehouse; // คลัง      ← ต้องเลือก สาขา ก่อน
  PickItem? group; // กลุ่ม
  PickItem? category; // ประเภท     ← ต้องเลือก กลุ่ม ก่อน
  PickItem? brand; // ยี่ห้อ     ← ต้องเลือก กลุ่ม + ประเภท ก่อน
  PickItem? model; // รุ่น       ← ต้องเลือก กลุ่ม + ประเภท + ยี่ห้อ ก่อน

  // id สำหรับส่งเป็นพารามิเตอร์ API (ชื่อตรงกับที่ใช้ในเมนูอื่น)
  String? get branchId => branch?.id;
  String? get itemGroupId => group?.id;
  String? get itemTypeId => category?.id;
  String? get itemBrandId => brand?.id;
  String? get itemModelId => model?.id;

  // คืนข้อความแจ้งเตือนถ้ายังเลือกไม่ได้ (null = เลือกได้)
  String? get warehouseBlock =>
      branch == null ? 'ไม่พบข้อมูลสาขาของผู้ใช้' : null;
  String? get categoryBlock => group == null ? 'กรุณาเลือกกลุ่มก่อน' : null;
  String? get brandBlock => group == null
      ? 'กรุณาเลือกกลุ่มก่อน'
      : category == null
          ? 'กรุณาเลือกประเภทก่อน'
          : null;
  String? get modelBlock => group == null
      ? 'กรุณาเลือกกลุ่มก่อน'
      : category == null
          ? 'กรุณาเลือกประเภทก่อน'
          : brand == null
              ? 'กรุณาเลือกยี่ห้อก่อน'
              : null;

  // เปลี่ยนหรือล้างค่าตัวแรก → ล้างตัวที่ขึ้นกับมันทั้งหมด (กันค่าตกค้างไม่ตรงกัน)
  void setGroup(PickItem? v) {
    group = v;
    category = null;
    brand = null;
    model = null;
  }

  void setCategory(PickItem? v) {
    category = v;
    brand = null;
    model = null;
  }

  void setBrand(PickItem? v) {
    brand = v;
    model = null;
  }
}

/// กล่องตัวกรอง: สาขา (dropdown) + คลัง/กลุ่ม/ประเภท/ยี่ห้อ/รุ่น (แตะ → หน้าค้นหา)
class StockFilterPanel extends StatelessWidget {
  final StockFilter filter;
  final VoidCallback onChanged; // เรียกหลังค่าเปลี่ยน ให้หน้าแม่ setState

  final bool showWarehouse; // false = ไม่แสดงช่องคลัง (เช่น หน้าค้นหาอะไหล่)
  final bool showSearchButtons; // false = ไม่แสดงปุ่มวงกลมแว่นขยายข้างช่อง
  final Widget? footer; // วิดเจ็ตเพิ่มท้ายแผง (เช่น ช่องชื่ออะไหล่)

  /// ชุด API ค้นหา กลุ่ม/ประเภท/ยี่ห้อ/รุ่น (ค่าเริ่มต้น = สินค้า)
  final FilterSearchers searchers;

  const StockFilterPanel({
    super.key,
    required this.filter,
    required this.onChanged,
    this.showWarehouse = true,
    this.showSearchButtons = true,
    this.footer,
    this.searchers = FilterSearchers.product,
  });

  // สาขา: ดึงจากผู้ใช้ที่ login — แสดงอย่างเดียว เลือกเปลี่ยนไม่ได้ (ช่องถูกปิด)
  Widget _branchRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 46,
              padding: const EdgeInsets.only(left: 12, right: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFE9ECF0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      filter.branch?.name.isNotEmpty == true
                          ? filter.branch!.name
                          : 'สาขา',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(color: kNavy.withValues(alpha: 0.7)),
                    ),
                  ),
                  Icon(Icons.arrow_drop_down, color: Colors.grey.shade500),
                ],
              ),
            ),
          ),
          if (showSearchButtons)
            const SizedBox(width: 56), // เว้นให้เท่าแถวที่มีปุ่มค้นหา
        ],
      ),
    );
  }

  Widget _pickRow(
    BuildContext context,
    String label,
    String idHeader,
    String nameHeader,
    PickItem? value,
    ValueChanged<PickItem?> assign,
    PickSearch search, {
    String? blockedMessage, // มีค่า = ยังเลือกไม่ได้ → แตะแล้วขึ้นแจ้งเตือน
  }) {
    return PickerField(
      label: label,
      showButton: showSearchButtons,
      valueText: value?.name,
      onClear: () {
        assign(null);
        onChanged();
      },
      onTap: () async {
        FocusScope.of(context).unfocus();
        if (blockedMessage != null) {
          showAppAlert(context, 'แจ้งเตือน', blockedMessage);
          return;
        }
        final picked = await Navigator.of(context).push<PickItem>(
          MaterialPageRoute(
            builder: (_) => SearchPickerPage(
              title: 'ค้นหา$label',
              idHeader: idHeader,
              nameHeader: nameHeader,
              onSearch: search,
            ),
          ),
        );
        if (picked != null && context.mounted) {
          assign(picked);
          onChanged();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // สาขา/คลัง/กลุ่ม/ประเภท/ยี่ห้อ/รุ่น ต่อ API จริงแล้ว (stock_item_api.dart)
    // กลุ่ม/ประเภท/ยี่ห้อ/รุ่น เรียกผ่าน searchers (สินค้า หรือ อะไหล่)
    return Panel(
      child: Column(
        children: [
          _branchRow(),
          if (showWarehouse)
            _pickRow(context, 'คลัง', 'รหัส', 'ชื่อคลังสินค้า', filter.warehouse,
                (v) => filter.warehouse = v,
                (kw) => StockItemApi.warehouseList(context, kw,
                    branchId: filter.branchId ?? ''),
                blockedMessage: filter.warehouseBlock),
          _pickRow(context, 'กลุ่ม', 'รหัส', 'ชื่อกลุ่มสินค้า', filter.group,
              (v) => filter.setGroup(v), (kw) => searchers.group(context, kw)),
          _pickRow(context, 'ประเภท', 'รหัส', 'ชื่อประเภทสินค้า',
              filter.category, (v) => filter.setCategory(v),
              (kw) => searchers.type(context, kw,
                  itemGroupId: filter.itemGroupId ?? ''),
              blockedMessage: filter.categoryBlock),
          _pickRow(context, 'ยี่ห้อ', 'รหัส', 'ชื่อยี่ห้อ', filter.brand,
              (v) => filter.setBrand(v), (kw) => searchers.brand(context, kw,
                  itemGroupId: filter.itemGroupId ?? '',
                  itemTypeId: filter.itemTypeId ?? ''),
              blockedMessage: filter.brandBlock),
          _pickRow(context, 'รุ่น', 'รหัส', 'ชื่อรุ่น', filter.model,
              (v) => filter.model = v,
              (kw) => searchers.model(context, kw,
                  itemGroupId: filter.itemGroupId ?? '',
                  itemTypeId: filter.itemTypeId ?? '',
                  itemBrandId: filter.itemBrandId ?? ''),
              blockedMessage: filter.modelBlock),
          if (footer != null) footer!,
        ],
      ),
    );
  }
}