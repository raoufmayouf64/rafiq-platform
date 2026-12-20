import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../minutes.dart';
import '../theme.dart';

/// One محضر, drawn at the exact shape of an A4 sheet.
///
/// It is a widget and not a page description so that the thing he sees on the
/// screen is the thing that comes out of the printer: the same text engine
/// shapes the Arabic in both, joined and right to left, which a PDF library
/// drawing glyph by glyph would not do.
class MinutesPage extends StatelessWidget {
  const MinutesPage({super.key, required this.m});

  final Minutes m;

  static const double width = 794; // A4 at 96 dpi
  static const double height = 1123;

  @override
  Widget build(BuildContext context) {
    final rows = m.rows;
    return Container(
      width: width,
      height: height,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(34, 30, 34, 26),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: DefaultTextStyle(
          style: const TextStyle(color: Colors.black, fontFamily: 'Tajawal', fontSize: 11.5, height: 1.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Image.asset('assets/univ_emblem.png', height: 92, fit: BoxFit.contain),
              ),
              const SizedBox(height: 6),
              _head(),
              const SizedBox(height: 8),
              const Center(
                child: Text('محضر نقاط',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, decoration: TextDecoration.underline)),
              ),
              const SizedBox(height: 8),
              _fields(),
              const SizedBox(height: 8),
              _marks(rows),
              const SizedBox(height: 8),
              _stats(rows.length),
              const Spacer(),
              _signatures(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _head() => Column(children: [
        const Text('الجمهورية الجزائرية الديمقراطية الشعبية',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        const Text('وزارة التعليم العالي والبحث العلمي', style: TextStyle(fontSize: 12)),
        Text(m.universityName, style: const TextStyle(fontSize: 12)),
        if (m.facultyName.isNotEmpty) Text('كلية ${m.facultyName}', style: const TextStyle(fontSize: 12)),
        if (m.departmentName.isNotEmpty) Text('قسم ${m.departmentName}', style: const TextStyle(fontSize: 12)),
      ]);

  Widget _cell(String v, {bool head = false, int? flex, double size = 11, TextAlign align = TextAlign.center}) => Expanded(
        flex: flex ?? 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: head ? const Color(0xFFF1F1F1) : null,
            border: Border.all(color: Colors.black54, width: 0.7),
          ),
          child: Text(v,
              textAlign: align,
              style: TextStyle(fontSize: size, fontWeight: head ? FontWeight.w700 : FontWeight.w400)),
        ),
      );

  Widget _fields() => Column(children: [
        Row(children: [
          _cell('المقياس', head: true, flex: 2),
          _cell(m.course.name, flex: 4, align: TextAlign.right),
          _cell('الفوج', head: true, flex: 2),
          _cell(m.group, flex: 3),
          _cell('الأستاذ', head: true, flex: 2),
          _cell(m.teacherName, flex: 4, align: TextAlign.right),
        ]),
        Row(children: [
          _cell('السنة الجامعية', head: true, flex: 2),
          _cell(m.academicYear, flex: 2),
          _cell('السداسي', head: true, flex: 2),
          _cell(m.course.semester, flex: 2),
          _cell('التاريخ', head: true, flex: 2),
          _cell(m.dateText, flex: 2),
        ]),
      ]);

  Widget _marks(List rows) {
    final body = <Widget>[
      Row(children: [
        _cell('رقم', head: true, flex: 1),
        _cell('اللقب والاسم', head: true, flex: 6),
        _cell('رقم التسجيل', head: true, flex: 3),
        _cell('النقطة', head: true, flex: 2),
        _cell('الملاحظة', head: true, flex: 3),
      ]),
    ];
    if (rows.isEmpty) {
      body.add(Row(children: [_cell('لا يوجد طلبة في هذا الفوج.', flex: 15)]));
    }
    for (var i = 0; i < rows.length; i++) {
      final s = rows[i];
      body.add(Row(children: [
        _cell('${i + 1}', flex: 1),
        _cell('${s.lastName} ${s.firstName}'.trim(), flex: 6, align: TextAlign.right),
        _cell(s.regNo, flex: 3),
        _cell(m.markOf(s), flex: 2),
        _cell(m.noteOf(s), flex: 3),
      ]));
    }
    return Column(children: body);
  }

  /// The four counts add up to the roster: a student without a mark is
  /// counted as غير مقيَّم rather than dropped, so a reader can check the row.
  Widget _stats(int total) => Row(children: [
        _cell('عدد الطلبة', head: true, flex: 3, size: 10),
        _cell('$total', flex: 2, size: 10),
        _cell('الناجحين', head: true, flex: 3, size: 10),
        _cell('${m.passed}', flex: 2, size: 10),
        _cell('الراسبين', head: true, flex: 3, size: 10),
        _cell('${m.failed}', flex: 2, size: 10),
        _cell('غير مقيَّم', head: true, flex: 3, size: 10),
        _cell('${m.ungraded}', flex: 2, size: 10),
        _cell('المعدل العام', head: true, flex: 3, size: 10),
        _cell(m.mean, flex: 2, size: 10),
      ]);

  Widget _signatures() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _sign('توقيع الأستاذ', m.teacherName),
          _sign('توقيع رئيس القسم', m.departmentName),
        ],
      );

  Widget _sign(String label, String name) => SizedBox(
        width: 260,
        child: Column(children: [
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 46),
          Container(height: 1, color: Colors.black54),
          const SizedBox(height: 4),
          Text(name, style: const TextStyle(fontSize: 11)),
        ]),
      );
}

/// Turns the drawn page into a PDF: the sheet is captured at print resolution
/// and placed whole on one A4 page, so the PDF is the page and not a second
/// rendering of it that could differ.
Future<Uint8List> minutesPdfFrom(GlobalKey boundaryKey) async {
  final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 3);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final png = data!.buffer.asUint8List();
  final doc = pw.Document();
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: pw.EdgeInsets.zero,
    build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
  ));
  return await doc.save();
}

/// The محضر on screen: the sheet, a group to pick, and one button that shares
/// the PDF the same way every other export in the app leaves the phone.
class MinutesScreen extends StatefulWidget {
  const MinutesScreen({super.key, required this.minutes, required this.onShare});

  final Minutes minutes;
  final Future<void> Function(Uint8List bytes, String filename) onShare;

  @override
  State<MinutesScreen> createState() => _MinutesScreenState();
}

class _MinutesScreenState extends State<MinutesScreen> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await minutesPdfFrom(_key);
      await widget.onShare(bytes, 'محضر-${widget.minutes.group}.pdf');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إنشاء الملف. تحقق من الاتصال ثم أعد المحاولة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('محضر النقاط'),
        actions: [
          IconButton(
            tooltip: 'مشاركة PDF',
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.ios_share_outlined),
            onPressed: _busy ? null : _share,
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: InteractiveViewer(
            maxScale: 4,
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: RepaintBoundary(key: _key, child: MinutesPage(m: widget.minutes)),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _share,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('مشاركة المحضر PDF'),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
