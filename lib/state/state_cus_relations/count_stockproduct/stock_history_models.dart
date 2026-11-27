// ประวัติการตรวจนับ: model + ฟังก์ชันวันที่/เวลา

enum CountType { serial, qty }

extension CountTypeLabel on CountType {
  String get label =>
      this == CountType.serial ? 'สแกนเลขเครื่อง' : 'นับจำนวนสินค้า';
  String get shortLabel =>
      this == CountType.serial ? 'สแกนเลขเครื่อง' : 'นับจำนวน';
}

// ═════════════ รายการรอบการตรวจนับ (inventorycount/checkHistory) ═════════════

/// การตรวจนับหนึ่งรอบ (หนึ่งรายการจาก response ของ checkHistory)
class HistorySession {
  final String tranId; // รหัสรอบ → ส่งให้ API checkHistoryDetail
  final DateTime? date;
  final int round;
  final CountType? type; // null = ไม่ทราบ (response ไม่มีฟิลด์ประเภท)
  final String inspector; // createName
  final String whName;
  final String timeText; // เช่น "09:50 - 10:10 น."
  final String note;
  final int count; // cQty = จำนวนรายการ

  const HistorySession({
    this.tranId = '',
    this.date,
    this.round = 0,
    this.type,
    this.inspector = '',
    this.whName = '',
    this.timeText = '',
    this.note = '',
    this.count = 0,
  });

  String get dateText => date == null ? '-' : formatBeLong(date!);

  /// แปลงจาก response:
  /// { tranId, date: "25691114", minTime: "0950", maxTime: "1010",
  ///   round: 1, createName, cQty: "8", note }
  /// [type] / [whName] ไม่อยู่ใน response จึงรับมาจากตัวกรองที่ผู้ใช้เลือก
  factory HistorySession.fromJson(
    Map<String, dynamic> j, {
    CountType? type,
    String whName = '',
  }) {
    final minT = formatHm('${j['minTime'] ?? ''}');
    final maxT = formatHm('${j['maxTime'] ?? ''}');
    return HistorySession(
      tranId: '${j['tranId'] ?? ''}',
      date: parseBeApiDate('${j['date'] ?? ''}'),
      round: int.tryParse('${j['round']}') ?? 0,
      type: type,
      inspector: '${j['createName'] ?? ''}',
      whName: whName,
      timeText: (minT.isEmpty && maxT.isEmpty)
          ? ''
          : (minT == maxT || maxT.isEmpty)
              ? '$minT น.'
              : '$minT - $maxT น.',
      note: '${j['note'] ?? ''}',
      count: int.tryParse('${j['cQty']}') ?? 0,
    );
  }
}

// ═════════════ รายละเอียดรอบ (inventorycount/checkHistoryDetail) ═════════════

/// เลขเครื่องหนึ่งตัวของสินค้าที่พบในระบบ
/// status: 0 = สาขาหรือคลังไม่ตรงกัน, 1 = สาขาและคลังตรงกัน
class HistorySerial {
  final String serial;
  final int status;
  const HistorySerial(this.serial, this.status);

  bool get matched => status == 1;
}

/// สินค้าที่พบในระบบ (กลุ่ม found)
/// - สินค้าที่มีเลขเครื่อง จะมี serials (พร้อม status)
/// - สินค้านับจำนวน ไม่มี serials
class HistoryFoundItem {
  final String whName;
  final String itemName;
  final String time; // "0950"
  final int checkQty; // จำนวนที่ตรวจนับ
  final int stockQty; // จำนวนในระบบ
  final List<HistorySerial> serials;

  const HistoryFoundItem({
    required this.whName,
    required this.itemName,
    required this.time,
    required this.checkQty,
    required this.stockQty,
    this.serials = const [],
  });

  bool get hasSerial => serials.isNotEmpty;
  bool get qtyDiffers => checkQty != stockQty;

  factory HistoryFoundItem.fromJson(Map<String, dynamic> j) {
    final list = (j['serialList'] as List?) ?? [];
    return HistoryFoundItem(
      whName: '${j['whName'] ?? ''}',
      itemName: '${j['itemName'] ?? ''}',
      time: '${j['time'] ?? ''}',
      checkQty: int.tryParse('${j['checkQty']}') ?? 0,
      stockQty: int.tryParse('${j['stockQty']}') ?? 0,
      serials: [
        for (final e in list)
          HistorySerial(
            '${(e as Map)['serial'] ?? ''}',
            int.tryParse('${e['status']}') ?? 0,
          ),
      ],
    );
  }
}

/// รายการที่ไม่พบในระบบ (กลุ่ม notfound): เลขเครื่อง หรือ บาร์โค้ดที่หาสินค้าไม่เจอ
class HistoryNotFound {
  final String whName;
  final String time;
  final int checkQty;
  final String serial; // ว่างถ้าเป็นบาร์โค้ด
  final String barcodeId; // ว่างถ้าเป็นเลขเครื่อง (หรือไม่ระบุ)

  const HistoryNotFound({
    required this.whName,
    required this.time,
    required this.checkQty,
    this.serial = '',
    this.barcodeId = '',
  });

  factory HistoryNotFound.fromJson(Map<String, dynamic> j) => HistoryNotFound(
        whName: '${j['whName'] ?? ''}',
        time: '${j['time'] ?? ''}',
        checkQty: int.tryParse('${j['checkQty']}') ?? 0,
        serial: '${j['serial'] ?? ''}',
        barcodeId: '${j['barcodeId'] ?? ''}',
      );
}

/// รายละเอียดทั้งรอบ แยกเป็น 2 กลุ่ม (ไม่รวมกัน)
class HistoryDetail {
  final List<HistoryFoundItem> found;
  final List<HistoryNotFound> notFound;
  const HistoryDetail({this.found = const [], this.notFound = const []});

  /// [data] = ค่าของ "data" ใน response: { found: [...], notfound: [...] }
  factory HistoryDetail.fromJson(Map<String, dynamic> data) => HistoryDetail(
        found: [
          for (final e in (data['found'] as List?) ?? [])
            HistoryFoundItem.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
        notFound: [
          for (final e in (data['notfound'] as List?) ?? [])
            HistoryNotFound.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
      );
}

// ═════════════ วันที่ / เวลา ═════════════
const _thMonths = [
  'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
  'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// 01/08/2568
String formatBeDate(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year + 543}';

/// รูปแบบส่ง API: พ.ศ. yyyyMMdd เช่น 25690113
String formatBeApiDate(DateTime d) =>
    '${d.year + 543}${_two(d.month)}${_two(d.day)}';

/// 23 ส.ค. 2568
String formatBeLong(DateTime d) =>
    '${_two(d.day)} ${_thMonths[d.month - 1]} ${d.year + 543}';

/// "25691114" → DateTime(2026, 11, 14) (คืน null ถ้ารูปแบบไม่ถูกต้อง)
DateTime? parseBeApiDate(String s) {
  if (s.length != 8) return null;
  final y = int.tryParse(s.substring(0, 4));
  final m = int.tryParse(s.substring(4, 6));
  final d = int.tryParse(s.substring(6, 8));
  if (y == null || m == null || d == null) return null;
  return DateTime(y - 543, m, d);
}

/// "0950" → "09:50"
String formatHm(String s) =>
    s.length == 4 ? '${s.substring(0, 2)}:${s.substring(2)}' : s;