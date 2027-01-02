// Messages > Official (owner 1 Jan): one line on top of Messages, inside it a section for every kind of message.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cloud.dart';
import 'dm.dart' show openChatId, openDm;
import 'flavor.dart';
import 'ledger.dart' show ReceiptsRow;
import 'me.dart' show toast;
import 'newyear.dart';
import 'notes.dart';
import 'official.dart';
import 'requestbar.dart';
import 'state.dart';
import 'ui.dart';

/// a page of Messages: with the New Year look while that is on
class MsgPage extends StatelessWidget {
  final String title;
  final Widget child;
  const MsgPage(this.title, {super.key, required this.child});
  @override
  Widget build(BuildContext context) => !NewYear.on
      ? Scaffold(appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900))), body: child)
      : Scaffold(
          body: NyPage(
            child: SafeArea(
              bottom: false,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const NyGap(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 8, 14, 10),
                  child: Row(children: [
                    if (Navigator.canPop(context)) const BackButton(color: NewYear.ink) else const SizedBox(width: 10),
                    Flexible(
                      child: Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: NewYear.ink, fontSize: 22, fontWeight: FontWeight.w900, shadows: NewYear.glow)),
                    ),
                  ]),
                ),
                Expanded(child: child),
              ]),
            ),
          ),
        );
}

/// New Year: every line on its own glossy card
Widget msgCard(int i, Widget child) => NewYear.on
    ? Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: NyCard(NyTint.at(i), light: true, radius: 17, line: 2, child: Material(type: MaterialType.transparency, child: child)))
    : child;

String msgTime(int ms) {
  if (ms <= 0) return '';
  final t = DateTime.fromMillisecondsSinceEpoch(ms), n = DateTime.now();
  String two(int x) => x.toString().padLeft(2, '0');
  return n.year == t.year && n.month == t.month && n.day == t.day ? '${two(t.hour)}:${two(t.minute)}' : '${t.day}/${t.month}';
}

class UnreadPill extends StatelessWidget {
  final int n;
  const UnreadPill(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: kPink, borderRadius: BorderRadius.circular(10)),
        child: Text(n > 99 ? '99+' : '$n', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
      );
}

class _Row extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, sub;
  final int unread;
  final VoidCallback onTap;
  const _Row(this.icon, this.color, this.title, this.sub, this.unread, this.onTap);
  @override
  Widget build(BuildContext context) => ListTile(
        leading: CircleAvatar(radius: 24, backgroundColor: color, child: Icon(icon, color: Colors.white)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: nySub)),
        trailing: unread > 0 ? UnreadPill(unread) : Icon(Icons.chevron_right_rounded, color: nySub),
        onTap: onTap,
      );
}

/// the one line on top of Messages
class OfficialRow extends StatelessWidget {
  final Inbox? box;
  const OfficialRow(this.box, {super.key});
  @override
  Widget build(BuildContext context) {
    final last = box?.fresh ?? '';
    return _Row(Icons.verified_user_rounded, const Color(0xFF2476E0), 'Official', last.isEmpty ? 'Complaints, receipts, salary, posts' : last, box?.unread ?? 0,
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OfficialHub())));
  }
}

/// how many complaints are open (owner)
class _OpenComplaints extends StatefulWidget {
  final Widget Function(int) builder;
  const _OpenComplaints(this.builder);
  @override
  State<_OpenComplaints> createState() => _OpenComplaintsState();
}

class _OpenComplaintsState extends State<_OpenComplaints> {
  final open = Cloud.db.collection('complaints').where('status', isEqualTo: 'open').limit(50).snapshots();
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: open, builder: (_, s) => widget.builder(s.data?.docs.length ?? 0));
}

class OfficialHub extends StatelessWidget {
  const OfficialHub({super.key});

  @override
  Widget build(BuildContext context) => MsgPage('Official',
      child: InboxBuilder((context, box, err) {
        if (err != null) return Center(child: Text('Could not load: $err', style: TextStyle(color: nySub)));
        if (box == null) return const Center(child: CircularProgressIndicator());
        void go(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p));
        Widget sec(Sec s) {
          final i = box.secs[s]!;
          return _Row(s.icon, s.color, s.head, i.last.isEmpty ? s.hint : i.last, i.unread, () => go(NotesPage(s)));
        }

        final c = box.secs[Sec.complaints]!;
        final rows = <Widget>[
          if (!Me.isOwner || kVibe)
            _Row(Icons.support_agent_rounded, const Color(0xFF2476E0), 'Write a complaint', 'Or talk to an official', 0, () => go(const OfficialPage())),
          if (Me.isOwner)
            _OpenComplaints((n) => _Row(Sec.complaints.icon, Sec.complaints.color, 'Complaints and reports', n == 0 ? 'No open complaint' : '${n >= 50 ? '50+' : n} open', c.unread, () {
              NoteStore.i.read(Sec.complaints, box);
              go(const ComplaintsPage());
            }))
          else if (iAmOfficial)
            _Row(Sec.complaints.icon, Sec.complaints.color, 'Complaints', c.last.isEmpty ? Sec.complaints.about : c.last, c.unread, () {
              NoteStore.i.read(Sec.complaints, box);
              go(const ComplaintsPage());
            })
          else
            sec(Sec.complaints),
          if (Me.isOwner) const ReceiptsRow(),
          sec(Sec.coins),
          sec(Sec.salary),
          sec(Sec.posts),
          sec(Sec.family),
          if (Me.isOwner || box.secs[Sec.cp]!.unread > 0) sec(Sec.cp),
          // for everybody (owner 2 Jan): "The app owner changed your name" comes here; without this line nobody could read it, so it never went away
          sec(Sec.alerts),
        ];
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [for (var i = 0; i < rows.length; i++) msgCard(i, rows[i])]);
      }));
}

/// one section: who it is from, what it says, when; newest first
class NotesPage extends StatelessWidget {
  final Sec sec;
  const NotesPage(this.sec, {super.key});
  @override
  Widget build(BuildContext context) => MsgPage(sec.head, child: NotesBody(sec));
}

/// while [child] is on the screen, what comes into the section counts as read
class ReadHere extends StatelessWidget {
  final Sec sec;
  final Widget child;
  const ReadHere(this.sec, {super.key, required this.child});
  @override
  Widget build(BuildContext context) => Cloud.user == null || Me.shownId.isEmpty
      ? child
      : Stack(children: [
          Positioned.fill(child: child),
          InboxBuilder((context, box, err) {
            if ((box?.secs[sec]!.unread ?? 0) > 0) scheduleMicrotask(() => NoteStore.i.read(sec, box!));
            return const SizedBox.shrink();
          }),
        ]);
}

/// the same inside a page that has no New Year look of its own
class NotesTab extends StatelessWidget {
  final Sec sec;
  const NotesTab(this.sec, {super.key});
  @override
  Widget build(BuildContext context) => NewYear.on
      ? DecoratedBox(decoration: const BoxDecoration(gradient: NewYear.page), child: NyInk(child: Padding(padding: const EdgeInsets.only(top: 12), child: NotesBody(sec))))
      : NotesBody(sec);
}

class NotesBody extends StatefulWidget {
  final Sec sec;
  const NotesBody(this.sec, {super.key});
  @override
  State<NotesBody> createState() => _NotesBodyState();
}

class _NotesBodyState extends State<NotesBody> {
  Sec get sec => widget.sec;
  final me = Me.shownId;
  int max = 100;
  final subs = <StreamSubscription>[];
  final got = <String, List<Note>>{};
  final fullOf = <String, bool>{};
  String err = '';

  /// requests and reports went to ALERTS in older versions
  List<String> get from => [sec.id, if (Me.isOwner && (sec == Sec.posts || sec == Sec.complaints)) Sec.alerts.id];

  @override
  void initState() {
    super.initState();
    openChatId = sec.id;
    _listen();
  }

  void _listen() {
    for (final s in subs) {
      s.cancel();
    }
    subs.clear();
    for (final id in from) {
      final chat = me.compareTo(id) < 0 ? '${me}_$id' : '${id}_$me';
      subs.add(Cloud.db.collection('chats').doc(chat).collection('msgs').orderBy('at', descending: true).limit(max).snapshots().listen((q) {
        if (!mounted) return;
        setState(() {
          fullOf[id] = q.docs.length >= max;
          got[id] = [
            for (final d in q.docs)
              if (id != Sec.alerts.id || (secOf(d.data()) ?? Sec.alerts) == sec) Note.line(d.id, sec, d.data())
          ];
        });
      }, onError: (e) {
        if (mounted) setState(() => err = '$e');
      }));
    }
  }

  @override
  void dispose() {
    for (final s in subs) {
      s.cancel();
    }
    if (openChatId == sec.id) openChatId = '';
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InboxBuilder((context, box, _) {
        if ((box?.secs[sec]!.unread ?? 0) > 0) scheduleMicrotask(() => NoteStore.i.read(sec, box!));
        if (err.isNotEmpty) return Center(child: Text('Could not load: $err', style: TextStyle(color: nySub)));
        if (got.length < from.length) return const Center(child: CircularProgressIndicator());
        final list = [for (final l in got.values) ...l, ...NoteStore.i.of(sec)]..sort((a, b) => b.ms.compareTo(a.ms));
        return NotesList(list,
            empty: 'Nothing here yet\n${sec.hint}',
            onMore: !fullOf.containsValue(true)
                ? null
                : () {
                    max += 200;
                    _listen();
                  });
      });
}

class NotesList extends StatelessWidget {
  final List<Note> list;
  final String empty;
  final VoidCallback? onMore;
  const NotesList(this.list, {super.key, this.empty = 'Nothing here yet', this.onMore});
  @override
  Widget build(BuildContext context) {
    if (list.isEmpty && onMore == null) return Center(child: Text(empty, textAlign: TextAlign.center, style: TextStyle(color: nySub)));
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: list.length + (onMore == null ? 0 : 1),
      itemBuilder: (_, i) => i == list.length ? TextButton(onPressed: onMore, child: const Text('Show older ones')) : msgCard(i, _NoteCard(list[i])),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final Note n;
  const _NoteCard(this.n);
  @override
  Widget build(BuildContext context) {
    final lines = n.text.split('\n'), bar = RequestBar.of(n);
    final person = RegExp(r'^\d+$').hasMatch(n.who) && n.who != Me.shownId;
    final name = n.name.isEmpty ? 'ID ${n.who}' : n.name;
    return InkWell(
      onLongPress: () {
        Clipboard.setData(ClipboardData(text: n.text));
        toast(context, 'Message copied');
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (person) ...[
              Avatar(name, size: 30, ring: false),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                    TextSpan(children: [
                      if (n.mine) TextSpan(text: 'To: ', style: TextStyle(color: nySub)),
                      TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w900)),
                      if (n.name.isNotEmpty) TextSpan(text: '  ID ${n.who}', style: TextStyle(color: nySub, fontSize: 11, fontWeight: FontWeight.w700)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
            ] else
              const Spacer(),
            Text(msgTime(n.ms), style: TextStyle(color: nySub, fontSize: 11)),
            if (person)
              IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Open chat',
                  onPressed: () => openDm(context, id: n.who, name: name),
                  icon: Icon(Icons.chat_bubble_outline_rounded, size: 19, color: nySub)),
          ]),
          const SizedBox(height: 4),
          Text(lines.first, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          if (lines.length > 1) Text(lines.skip(1).join('\n').trim(), style: TextStyle(color: nySub, fontSize: 13)),
          if (bar != null) bar,
        ]),
      ),
    );
  }
}
