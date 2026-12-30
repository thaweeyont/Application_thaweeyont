import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:application_thaweeyont/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';

// ───────────── Design tokens ─────────────
const kNavy = Color(0xFF0B2C63);
const kBlue = Color(0xFF1470E0);
const kPanel = Color(0xFFE3EFFC);
const kOkBg = Color(0xFFDDF3E2);
const kOkFg = Color(0xFF1E7B3A);
const kErrBg = Color(0xFFFBDADA);
const kErrFg = Color(0xFFD32F2F);

/// สไตล์ข้อความของแอป (h4normalStyle) ปรับสี/ขนาด/น้ำหนักได้
TextStyle appText({
  Color color = kNavy,
  FontWeight? weight,
  double? size,
}) {
  return MyContant().h4normalStyle().copyWith(
        color: color,
        fontWeight: weight,
        fontSize: size,
      );
}

// ───────────── Model ─────────────
class ScanItem {
  final String serial;
  final bool found;
  final DateTime time;
  const ScanItem(this.serial, this.found, this.time);
}

/// สินค้าที่ได้จาก API inventorycount/itemList
class StockItem {
  final String branchId;
  final String whId;
  final String branchName;
  final String whName;
  final String itemId;
  final String itemTypeName;
  final String brandName;
  final String modelName;
  final int qty;
  final int serialType;

  const StockItem({
    required this.branchId,
    required this.whId,
    required this.branchName,
    required this.whName,
    required this.itemId,
    required this.itemTypeName,
    required this.brandName,
    required this.modelName,
    required this.qty,
    required this.serialType,
  });

  factory StockItem.fromJson(Map<String, dynamic> j) => StockItem(
        branchId: '${j['branchId'] ?? ''}',
        whId: '${j['whId'] ?? ''}',
        branchName: '${j['branchName'] ?? ''}',
        whName: '${j['whName'] ?? ''}',
        itemId: '${j['itemId'] ?? ''}',
        itemTypeName: '${j['itemTypeName'] ?? ''}',
        brandName: '${j['brandName'] ?? ''}',
        modelName: '${j['modelName'] ?? ''}',
        qty: int.tryParse('${j['qty']}') ?? 0,
        serialType: int.tryParse('${j['serialType']}') ?? 0,
      );
}

/// รายการที่ได้จากการค้นหา (คลัง/กลุ่ม/ประเภท/ยี่ห้อ/รุ่น)
class PickItem {
  final String id;
  final String name;

  /// data = ข้อมูลเพิ่มเติมที่ API ส่งกลับมา เช่น {'brand': .., 'model': .., 'qty': ..}
  final Map<String, dynamic> data;
  const PickItem(this.id, this.name, [this.data = const {}]);
}

/// อะไหล่ที่ได้จาก API inventorycount/part/itemList
class PartItem {
  final String branchId;
  final String branchName;
  final String itemId;
  final String itemCode;
  final String itemName;

  /// จำนวนในระบบ — ไม่แสดงให้ผู้ตรวจนับเห็น (ป้องกันการทุจริต) เก็บไว้เผื่อใช้ภายหลัง
  final int qty;

  const PartItem({
    required this.branchId,
    required this.branchName,
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.qty,
  });

  factory PartItem.fromJson(Map<String, dynamic> j) => PartItem(
        branchId: '${j['branchId'] ?? ''}',
        branchName: '${j['branchName'] ?? ''}',
        itemId: '${j['itemId'] ?? ''}',
        itemCode: '${j['itemCode'] ?? ''}',
        itemName: '${j['itemName'] ?? ''}',
        qty: int.tryParse('${j['qty']}') ?? 0,
      );
}

/// ข้อผิดพลาดจาก API พร้อมข้อความที่จะแสดงให้ผู้ใช้
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);
}

/// Token หมดอายุ (401): ตัวเรียก API พาไปหน้า Login ไปแล้ว หน้าค้นหาไม่ต้องทำอะไรต่อ
class SessionExpiredException implements Exception {}

/// ฟังก์ชันค้นหา: รับคำค้น → ยิง API → คืนรายการ
typedef PickSearch = Future<List<PickItem>> Function(String keyword);

String formatThaiDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final yy = (d.year + 543) % 100;
  return '${two(d.day)}/${two(d.month)}/${two(yy)} ${two(d.hour)}:${two(d.minute)}';
}

// ───────────── Shared widgets ─────────────
class SegmentTabs extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;

  /// ชื่อแท็บ 2 อัน (ค่าเริ่มต้น = หน้าตรวจนับ)
  final List<String> labels;

  const SegmentTabs({
    super.key,
    required this.index,
    required this.onChanged,
    this.labels = const ['ตรวจนับสินค้า', 'ตรวจนับอะไหล่'],
  });

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, String text) {
      final selected = index == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(i),
          child: Container(
            height: 42,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: selected ? kBlue : kPanel.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: appText(
                color: selected ? Colors.white : kNavy,
                weight: FontWeight.w600,
                size: 14,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tab(0, labels[0]),
        const SizedBox(width: 8),
        tab(1, labels[1]),
      ],
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = kPanel,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: child,
      );
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: kBlue,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: icon == null ? const SizedBox.shrink() : Icon(icon),
        label: Text(label,
            style: appText(
                color: Colors.white, weight: FontWeight.w600, size: 16)),
      ),
    );
  }
}

class SerialField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final VoidCallback onScanTap;

  /// ถ้าใส่ จะมีไอคอนเช็คถูกในช่อง (โผล่เมื่อพิมพ์แล้ว) กดหรือกด Enter เพื่อยืนยันค่า
  final VoidCallback? onSubmit;
  final bool readOnly;
  const SerialField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onScanTap,
    this.onSubmit,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: kBlue.withValues(alpha: 0.25)),
    );
    return Row(
      children: [
        Expanded(
          // rebuild ตามข้อความ เพื่อให้ไอคอนเช็คโผล่/หายตามที่พิมพ์
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => TextField(
              controller: controller,
              readOnly: readOnly,
              showCursor: !readOnly,
              enableInteractiveSelection: !readOnly,
              style: appText(),
              textInputAction: TextInputAction.done,
              onSubmitted: onSubmit == null ? null : (_) => onSubmit!(),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: appText(color: kNavy.withValues(alpha: 0.4)),
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: border,
                enabledBorder: border,
                suffixIcon: (onSubmit != null && value.text.trim().isNotEmpty)
                    ? IconButton(
                        icon: const Icon(Icons.check_circle_rounded,
                            color: kOkFg, size: 28),
                        tooltip: 'ยืนยันเลขเครื่อง',
                        onPressed: onSubmit,
                      )
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: onScanTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.qr_code_scanner, color: kBlue, size: 28),
          ),
        ),
      ],
    );
  }
}

// ───────────── ช่องเลือก + ปุ่มค้นหา (แตะแล้วเปิดหน้าค้นหา) ─────────────
class PickerField extends StatelessWidget {
  final String label;
  final String? valueText;
  final VoidCallback onTap;
  final VoidCallback onClear;

  /// false = ไม่แสดงปุ่มวงกลมแว่นขยายด้านขวา (แตะที่ช่องเพื่อเลือกได้เหมือนเดิม)
  final bool showButton;
  const PickerField({
    super.key,
    required this.label,
    required this.valueText,
    required this.onTap,
    required this.onClear,
    this.showButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = valueText != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 46,
                padding: const EdgeInsets.only(left: 12, right: 8),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        valueText ?? label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: hasValue
                            ? appText()
                            : appText(color: kNavy.withValues(alpha: 0.5)),
                      ),
                    ),
                    if (hasValue)
                      InkResponse(
                        onTap: onClear,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close, size: 18, color: kNavy),
                        ),
                      )
                    else if (!showButton)
                      const Icon(Icons.arrow_drop_down, color: kNavy),
                  ],
                ),
              ),
            ),
          ),
          if (showButton) ...[
            const SizedBox(width: 8),
            Material(
              color: kBlue,
              shape: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.search, color: Colors.white),
                onPressed: onTap,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────── ปุ่มเลื่อนกลับขึ้นบนสุด ─────────────
/// ใช้เป็น floatingActionButton ของ Scaffold คู่กับ ScrollController ของลิสต์
/// ปุ่มจะโผล่เมื่อเลื่อนลงเกิน [showAfter] พิกเซล และเลื่อนกลับบนสุดเมื่อกด
class BackToTopButton extends StatefulWidget {
  final ScrollController controller;
  final double showAfter;
  const BackToTopButton({
    super.key,
    required this.controller,
    this.showAfter = 300,
  });

  @override
  State<BackToTopButton> createState() => _BackToTopButtonState();
}

class _BackToTopButtonState extends State<BackToTopButton> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant BackToTopButton old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!widget.controller.hasClients) return;
    final show = widget.controller.offset > widget.showAfter;
    if (show != _visible) setState(() => _visible = show);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: IgnorePointer(
        ignoring: !_visible,
        child: FloatingActionButton.small(
          heroTag: null, // มีหลายหน้าที่ใช้ปุ่มนี้ ป้องกัน Hero ชนกัน
          backgroundColor: kBlue,
          foregroundColor: Colors.white,
          elevation: 3,
          shape: const CircleBorder(),
          tooltip: 'กลับขึ้นบนสุด',
          onPressed: () => widget.controller.animateTo(
            0,
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
          ),
          child: const Icon(Icons.keyboard_arrow_up_rounded, size: 28),
        ),
      ),
    );
  }
}

// ───────────── หน้าค้นหา (เปิดมาโหลดรายการทันที → พิมพ์/กดค้นหาเพื่อกรอง → เลือก) ─────────────
/// เปิดด้วย Navigator.push<PickItem>() แล้วรับค่าที่เลือกกลับมา
class SearchPickerPage extends StatefulWidget {
  final String title;
  final String idHeader;
  final String nameHeader;
  final PickSearch onSearch;
  const SearchPickerPage({
    super.key,
    required this.title,
    required this.idHeader,
    required this.nameHeader,
    required this.onSearch,
  });

  @override
  State<SearchPickerPage> createState() => _SearchPickerPageState();
}

class _SearchPickerPageState extends State<SearchPickerPage> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  List<PickItem> _items = [];
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    // เปิดหน้ามาแล้วโหลดรายการทันที (ค้นหาด้วยคำค้นว่าง) ไม่ต้องกดค้นหาก่อน
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _doSearch();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _doSearch() async {
    FocusScope.of(context).unfocus();
    showProgressLoading(context);

    List<PickItem>? result;
    Object? error;
    try {
      result = await widget.onSearch(_ctrl.text.trim());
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
      _items = result ?? [];
      _searched = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppbar(title: widget.title),
      // คีย์บอร์ดเปิดแล้วไม่ดันเลย์เอาต์ (ช่องค้นหาอยู่บนสุดอยู่แล้ว)
      resizeToAvoidBottomInset: false,
      floatingActionButton: BackToTopButton(controller: _scroll),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Padding(
          padding: const EdgeInsets.all(16),
          // ส่วนบน (ช่องค้นหา/ปุ่ม/หัวตาราง) อยู่กับที่ — เลื่อนเฉพาะรายการด้านล่าง
          child: Column(
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ชื่อที่ต้องการค้นหา :', style: appText()),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _ctrl,
                      style: appText(),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _doSearch(),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: 'ค้นหา',
                      icon: Icons.search,
                      onPressed: _doSearch,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('รายการที่ค้นหา',
                    style: appText(color: Colors.grey.shade700, size: 15)),
              ),
              const SizedBox(height: 8),
              Panel(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                        width: 90,
                        child: Text(widget.idHeader,
                            style: appText(weight: FontWeight.w600))),
                    Expanded(
                      child: Text(widget.nameHeader,
                          style: appText(weight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
              // เลื่อนเฉพาะส่วนนี้
              Expanded(
                child: (_searched && _items.isEmpty)
                    ? Center(
                        child:
                            Text('ไม่พบข้อมูล', style: MyContant().h5NotData()))
                    : ListView.separated(
                        controller: _scroll,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.zero,
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => Divider(
                            height: 1, color: kBlue.withValues(alpha: 0.15)),
                        itemBuilder: (_, i) {
                          final it = _items[i];
                          return InkWell(
                            onTap: () => Navigator.pop(context, it),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  SizedBox(
                                      width: 90,
                                      child: Text(it.id,
                                          style: appText(color: Colors.black))),
                                  Expanded(
                                      child: Text(it.name,
                                          style: appText(color: Colors.black))),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
