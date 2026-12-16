import 'package:application_thaweeyont/utility/my_constant.dart';
import 'package:application_thaweeyont/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';

import 'stock_count_common.dart';
import 'stock_history_models.dart';
import 'stock_item_api.dart';

/// หน้า "รายละเอียดการตรวจนับ" ของแต่ละรอบ (API inventorycount/checkHistoryDetail)
/// แยกแสดง 2 กลุ่มไม่รวมกัน: "พบในระบบ" (found) และ "ไม่พบในระบบ" (notfound)
class StockHistoryDetailPage extends StatefulWidget {
  final HistorySession session;

  /// true = รายละเอียดของอะไหล่ (เรียก inventorycount/part/checkHistoryDetail)
  final bool isPart;

  const StockHistoryDetailPage({
    super.key,
    required this.session,
    this.isPart = false,
  });

  @override
  State<StockHistoryDetailPage> createState() => _StockHistoryDetailPageState();
}

class _StockHistoryDetailPageState extends State<StockHistoryDetailPage> {
  final _scroll = ScrollController();
  HistoryDetail? _detail; // null = ยังไม่โหลดเสร็จ

  static const _warnBg = Color(0xFFFFF1D6); // ส้ม: มีในระบบแต่สาขา/คลังไม่ตรง
  static const _warnFg = Color(0xFFB26A00);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetail());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    showProgressLoading(context);

    Map<String, dynamic>? res;
    Object? error;
    try {
      res = widget.isPart
          ? await StockItemApi.partCheckHistoryDetail(context,
              tranId: widget.session.tranId)
          : await StockItemApi.checkHistoryDetail(context,
              tranId: widget.session.tranId);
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

    // response: { status, data: { found: [...], notfound: [...] } }
    final data = res?['data'];
    setState(() {
      _detail = data is Map
          ? HistoryDetail.fromJson(Map<String, dynamic>.from(data))
          : const HistoryDetail();
    });
  }

  // ───────────── ส่วนประกอบ ─────────────
  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 80, child: Text(k, style: appText(size: 14))),
            Text(': ', style: appText(size: 14)),
            Expanded(
              child: Text(v.isEmpty ? '-' : v,
                  style: appText(size: 14, color: Colors.black)),
            ),
          ],
        ),
      );

  Widget _chip(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Text(text,
            style: appText(color: fg, weight: FontWeight.w600, size: 12)),
      );

  Widget _groupHeader(IconData icon, Color color, String title, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child:
                Text(title, style: appText(weight: FontWeight.w700, size: 16)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text('$count รายการ',
                style:
                    appText(color: color, weight: FontWeight.w600, size: 12.5)),
          ),
        ],
      ),
    );
  }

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

  // แสดงเฉพาะค่าที่มี (รายละเอียดอะไหล่อาจไม่มีคลัง)
  Widget _meta(String whName, String time) => Text(
        [
          if (whName.isNotEmpty) 'คลัง $whName',
          if (time.isNotEmpty) '${formatHm(time)} น.',
        ].join(' · '),
        style: appText(size: 12.5, color: Colors.grey.shade600),
      );

  Widget _qtyBox(String label, int value, {bool highlight = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: highlight ? _warnBg : kPanel,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text('$label $value',
            style: appText(
                color: highlight ? _warnFg : kNavy,
                weight: FontWeight.w600,
                size: 12.5)),
      );

  // ───────────── กลุ่ม "พบในระบบ" ─────────────
  Widget _foundCard(HistoryFoundItem it) {
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(it.itemName.isEmpty ? '-' : it.itemName,
            style: appText(
                weight: FontWeight.w600, size: 14, color: Colors.black)),
        const SizedBox(height: 4),
        _meta(it.whName, it.time),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _qtyBox('ตรวจนับ', it.checkQty),
            _qtyBox('ในระบบ', it.stockQty, highlight: it.qtyDiffers),
            if (it.qtyDiffers) _chip('จำนวนไม่เท่ากัน', _warnBg, _warnFg),
          ],
        ),
        // สินค้าที่มีเลขเครื่อง: แสดงเลขเครื่องพร้อมสถานะสาขา/คลัง
        if (it.hasSerial) ...[
          const SizedBox(height: 10),
          Text('เลขเครื่อง',
              style: appText(weight: FontWeight.w600, size: 12.5)),
          for (final s in it.serials)
            Container(
              decoration: BoxDecoration(
                border: Border(
                    top: BorderSide(color: kBlue.withValues(alpha: 0.12))),
              ),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(s.serial,
                        style: appText(size: 13, color: Colors.black)),
                  ),
                  s.matched
                      ? _chip('สาขา/คลังตรงกัน', kOkBg, kOkFg)
                      : _chip('สาขา/คลังไม่ตรงกัน', _warnBg, _warnFg),
                ],
              ),
            ),
        ],
      ],
    ));
  }

  // ───────────── กลุ่ม "ไม่พบในระบบ" ─────────────
  Widget _notFoundCard(HistoryNotFound it) {
    final String title;
    if (it.serial.isNotEmpty) {
      title = 'เลขเครื่อง ${it.serial}';
    } else if (it.barcodeId.isNotEmpty) {
      title = 'บาร์โค้ด ${it.barcodeId}';
    } else {
      title = 'ไม่ระบุหมายเลข';
    }
    return _card(Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: appText(
                      weight: FontWeight.w600, size: 14, color: Colors.black)),
              const SizedBox(height: 4),
              _meta(it.whName, it.time),
            ],
          ),
        ),
        _chip('จำนวน ${it.checkQty}', kErrBg, kErrFg),
      ],
    ));
  }

  Widget _group({
    required IconData icon,
    required Color color,
    required String title,
    required int count,
    required List<Widget> cards,
  }) {
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          _groupHeader(icon, color, title, count),
          if (cards.isEmpty)
            // ไม่มีรายการ → แสดงในการ์ดสีขาว เหมือนการ์ดรายการปกติ
            _card(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: Text('ไม่มีรายการ',
                      style: appText(size: 14, color: Colors.grey.shade600)),
                ),
              ),
            )
          else
            ...cards,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final d = _detail;

    return Scaffold(
      appBar: CustomAppbar(
        title: widget.isPart
            ? 'รายละเอียดการตรวจนับอะไหล่'
            : 'รายละเอียดการตรวจนับสินค้า', 
      ),
      floatingActionButton: BackToTopButton(controller: _scroll),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.calendar_month_outlined,
                      color: kBlue, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(TextSpan(
                        text: s.dateText,
                        style: appText(weight: FontWeight.w700, size: 16),
                        children: [
                          TextSpan(
                            text: '  (รอบที่ ${s.round})',
                            style:
                                appText(color: Colors.grey.shade700, size: 14),
                          ),
                        ],
                      )),
                      const SizedBox(height: 6),
                      if (s.type != null) _kv('ประเภท', s.type!.label),
                      if (s.whName.isNotEmpty) _kv('คลัง', s.whName),
                      _kv('ผู้ตรวจ', s.inspector),
                      _kv('เวลา', s.timeText),
                      if (s.note.isNotEmpty) _kv('หมายเหตุ', s.note),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (d != null) ...[
            const SizedBox(height: 16),
            _group(
              icon: Icons.check_circle_rounded,
              color: kOkFg,
              title: 'พบในระบบ',
              count: d.found.length,
              cards: [for (final it in d.found) _foundCard(it)],
            ),
            const SizedBox(height: 16),
            _group(
              icon: Icons.error_rounded,
              color: kErrFg,
              title: 'ไม่พบในระบบ',
              count: d.notFound.length,
              cards: [for (final it in d.notFound) _notFoundCard(it)],
            ),
          ],
        ],
      ),
    );
  }
}
