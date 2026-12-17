import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'realistic_planet_widget.dart';
import 'star_treasure_profit_engine.dart';

class CenterWinnerPlanetReveal extends StatefulWidget {
  const CenterWinnerPlanetReveal({
    super.key, required this.planet, required this.multiplier,
    required this.wonCoins, required this.visible, required this.orbitOffset,
  });
  final TreasurePlanet planet;
  final int multiplier, wonCoins;
  final bool visible;
  final Offset orbitOffset;

  @override
  State<CenterWinnerPlanetReveal> createState() => _CenterWinnerPlanetRevealState();
}
class _CenterWinnerPlanetRevealState extends State<CenterWinnerPlanetReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 520));
  @override void didUpdateWidget(covariant CenterWinnerPlanetReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _a.forward(from: 0);
    if (!widget.visible && oldWidget.visible) _a.reverse();
  }
  @override void initState() { super.initState(); if (widget.visible) _a.value=1; }
  @override void dispose(){_a.dispose();super.dispose();}
  @override Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(animation:_a,builder:(context,child){
      final t=Curves.easeOutBack.transform(_a.value);
      return Opacity(opacity:_a.value.clamp(0.0,1.0),child:Transform.translate(
       offset:Offset.lerp(widget.orbitOffset,Offset.zero,t)!,
       child:Transform.scale(
        scale:.82+.38*t,child:Column(mainAxisSize:MainAxisSize.min,children:[
          Transform.rotate(angle:_a.value*math.pi*.18,child:Container(
            width:132,height:132,decoration:BoxDecoration(shape:BoxShape.circle,
              gradient:const SweepGradient(colors:[Color(0x00FFD76B),Color(0xFFFFD76B),Color(0xFFFF70C8),Color(0x00FFD76B)]),
              boxShadow:[BoxShadow(color:Color(widget.planet.color).withOpacity(.55),blurRadius:28,spreadRadius:7)]),
            padding:const EdgeInsets.all(12),child:Center(child:RealisticPlanetWidget(planet:widget.planet,size:104,selected:true,stake:0)))),
          const SizedBox(height:5),
          Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:5),
            decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFFFFD76B),Color(0xFFFF70C8)]),borderRadius:BorderRadius.circular(18)),
            child:Text('WIN ${widget.multiplier}x',style:const TextStyle(color:Color(0xFF241044),fontWeight:FontWeight.w900))),
          if(widget.wonCoins>0) Padding(padding:const EdgeInsets.only(top:4),child:Text('+ ${widget.wonCoins} Coins',style:const TextStyle(color:Color(0xFFFFE6A0),fontWeight:FontWeight.bold))),
        ]))));
    }));
}
