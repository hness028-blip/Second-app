// Owner Panel > Check chats: when someone gets a complaint, the owner puts their ID and reads their PMs
// (nothing is sent, nothing is marked read). Long-press a message or a chat = delete it.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'ui.dart';

CollectionReference<Map<String, dynamic>> get _chats => Cloud.db.collection('chats');

class ChatCheckPage extends StatefulWidget {
  final String startId;
  const ChatCheckPage({super.key, this.startId = ''});
  @override
  State<ChatCheckPage> createState() => _ChatCheckPageState();
}

class _ChatCheckPageState extends State<ChatCheckPage> {
  late final idCtl = TextEditingController(text: widget.startId);
  String id = '';

  @override
  void initState() {
    super.initState();
    id = widget.startId.trim();
  }

  @override
  void dispose() {
    idCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: idCtl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: kText),
                decoration: const InputDecoration(hintText: 'User ID', isDense: true, filled: true, fillColor: kCard2),
                onSubmitted: (v) => setState(() => id = v.trim()),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => setState(() => id = idCtl.text.trim()), child: const Text('Check')),
          ]),
        ),
        Expanded(
          child: id.isEmpty
              ? const Center(child: Text('Put the ID of the person with a complaint', style: TextStyle(color: kSub)))
              : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _chats.where('ids', arrayContains: id).snapshots(),
                  builder: (_, s) {
                    if (s.hasError) return Center(child: Text('Could not load: ${s.error}', style: const TextStyle(color: kSub)));
                    if (!s.hasData) return const Center(child: CircularProgressIndicator());
                    final docs = [...s.data!.docs]..sort((a, b) {
                        final x = a.data()['at'], y = b.data()['at'];
                        if (x is! Timestamp) return 1;
                        if (y is! Timestamp) return -1;
                        return y.compareTo(x);
                      });
                    if (docs.isEmpty) return const Center(child: Text('No PMs for this ID', style: TextStyle(color: kSub)));
                    return ListView(children: [
                      for (final d in docs)
                        Builder(builder: (_) {
                          final m = d.data();
                          final other = ((m['ids'] as List?) ?? const [])
                              .map((e) => e.toString())
                              .firstWhere((e) => e != id, orElse: () => '');
                          final names = (m['names'] as Map?) ?? const {};
                          final title = '${names[id] ?? id}  ↔  ${names[other] ?? other} (ID $other)';
                          return ListTile(
                            // owner: long-press = delete this whole chat (both sides)
                            onLongPress: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text('Delete this whole chat?'),
                                  content: Text(title),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
                                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                                  ],
                                ),
                              );
                              if (ok != true) return;
                              final ms = await d.reference.collection('msgs').limit(500).get();
                              for (final x in ms.docs) {
                                await x.reference.delete().catchError((_) {});
                              }
                              await d.reference.delete().catchError((_) {});
                            },
                            leading: const Icon(Icons.forum_rounded, color: kGold),
                            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text((m['last'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kSub)),
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => Scaffold(
                                        appBar: AppBar(title: Text(title, style: const TextStyle(fontSize: 14))),
                                        body: _ChatRead(d.reference, id, names)))),
                          );
                        }),
                    ]);
                  },
                ),
        ),
      ]);
}

class _ChatRead extends StatelessWidget {
  final DocumentReference<Map<String, dynamic>> chat;
  final String id;
  final Map names;
  const _ChatRead(this.chat, this.id, this.names);
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: chat.collection('msgs').orderBy('at', descending: true).limit(500).snapshots(),
        builder: (_, s) {
          final docs = s.data?.docs ?? const [];
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          return ListView.builder(
            reverse: true,
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final m = docs[i].data();
              final from = (m['from'] ?? '').toString();
              final mine = from == id;
              Widget body = Text((m['text'] ?? '').toString(), style: const TextStyle(color: kText));
              if (m['type'] == 'image' && (m['img'] ?? '').toString().isNotEmpty) {
                try {
                  body = ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220, maxHeight: 320),
                    child: Image.memory(base64Decode(m['img'].toString()), fit: BoxFit.contain),
                  );
                } catch (_) {}
              }
              final at = m['at'];
              return GestureDetector(
                // owner: long-press a message = delete it (gone for both people)
                onLongPress: () => showDialog(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Delete this message?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c), child: const Text('No')),
                      TextButton(
                          onPressed: () {
                            Navigator.pop(c);
                            docs[i].reference.delete().catchError((_) {});
                          },
                          child: const Text('Delete')),
                    ],
                  ),
                ),
                child: Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: mine ? const Color(0x553B82F6) : kCard2,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('${names[from] ?? from} (ID $from)${at is Timestamp ? '  ·  ${at.toDate().toString().substring(0, 16)}' : ''}',
                        style: const TextStyle(color: kSub, fontSize: 11)),
                    const SizedBox(height: 3),
                    body,
                  ]),
                ),
              ),
              );
            },
          );
        },
      );
}
