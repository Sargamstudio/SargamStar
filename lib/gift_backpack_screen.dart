import 'package:flutter/material.dart';
import 'services/profile_service.dart';

class GiftBackpackScreen extends StatefulWidget {
  const GiftBackpackScreen({super.key});
  @override
  State<GiftBackpackScreen> createState() => _GiftBackpackScreenState();
}

class _GiftBackpackScreenState extends State<GiftBackpackScreen> {
  final _service = ProfileService();
  List<Map<String, dynamic>> _gifts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _service.loadGiftIncomeHistory();
      if (!mounted) return;
      setState(() { _gifts = rows; _loading = false; _error = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _gifts.fold<int>(0, (sum, row) => sum + ((row['diamonds_earned'] as num?)?.toInt() ?? 0));
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FA),
      appBar: AppBar(
        title: const Text('Gift Backpack', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF25232B),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_off_rounded, size: 42, color: Colors.black38),
                  const SizedBox(height: 10),
                  const Text('Could not load your gift history.'),
                  TextButton(onPressed: () { setState(() { _loading = true; _error = null; }); _load(); }, child: const Text('Try again')),
                ])))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF49327A), Color(0xFF236B91)]),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(children: [
                          const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 38),
                          const SizedBox(width: 14),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('GIFTS RECEIVED', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
                            Text('${_gifts.length}', style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)),
                          ])),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            const Text('DIAMONDS EARNED', style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w800)),
                            Text('$total', style: const TextStyle(color: Color(0xFFFFD76A), fontSize: 20, fontWeight: FontWeight.w900)),
                          ]),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      const Text('RECENT GIFTS', style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w900, letterSpacing: 1)),
                      const SizedBox(height: 8),
                      if (_gifts.isEmpty)
                        const Padding(padding: EdgeInsets.only(top: 42), child: Column(children: [
                          Icon(Icons.card_giftcard_outlined, size: 48, color: Colors.black26),
                          SizedBox(height: 10),
                          Text('No received gifts yet', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black54)),
                          SizedBox(height: 4),
                          Text('Gifts you receive in rooms and messages will appear here.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black45, fontSize: 12)),
                        ]))
                      else
                        ..._gifts.map((gift) {
                          final code = (gift['gift_code'] ?? 'gift').toString().replaceAll('_', ' ');
                          final date = DateTime.tryParse((gift['created_at'] ?? '').toString());
                          final earned = (gift['diamonds_earned'] as num?)?.toInt() ?? 0;
                          return Card(
                            color: Colors.white,
                            elevation: 0,
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                            child: ListTile(
                              leading: const CircleAvatar(backgroundColor: Color(0xFFF1EAFE), child: Icon(Icons.card_giftcard_rounded, color: Color(0xFF8059C7))),
                              title: Text(code.split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' '), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                              subtitle: Text(date == null ? 'Received gift' : date.toLocal().toString().substring(0, 16), style: const TextStyle(fontSize: 10, color: Colors.black45)),
                              trailing: Text('+$earned 💎', style: const TextStyle(color: Color(0xFF169EAD), fontWeight: FontWeight.w900, fontSize: 12)),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}
