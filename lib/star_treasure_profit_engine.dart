import 'package:supabase_flutter/supabase_flutter.dart';

class TreasurePlanet {
  const TreasurePlanet(this.id,this.name,this.multiplier,this.emoji,this.color);
  final String id,name,emoji; final int multiplier,color;
  static const all=<TreasurePlanet>[
    TreasurePlanet('small_blue','Blue',5,'🔵',0xFF45A8FF),TreasurePlanet('small_green','Green',5,'🟢',0xFF4BE09B),
    TreasurePlanet('small_orange','Orange',5,'🟠',0xFFFFA34B),TreasurePlanet('small_purple','Purple',5,'🟣',0xFFB27BFF),
    TreasurePlanet('yellow','Yellow',10,'🟡',0xFFFFD84D),TreasurePlanet('light_green','Lime',15,'🌕',0xFFB7F36B),
    TreasurePlanet('cyan','Cyan',25,'🔵',0xFF43E4E8),TreasurePlanet('pink','Pink Jackpot',50,'💗',0xFFFF70C8),
  ];
  static TreasurePlanet byId(String id)=>all.firstWhere((p)=>p.id==id,orElse:()=>all.first);
}

/// Client-side display rules only. Supabase RPC is authoritative for bets and payouts.
class StarTreasureProfitEngine {
  static const chips=<int>[1,5,10,50,100];
  static int payout(int stake,String planet)=>stake*TreasurePlanet.byId(planet).multiplier;
  static const winOdds=<String,double>{'small_blue':.16,'small_green':.16,'small_orange':.16,'small_purple':.16,'yellow':.08,'light_green':.0533333333,'cyan':.032,'pink':.016};
  static const noWinOdds=.1786666667;
}

class StarTreasureService {
  StarTreasureService(this.client); final SupabaseClient client;
  Future<Map<String,dynamic>> getRound() async {final rows=await client.rpc('star_treasure_get_round') as List;if(rows.isEmpty)throw Exception('राउंड शुरू नहीं हो पाया।');return Map<String,dynamic>.from(rows.first as Map);}
  Future<int> loadBalance() async {final uid=client.auth.currentUser?.id;if(uid==null)throw Exception('पहले लॉगिन करें।');final row=await client.from('wallets').select('coin_balance').eq('user_id',uid).maybeSingle();return (row?['coin_balance'] as num?)?.toInt()??0;}
  Future<int> placeBet(String planet,int coins,String? roomId) async {final rows=await client.rpc('star_treasure_place_bet',params:{'p_planet':planet,'p_coins':coins,'p_room_id':roomId}) as List;if(rows.isEmpty)throw Exception('बेट स्वीकार नहीं हुआ।');return (rows.first['coin_balance'] as num).toInt();}
  Future<Map<String,dynamic>> settle(String roundId) async {final value=await client.rpc('star_treasure_settle_round',params:{'p_round_id':roundId});return Map<String,dynamic>.from(value as Map);}
  Future<int> clearBets(String roundId) async => (await client.rpc('star_treasure_clear_bets',params:{'p_round_id':roundId}) as num).toInt();
}
