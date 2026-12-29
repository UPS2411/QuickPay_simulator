import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../format.dart';
import '../widgets/common.dart';

enum _Filter { all, sent, received, failed }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _Filter _filter = _Filter.all;
  String _search = '';
  bool _loading = false;

  Future<void> _more() async {
    setState(() => _loading = true);
    try {
      await appState.loadMore();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            decoration: const InputDecoration(hintText: 'Search name or amount', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(spacing: 8, children: [
            for (final f in _Filter.values)
              ChoiceChip(
                label: Text(f.name[0].toUpperCase() + f.name.substring(1)),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ]),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: appState,
            builder: (context, _) {
              final me = appState.me;
              if (me == null) return Center(child: Text(appState.error ?? 'Loading…'));
              final list = appState.transactions.where((t) {
                final matchesFilter = switch (_filter) {
                  _Filter.all => true,
                  _Filter.sent => t.success && t.sentBy(me.id),
                  _Filter.received => t.success && !t.sentBy(me.id),
                  _Filter.failed => !t.success,
                };
                final text = '${t.otherName(me.id)} ${t.otherUsername(me.id)} ${t.amount}'.toLowerCase();
                return matchesFilter && text.contains(_search);
              }).toList();

              return RefreshIndicator(
                onRefresh: appState.refresh,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: list.length + 1,
                  itemBuilder: (context, i) {
                    if (i == list.length) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: appState.hasMore
                              ? TextButton(onPressed: _loading ? null : _more, child: const Text('Load older'))
                              : Text(list.isEmpty ? 'Nothing to show' : ''),
                        ),
                      );
                    }
                    final tx = list[i];
                    final newDay = i == 0 || dayLabel(list[i - 1].time) != dayLabel(tx.time);
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (newDay)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Text(dayLabel(tx.time), style: Theme.of(context).textTheme.labelLarge),
                        ),
                      TxTile(tx: tx, myId: me.id),
                    ]);
                  },
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
