import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminWithdrawScreen extends StatefulWidget {
  const AdminWithdrawScreen({super.key});
  @override
  State<AdminWithdrawScreen> createState() => _AdminWithdrawScreenState();
}

class _AdminWithdrawScreenState extends State<AdminWithdrawScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _requests = [];
  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final rows = await Supabase.instance.client.rpc('founder_pending_diamond_withdrawals');
      if (!mounted) return;
      setState(() { _requests = List<Map<String, dynamic>>.from(rows as List); _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _message(e.toString());
    }
  }
  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }
  Future<void> _process(Map<String,dynamic> row, {required bool paid}) async {
    final reference = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(paid ? 'Confirm payout sent' : 'Reject and refund diamonds'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        if (paid) TextField(controller: reference, decoration: const InputDecoration(labelText: 'UPI / bank UTR reference')),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'Admin note (optional)')),
        const SizedBox(height: 8),
        Text(paid ? 'Only mark paid after sending ₹${row['amount_rupees']} to ${row['upi_id']}.' : 'This will refund ${row['diamonds_spent']} diamonds to the user.'),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context,false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context,true), child: const Text('Confirm'))]));
    if (ok != true) return;
    if (paid && reference.text.trim().isEmpty) { _message('Enter payout reference.'); return; }
    try {
      final result = await Supabase.instance.client.rpc('founder_process_diamond_withdrawal', params: {
        'p_request_id': row['id'], 'p_action': paid ? 'paid' : 'reject',
        'p_payout_reference': reference.text.trim().isEmpty ? null : reference.text.trim(),
        'p_admin_note': note.text.trim().isEmpty ? null : note.text.trim(),
      });
      if (result != true) { _message('This request was already processed.'); }
      else { _message(paid ? 'Marked as paid.' : 'Rejected; diamonds refunded.'); }
      await _load();
    } catch (e) { _message(e.toString()); }
    finally { reference.dispose(); note.dispose(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Founder • Diamond Withdrawals'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    body: _loading ? const Center(child: CircularProgressIndicator()) :
      _requests.isEmpty ? const Center(child: Text('No pending withdrawal requests.')) :
      RefreshIndicator(onRefresh: _load, child: ListView.builder(
        padding: const EdgeInsets.all(12), itemCount: _requests.length,
        itemBuilder: (context,index) {
          final row = _requests[index];
          return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(
            padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('₹${row['amount_rupees']} payout', style: const TextStyle(fontSize: 20,fontWeight: FontWeight.bold)),
              Text('${row['display_name'] ?? row['username'] ?? 'Sargam user'} • ${row['user_id']}'),
              Text('${row['diamonds_spent']} diamonds'),
              const SizedBox(height: 8),
              Row(children: [Expanded(child: SelectableText('UPI: ${row['upi_id']}')),
                IconButton(tooltip:'Copy UPI ID', onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: row['upi_id'].toString()));
                  _message('UPI ID copied');
                }, icon: const Icon(Icons.copy))]),
              Text('Request: ${row['created_at']}'),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => _process(row,paid:false), child: const Text('Reject + refund'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: () => _process(row,paid:true), child: const Text('Mark paid'))),
              ]),
            ]),
          ));
        },
      )),
  );
}
