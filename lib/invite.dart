// Invite to my room - all in one sheet: Friends, Following, Followers, or any user ID.
// Pick people and they get a private message with a "Join room" button; the room ID can still be copied.
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'dm.dart' show sendPmTo;
import 'follow.dart';
import 'social.dart' show copyId;
import 'state.dart';
import 'ui.dart';

void openInviteSheet(BuildContext context, {required String roomId, required String roomSid, required String title}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xF7151425),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _Invite(roomId: roomId, roomSid: roomSid, title: title),
  );
}

/// a post goes to friends as a private message with an "Open post" button (feed.dart)
void openPostShare(BuildContext context, {required String postId, required String line, required VoidCallback onSent}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xF7151425),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _Invite(roomId: '', roomSid: '', title: line, postId: postId, onSent: onSent),
  );
}

class _Invite extends StatefulWidget {
  final String roomId, roomSid, title;
  final String postId; // not empty = a post is shared, not a room
  final VoidCallback? onSent;
  const _Invite({required this.roomId, required this.roomSid, required this.title, this.postId = '', this.onSent});
  @override
  State<_Invite> createState() => _InviteState();
}

class _InviteState extends State<_Invite> {
  static const tabs = [['friends', 'Friends'], ['following', 'Following'], ['followers', 'Followers'], ['id', 'User ID']];
  int tab = 0;
  final lists = <String, List<Map<String, dynamic>>>{};
  final picked = <String, Map<String, dynamic>>{};
  final idCtl = TextEditingController();
  Map<String, dynamic>? found;
  bool busy = false, sending = false;

  @override
  void initState() {
    super.initState();
    _load('friends');
  }

  Future<void> _load(String k) async {
    if (k == 'id' || lists.containsKey(k)) return;
    final l = await Follow.list(Me.shownId, k).catchError((_) => <Map<String, dynamic>>[]);
    if (mounted) setState(() => lists[k] = l);
  }

  Future<void> _find() async {
    final id = idCtl.text.trim();
    if (id.isEmpty) return;
    setState(() => busy = true);
    Map<String, dynamic>? r;
    try {
      final s = await Cloud.db.collection('pub').doc(id).get();
      if (s.exists) r = {...?s.data(), 'sid': id};
    } catch (_) {}
    if (mounted) setState(() {
      busy = false;
      found = r ?? {'sid': id, 'name': 'ID $id', 'pic': ''};
    });
  }

  Future<void> _send() async {
    if (picked.isEmpty) return;
    setState(() => sending = true);
    var ok = 0;
    for (final p in picked.values) {
      final sent = widget.postId.isNotEmpty
          ? await sendPmTo((p['sid'] ?? '').toString(), (p['name'] ?? '').toString(), (p['pic'] ?? '').toString(), 'post', widget.title, {'post': widget.postId})
          : await sendPmTo((p['sid'] ?? '').toString(), (p['name'] ?? '').toString(), (p['pic'] ?? '').toString(), 'invite',
          'Join my room: ${widget.title} (Room ID ${widget.roomSid})', {'room': widget.roomId, 'roomSid': widget.roomSid});
      if (sent) ok++;
    }
    if (ok > 0) widget.onSent?.call();
    if (!mounted) return;
    final m = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    m.showSnackBar(SnackBar(content: Text('${widget.postId.isEmpty ? 'Invite' : 'Post'} sent to $ok people')));
  }

  Widget _row(Map<String, dynamic> d) {
    final id = (d['sid'] ?? '').toString();
    final on = picked.containsKey(id);
    return ListTile(
      dense: true,
      leading: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 38),
      title: Text((d['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('ID $id', style: const TextStyle(color: kSub, fontSize: 11)),
      trailing: Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: on ? kGold : Colors.white38),
      onTap: () => setState(() => on ? picked.remove(id) : picked[id] = d),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = tabs[tab][0];
    final l = lists[k];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(children: [
            const SizedBox(height: 12),
            Text(widget.postId.isEmpty ? 'Invite' : 'Share post', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 8),
            SizedBox(
              height: 38,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
                for (var i = 0; i < tabs.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(tabs[i][1]),
                      selected: tab == i,
                      onSelected: (_) {
                        setState(() => tab = i);
                        _load(tabs[i][0]);
                      },
                    ),
                  ),
              ]),
            ),
            Expanded(
              child: k == 'id'
                  ? ListView(padding: const EdgeInsets.all(14), children: [
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: idCtl,
                            keyboardType: TextInputType.number,
                            onSubmitted: (_) => _find(),
                            decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Enter User ID',
                                filled: true,
                                fillColor: Colors.white10,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(onPressed: busy ? null : _find, child: const Text('Dhoondo')),
                      ]),
                      if (found != null) _row(found!),
                    ])
                  : l == null
                      ? const Center(child: CircularProgressIndicator())
                      : l.isEmpty
                          ? Center(child: Text('No ${tabs[tab][1]}', style: const TextStyle(color: kSub)))
                          : ListView(children: [for (final d in l) _row(d)]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
              child: Row(children: [
                if (widget.postId.isEmpty) OutlinedButton.icon(
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Room ID'),
                  onPressed: () => copyId(context, widget.roomSid, what: 'Room ID'),
                ),
                if (widget.postId.isEmpty) const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.send_rounded),
                    label: Text(sending ? 'Sending...' : '${widget.postId.isEmpty ? 'Send invite' : 'Send'} (${picked.length})'),
                    onPressed: picked.isEmpty || sending ? null : _send,
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
