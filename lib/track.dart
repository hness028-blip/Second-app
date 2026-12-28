// Track: go to the voice room a person is in right now (never the phone's location), and the card with the
// Track button on top of a private chat (owner 28 Dec: photo, badges, ID, Track; a tap on it opens the profile).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'cloud.dart';
import 'liveroom.dart' show LiveRoomPage, backToRoom;
import 'me.dart' show toast;
import 'roomhub.dart' show payJoinFee;
import 'roomplus.dart' show MiniRoom;
import 'social.dart' show FullProfilePage, badgeLine, freshPublic;
import 'ui.dart';

/// The room this person is in, '' = none. [pub] = the public card, [here] = the mark inside that room, which goes
/// away when the person leaves. Somebody in Hidden mode is in no room for everybody else.
String trackedRoom(Map<String, dynamic> pub, Map<String, dynamic>? here, DateTime now) {
  final rid = (pub['room'] ?? '').toString();
  if (rid.isEmpty || pub['hid'] == true || here == null || here['ghost'] == true) return '';
  final at = here['at'];
  // the mark is renewed every 3.5 min; much older = the app was closed inside the room
  if (at is! Timestamp || now.difference(at.toDate()).inMinutes >= 10) return '';
  return rid;
}

/// Opens the room [id] is in, the same way as from Home (code, join fee, kicks and blocks count), or says there is none.
Future<void> trackUser(BuildContext context, String id, String name) async {
  final who = name.isEmpty ? 'This person' : name;
  try {
    const wait = Duration(seconds: 8);
    final pub = (await Cloud.db.collection('pub').doc(id).get().timeout(wait)).data() ?? {};
    final last = (pub['room'] ?? '').toString(), uid = (pub['uid'] ?? '').toString();
    final room = last.isEmpty ? null : Cloud.db.collection('rooms').doc(last);
    final here = room == null || uid.isEmpty ? null : (await room.collection('here').doc(uid).get().timeout(wait)).data();
    final rid = trackedRoom(pub, here, DateTime.now());
    final info = rid.isEmpty ? null : (await room!.get().timeout(wait)).data();
    if (!context.mounted) return;
    if (info == null || info['closed'] == true) {
      toast(context, '$who is not in any room right now');
      return;
    }
    if (backToRoom(rid)) return; // the chat was opened inside that same room
    // my own minimized room opens again without asking for the code
    if (MiniRoom.roomId != rid && !await payJoinFee(context, rid, info)) return;
    if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: rid)));
  } catch (_) {
    if (context.mounted) toast(context, 'Could not find the room - try again');
  }
}

/// On top of a private chat: photo, badges, ID and Track; the arrows fold it.
class ChatTopCard extends StatefulWidget {
  final String id, name, pic;
  const ChatTopCard({super.key, required this.id, required this.name, this.pic = ''});
  @override
  State<ChatTopCard> createState() => _ChatTopCardState();
}

class _ChatTopCardState extends State<ChatTopCard> {
  static bool _folded = false; // stays as I left it for the next chat too
  bool _busy = false;
  late Map<String, dynamic> d = {'sid': widget.id, 'name': widget.name, 'pic': widget.pic};

  @override
  void initState() {
    super.initState();
    if (Cloud.user == null) return;
    freshPublic({'sid': widget.id}).then((p) {
      if (!mounted) return;
      setState(() => d = {
            ...p,
            if ((p['name'] ?? '').toString().isEmpty) 'name': widget.name,
            if ((p['pic'] ?? '').toString().isEmpty) 'pic': widget.pic,
          });
    });
  }

  void _profile() => Navigator.push(context, MaterialPageRoute(builder: (_) => FullProfilePage(data: d)));

  Future<void> _track() async {
    if (_busy) return;
    setState(() => _busy = true);
    await trackUser(context, widget.id, widget.name);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!_folded)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 0),
            child: Row(children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _profile,
                  child: Row(children: [
                    Avatar(widget.name, pic: (d['pic'] ?? '').toString(), size: 48, ring: false),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        // one line; many badges slide sideways
                        SingleChildScrollView(scrollDirection: Axis.horizontal, child: badgeLine(d)),
                        const SizedBox(height: 4),
                        Text('ID: ${widget.id}', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: kSub)),
                      ]),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: kGold,
                  side: BorderSide(color: kGold.withValues(alpha: 0.6)),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _track,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kGold))
                    : const Icon(Icons.meeting_room_rounded, size: 18),
                label: const Text('Track', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ]),
          ),
        InkWell(
          onTap: () => setState(() => _folded = !_folded),
          child: SizedBox(
            width: double.infinity,
            height: 26,
            child: Icon(_folded ? Icons.keyboard_double_arrow_down_rounded : Icons.keyboard_double_arrow_up_rounded, size: 20, color: Colors.white38),
          ),
        ),
      ]),
    );
  }
}
