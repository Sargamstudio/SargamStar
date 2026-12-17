import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DiamondWithdrawScreen extends StatefulWidget {
  const DiamondWithdrawScreen({super.key});
  @override
  State<DiamondWithdrawScreen> createState() => _DiamondWithdrawScreenState();
}

class _DiamondWithdrawScreenState extends State<DiamondWithdrawScreen> {
  final _upi = TextEditingController();
  final _diamonds = TextEditingController(text: '10000');
  bool _loading = true, _submitting = false;
  int _balance = 0;
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _upi.dispose(); _diamonds.dispose(); super.dispose(); }

  Future<void> _load() async {
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid == null) throw StateError('Please sign in first.');
      final wallet = await client.from('singer_gift_wallets')
          .select('diamond_balance').eq('user_id', uid).maybeSingle();
      final rows = await client.from('diamond_withdrawal_requests')
          .select('id,diamonds_spent,amount_rupees,upi_id,status,created_at,payout_reference,admin_note')
          .eq('user_id', uid).order('created_at', ascending: false).limit(30);
      if (!mounted) return;
      setState(() {
        _balance = (wallet?['diamond_balance'] as num?)?.toInt() ?? 0;
        _history = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _message(e.toString());
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _submit() async {
    final diamonds = int.tryParse(_diamonds.text.trim()) ?? 0;
    final upi = _upi.text.trim();
    if (diamonds < 10000 || diamonds % 10000 != 0) {
      _message('Minimum 10,000 diamonds; use steps of 10,000.'); return;
    }
    if (diamonds > _balance) { _message('Insufficient diamond balance.'); return; }
    if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{1,80}@[a-zA-Z][a-zA-Z0-9.-]{1,30}$').hasMatch(upi)) {
      _message('Enter a valid UPI ID.'); return;
    }
    final confirmed = await showDialog<bool>(context: context, builder: (context) =>
      AlertDialog(title: const Text('Confirm withdrawal'),
        content: Text('Redeem $diamonds diamonds for ₹${diamonds ~/ 10}?\nUPI: $upi\n\nDiamonds will be reserved until the founder approves or rejects the request.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm'))]));
    if (confirmed != true) return;
    setState(() => _submitting = true);
    try {
      await Supabase.instance.client.rpc('create_diamond_withdrawal',
        params: {'p_diamonds': diamonds, 'p_upi_id': upi});
      _diamonds.text = '10000';
      await _load();
      _message('Withdrawal request submitted. It is pending founder approval.');
    } catch (e) { _message(e.toString()); }
    finally { if (mounted) setState(() => _submitting = false); }
  }

  @override
  Widget build(BuildContext context) {
    final diamonds = int.tryParse(_diamonds.text) ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Diamond Withdrawal')),
      body: _loading ? const Center(child: CircularProgressIndicator()) :
        RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Available diamonds', style: TextStyle(color: Colors.black54)),
            Text('$_balance', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('10,000 diamonds = ₹1,000 • Minimum withdrawal ₹1,000'),
          ]))),
          const SizedBox(height: 16),
          TextField(controller: _diamonds, keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Diamonds to withdraw', border: OutlineInputBorder()),
            onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          Text('Estimated payout: ₹${diamonds ~/ 10}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(controller: _upi, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'UPI ID (example@bank)', border: OutlineInputBorder())),
          const SizedBox(height: 16),
          FilledButton(onPressed: _submitting ? null : _submit,
            child: _submitting ? const CircularProgressIndicator() : const Text('Submit withdrawal request')),
          const SizedBox(height: 24),
          const Text('Withdrawal history', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_history.isEmpty) const Text('No withdrawal requests yet.'),
          ..._history.map((row) => Card(child: ListTile(
            title: Text('₹${row['amount_rupees']} • ${row['diamonds_spent']} diamonds'),
            subtitle: Text('${row['upi_id']}\n${row['created_at']}'),
            isThreeLine: true,
            trailing: Text(row['status'].toString().toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.bold, color: row['status']=='paid' ? Colors.green : row['status']=='rejected' ? Colors.red : Colors.orange)),
          ))),
        ])),
    );
  }
}
