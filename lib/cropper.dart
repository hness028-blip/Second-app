// Simple crop screen (no extra package): pinch / drag the picture inside the frame, then Done.
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Opens the crop screen; returns the cropped picture (PNG) or null if cancelled.
Future<Uint8List?> cropPicture(BuildContext context, Uint8List bytes, {double aspect = 1, int outWidth = 480, bool circle = false}) =>
    Navigator.push<Uint8List>(
        context, MaterialPageRoute(builder: (_) => _CropPage(bytes: bytes, aspect: aspect, outWidth: outWidth, circle: circle)));

class _CropPage extends StatefulWidget {
  final Uint8List bytes;
  final double aspect;
  final int outWidth;
  final bool circle;
  const _CropPage({required this.bytes, required this.aspect, required this.outWidth, required this.circle});
  @override
  State<_CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<_CropPage> {
  final key = GlobalKey();
  bool busy = false;

  Future<void> _done() async {
    setState(() => busy = true);
    try {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: widget.outWidth / b.size.width);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      Navigator.pop(context, data?.buffer.asUint8List());
    } catch (_) {
      if (mounted) Navigator.pop(context, widget.bytes);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: const Text('Crop'),
          actions: [
            TextButton(
              onPressed: busy ? null : _done,
              child: const Text('Done', style: TextStyle(color: Color(0xFFF5C04A), fontWeight: FontWeight.w900, fontSize: 17)),
            ),
          ],
        ),
        body: Column(children: [
          const Padding(
            padding: EdgeInsets.all(10),
            child: Text('Pinch to zoom, drag to move', style: TextStyle(color: Colors.white60)),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: widget.aspect,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFF5C04A), width: 2),
                    shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
                  ),
                  child: RepaintBoundary(
                    key: key,
                    child: ClipRect(
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 6,
                        boundaryMargin: const EdgeInsets.all(200),
                        child: SizedBox.expand(child: Image.memory(widget.bytes, fit: BoxFit.cover)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 30),
        ]),
      );
}
