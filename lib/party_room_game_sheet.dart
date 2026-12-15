import 'package:flutter/material.dart';
import 'star_treasure_game_widget.dart';
Future<void> showPartyRoomGameSheet(BuildContext context,{required String roomId}) async {
 await showModalBottomSheet<void>(context:context,isScrollControlled:true,useSafeArea:true,backgroundColor:const Color(0xFF100827),builder:(ctx)=>SizedBox(height:MediaQuery.of(ctx).size.height*.65,child:Column(children:[
  Row(children:[const Expanded(child:Padding(padding:EdgeInsets.all(12),child:Text('STAR TREASURE',style:TextStyle(color:Color(0xFFFFD76B),fontWeight:FontWeight.w900)))),IconButton(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close,color:Colors.white))]),
  Expanded(child:StarTreasureGameWidget(roomId:roomId,compact:true)),
 ]))));
}
