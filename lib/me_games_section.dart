import 'package:flutter/material.dart';
import 'star_treasure_game_widget.dart';
class GamesCenterScreen extends StatelessWidget {
 const GamesCenterScreen({super.key});
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFF100827),
  appBar:AppBar(backgroundColor:const Color(0xFF100827),foregroundColor:Colors.white,title:const Text('Games Center')),
  body:ListView(padding:const EdgeInsets.all(16),children:[
   ListTile(leading:const Text('🪐',style:TextStyle(fontSize:32)),title:const Text('STAR TREASURE',style:TextStyle(color:Color(0xFFFFD76B),fontWeight:FontWeight.w900)),subtitle:const Text('8 ग्रहों वाला Gold Coin Game',style:TextStyle(color:Colors.white70)),tileColor:const Color(0xFF261154),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const StarTreasureGameScreen()))),
  ]),
 );
}
