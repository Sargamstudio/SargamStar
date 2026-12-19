import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GiftAnimationAdminScreen extends StatefulWidget {
  const GiftAnimationAdminScreen({super.key});
  @override
  State<GiftAnimationAdminScreen> createState() => _GiftAnimationAdminScreenState();
}

class _GiftAnimationAdminScreenState extends State<GiftAnimationAdminScreen> {
  final _priceController = TextEditingController();
  List<Map<String, dynamic>> _gifts = [];
  String? _selectedCode;
  bool _loading = true, _savingPrice = false, _uploading = false;
  String? _message;

  SupabaseClient get _db => Supabase.instance.client;
  Map<String, dynamic>? get _selected {
    for (final gift in _gifts) {
      if (gift['gift_code'] == _selectedCode) return gift;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await _db.from('gifts')
          .select('gift_code,name,icon,coin_price,animation_video_url,is_active')
          .eq('is_active', true).order('sort_order');
      if (!mounted) return;
      setState(() {
        _gifts = rows.map((row) => Map<String, dynamic>.from(row)).toList();
        if (_selectedCode == null || !_gifts.any((g) => g['gift_code'] == _selectedCode)) {
          _selectedCode = _gifts.isEmpty ? null : _gifts.first['gift_code'] as String;
        }
        _syncPrice();
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _message = 'Gift list load nahi hui: $e'; });
    }
  }

  void _syncPrice() {
    _priceController.text = (_selected?['coin_price'] ?? '').toString();
  }

  Future<void> _savePrice() async {
    final gift = _selected;
    final price = int.tryParse(_priceController.text.trim());
    if (gift == null || price == null || price < 1 || price > 10000) {
      setState(() => _message = 'Price 1 se 10,000 coins ke beech rakhein.');
      return;
    }
    setState(() { _savingPrice = true; _message = null; });
    try {
      await _db.from('gifts').update({
        'coin_price': price,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('gift_code', _selectedCode!).select('gift_code').single();
      await _load();
      if (mounted) setState(() => _message = '$_selectedCode ki price $price coins save ho gayi. Gift send par bhi yahi price kategi.');
    } catch (e) {
      if (mounted) setState(() => _message = 'Price save nahi hui: $e');
    } finally {
      if (mounted) setState(() => _savingPrice = false);
    }
  }

  Future<void> _uploadVideo() async {
    final gift = _selected;
    if (gift == null || _uploading) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: const ['mp4'], withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) throw StateError('Video file read nahi ho saki. Dobara select karein.');
      if (file.size > 100 * 1024 * 1024) throw StateError('Video 100 MB se chhoti honi chahiye.');
      if (!file.name.toLowerCase().endsWith('.mp4')) throw StateError('Sirf MP4 video upload karein.');
      setState(() { _uploading = true; _message = 'Video upload ho raha hai…'; });
      final code = _selectedCode!;
      final path = '$code/${DateTime.now().microsecondsSinceEpoch}.mp4';
      await _db.storage.from('gift-animations').uploadBinary(
        path, bytes,
        fileOptions: const FileOptions(contentType: 'video/mp4', upsert: false),
      );
      final url = _db.storage.from('gift-animations').getPublicUrl(path);
      await _db.from('gifts').update({
        'animation_video_url': url,
        'animation_style': 'fullscreen',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('gift_code', code).select('gift_code').single();
      await _load();
      if (mounted) setState(() => _message = '$code ka video active ho gaya. Upload box ab agle gift ke liye ready hai; purane gift videos safe rahenge.');
    } catch (e) {
      if (mounted) setState(() => _message = 'Video upload nahi hua: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gift = _selected;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FA),
      appBar: AppBar(
        title: const Text('Developer • Gift Animations', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white, foregroundColor: const Color(0xFF25232B), elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF271A45), Color(0xFF56305E)]),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('HAR GIFT KI APNI VIDEO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                    SizedBox(height: 6),
                    Text('Ek video upload karein. Save hone ke baad upload section agle gift ke liye khali ho jayega. Pehle gift ka video replace ya delete nahi hoga.', style: TextStyle(color: Colors.white70, height: 1.4, fontSize: 12)),
                    SizedBox(height: 8),
                    Text('MP4 • 9:16 portrait recommended • Max 100 MB', style: TextStyle(color: Color(0xFFFFD98A), fontSize: 11, fontWeight: FontWeight.w800)),
                  ]),
                ),
                const SizedBox(height: 16),
                Card(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('1. Gift select karein', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _selectedCode,
                        isExpanded: true,
                        decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Gift'),
                        items: _gifts.map((g) => DropdownMenuItem<String>(
                          value: g['gift_code'] as String,
                          child: Text('${g['icon'] ?? '🎁'}  ${g['name']}'),
                        )).toList(),
                        onChanged: (value) => setState(() { _selectedCode = value; _syncPrice(); _message = null; }),
                      ),
                      const SizedBox(height: 18),
                      const Text('2. Gift ki coin price', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(), prefixIcon: Icon(Icons.monetization_on_rounded),
                          suffixText: 'Coins', helperText: 'Yahi amount user ke wallet se actual mein katega.',
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(width: double.infinity, child: FilledButton(
                        onPressed: _savingPrice ? null : _savePrice,
                        child: _savingPrice ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save Coin Price'),
                      )),
                      const Divider(height: 30),
                      const Text('3. Is Gift ka MP4 video upload karein', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 6),
                      Text(gift?['animation_video_url'] == null ? 'Abhi koi video upload nahi hai.' : 'Is gift ka video active hai. Naya upload sirf isi gift ko replace karega.', style: const TextStyle(color: Colors.black54, fontSize: 11)),
                      const SizedBox(height: 10),
                      SizedBox(width: double.infinity, child: OutlinedButton.icon(
                        onPressed: _uploading ? null : _uploadVideo,
                        icon: _uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.video_library_rounded),
                        label: Text(_uploading ? 'Uploading…' : 'Choose MP4 Video'),
                      )),
                    ]),
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFEFF8F2), borderRadius: BorderRadius.circular(12)), child: Text(_message!, style: const TextStyle(fontSize: 12))),
                ],
                const SizedBox(height: 12),
                const Text('Gift video status', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                const SizedBox(height: 8),
                ..._gifts.map((g) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: Text(g['icon']?.toString() ?? '🎁', style: const TextStyle(fontSize: 25)),
                  title: Text(g['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  subtitle: Text('${g['coin_price']} coins • ${g['animation_video_url'] == null ? 'Default animation' : 'MP4 active'}', style: const TextStyle(fontSize: 10, color: Colors.black54)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() { _selectedCode = g['gift_code'] as String; _syncPrice(); _message = null; }),
                )),
              ]),
            ),
    );
  }
}
