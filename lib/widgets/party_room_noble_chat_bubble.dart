import 'package:flutter/material.dart';
import 'noble_enhanced_name_widget.dart';
import 'noble_animated_avatar_frame.dart';

class PartyRoomNobleChatBubble extends StatelessWidget{
 const PartyRoomNobleChatBubble({super.key,required this.name,required this.message,required this.tier});
 final String name,message,tier;
 @override Widget build(BuildContext context){final c=royalNobleColors[tier];if(c==null)return Text('$name: $message',style:const TextStyle(color:Colors.white,fontSize:12));
 return Container(margin:const EdgeInsets.symmetric(vertical:3),padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),decoration:BoxDecoration(color:const Color(0xCC171321),borderRadius:BorderRadius.circular(11),border:Border.all(color:c.first.withOpacity(.65)),boxShadow:[BoxShadow(color:c.first.withOpacity(.15),blurRadius:8)]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  NobleEnhancedNameWidget(name:name,tier:tier,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w900)),
  const SizedBox(height:2),Text(message,style:const TextStyle(color:Colors.white,fontSize:12)),
 ]));}
}
