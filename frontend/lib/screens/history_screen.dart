import 'package:flutter/material.dart';

import '../api.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final Future<List<dynamic>> _transactions = Api.transactions();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: FutureBuilder<List<dynamic>>(
        future: _transactions,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final list = snapshot.data!;
          if (list.isEmpty) return const Center(child: Text('No transactions yet'));

          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (context, index) {
              final tx = list[index] as Map<String, dynamic>;
              final sent = tx['direction'] == 'SENT';
              final other = sent ? tx['receiver_username'] : tx['sender_username'];
              return ListTile(
                leading: Icon(sent ? Icons.arrow_upward : Icons.arrow_downward),
                title: Text('${sent ? 'To' : 'From'} @$other'),
                subtitle: Text('${tx['payment_method']} • ${tx['status']} • ${tx['created_at']} UTC'),
                trailing: Text('${sent ? '-' : '+'}₹${tx['amount']}'),
              );
            },
          );
        },
      ),
    );
  }
}
