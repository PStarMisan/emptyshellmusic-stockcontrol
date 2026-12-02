import 'package:flutter/material.dart';

/// Настоящий штрихкод EAN-13 (рисуется по цифрам), для коротких кодов — Code-образная «заглушка».
class BarcodeView extends StatelessWidget {
  const BarcodeView(this.code, {super.key, this.height = 64});
  final String code;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: height,
          width: 95 * 2.2,
          child: CustomPaint(painter: _Ean13Painter(code, Colors.black)),
        ),
        const SizedBox(height: 4),
        Text(code, style: const TextStyle(color: Colors.black, letterSpacing: 3, fontSize: 13, fontWeight: FontWeight.w500)),
      ]),
    );
  }
}

class _Ean13Painter extends CustomPainter {
  _Ean13Painter(this.code, this.color);
  final String code;
  final Color color;

  static const _l = ['0001101', '0011001', '0010011', '0111101', '0100011', '0110001', '0101111', '0111011', '0110111', '0001011'];
  static const _g = ['0100111', '0110011', '0011011', '0100001', '0011101', '0111001', '0000101', '0010001', '0001001', '0010111'];
  static const _r = ['1110010', '1100110', '1101100', '1000010', '1011100', '1001110', '1010000', '1000100', '1001000', '1110100'];
  static const _parity = ['LLLLLL', 'LLGLGG', 'LLGGLG', 'LLGGGL', 'LGLLGG', 'LGGLLG', 'LGGGLL', 'LGLGLG', 'LGLGGL', 'LGGLGL'];

  String? _bits() {
    if (!RegExp(r'^\d{13}$').hasMatch(code)) return null;
    final d = code.split('').map(int.parse).toList();
    final par = _parity[d[0]];
    final b = StringBuffer('101');
    for (var i = 1; i <= 6; i++) {
      b.write(par[i - 1] == 'L' ? _l[d[i]] : _g[d[i]]);
    }
    b.write('01010');
    for (var i = 7; i <= 12; i++) {
      b.write(_r[d[i]]);
    }
    b.write('101');
    return b.toString();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bits = _bits() ?? List.generate(95, (i) => (code.hashCode >> (i % 30)) & 1 == 1 ? '1' : '0').join();
    final w = size.width / bits.length;
    final p = Paint()..color = color;
    for (var i = 0; i < bits.length; i++) {
      if (bits[i] != '1') continue;
      final guard = i < 3 || (i >= 45 && i < 50) || i >= 92;
      canvas.drawRect(Rect.fromLTWH(i * w, 0, w + 0.3, guard ? size.height : size.height * 0.88), p);
    }
  }

  @override
  bool shouldRepaint(_Ean13Painter old) => old.code != code || old.color != color;
}
