import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../design_system.dart';
import '../reports.dart';

/// What people sent from «عندي مشكل», newest first.
///
/// Only the platform's owner can open this screen: the rules refuse the list
/// to everyone else. Opening a report marks it read, and the count on the
/// entry drops with it.
class ReportsScreen extends StatefulWidget {
  final ReportsSource source;
  const ReportsScreen({super.key, required this.source});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  StreamSubscription<List<ProblemReport>>? _sub;
  List<ProblemReport> _items = const [];
  bool _loading = true;
  String? _error;
  final Set<String> _open = {};

  @override
  void initState() {
    super.initState();
    _sub = widget.source.watch().listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _items = list;
          _loading = false;
          _error = null;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'تعذر تحميل الرسائل. تحقق من الاتصال ثم أعد المحاولة.';
        });
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _tap(ProblemReport r) {
    setState(() {
      if (_open.contains(r.id)) {
        _open.remove(r.id);
      } else {
        _open.add(r.id);
      }
    });
    if (!r.read) {
      // Best effort: the count is a convenience, not a record.
      widget.source.markRead(r.id).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return DsPage(
      title: 'الرسائل',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_loading)
          const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
        else if (_error != null)
          DsCard(child: Text(_error!, style: Ds.text))
        else if (_items.isEmpty)
          DsCard(
            child: Column(children: [
              Icon(Icons.forum_outlined, size: 40, color: Ds.muted),
              const SizedBox(height: 10),
              Text('لا توجد رسالة بعد.', style: Ds.text),
            ]),
          )
        else
          for (final r in _items) ...[
            _row(r),
            const SizedBox(height: 10),
          ],
      ]),
    );
  }

  Widget _row(ProblemReport r) {
    final opened = _open.contains(r.id);
    return DsCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          DsIconTile(Icons.support_agent_outlined, tint: Ds.teal, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(
                    r.name.isEmpty ? r.roleLabel : r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: Ds.fontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Ds.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Ds.pale,
                    borderRadius: const BorderRadius.all(Ds.rPill),
                  ),
                  child: Text(
                    r.roleLabel,
                    style: TextStyle(
                      fontFamily: Ds.fontFamily,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Ds.teal,
                    ),
                  ),
                ),
                if (!r.read) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Ds.teal),
                  ),
                ],
              ]),
              const SizedBox(height: 3),
              Text(
                '${r.buildLabel} · ${reportTime(r.at)}',
                style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, color: Ds.muted),
              ),
            ]),
          ),
          Icon(opened ? Icons.expand_less : Icons.expand_more, size: 20, color: Ds.muted),
        ]),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _tap(r),
          child: Text(
            r.text,
            maxLines: opened ? null : 2,
            overflow: opened ? null : TextOverflow.ellipsis,
            style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, height: 1.75, color: Ds.body),
          ),
        ),
      ]),
    );
  }
}
