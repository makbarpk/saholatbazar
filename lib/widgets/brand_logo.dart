import 'package:flutter/material.dart';
import '../main.dart';

class BrandLogo extends StatelessWidget {
  final double size;
  final bool showName;
  const BrandLogo({super.key, this.size = 48, this.showName = false});

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: brandMaroon,
        borderRadius: BorderRadius.circular(size * .25),
        boxShadow: const [BoxShadow(color: Color(0x1F6D1735), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Text('SB', style: TextStyle(color: Colors.white, fontSize: size * .34, fontWeight: FontWeight.w900, letterSpacing: -1.2)),
    );
    if (!showName) return mark;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      mark,
      const SizedBox(width: 10),
      const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('SAHOLAT BAZAR', style: TextStyle(color: brandMaroon, fontWeight: FontWeight.w900, letterSpacing: .6, fontSize: 15)),
        Text('Reseller workspace', style: TextStyle(color: Colors.black54, fontSize: 11)),
      ]),
    ]);
  }
}
