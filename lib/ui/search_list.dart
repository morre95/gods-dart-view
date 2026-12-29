import 'package:material_ui/material_ui.dart';

import 'events.dart';

typedef SearchItem = ({
  String id,
  String title,
  String subtitle,
  String search,
  Widget leading,
});

/// Closes with the ID of the chosen item.
class SearchList extends StatefulWidget {
  const SearchList({
    required this.items,
    required this.status,
    required this.hint,
    required this.empty,
    super.key,
  });

  final List<SearchItem> items;
  final String status;
  final String hint;
  final String empty;

  @override
  State<SearchList> createState() => _SearchListState();
}

class _SearchListState extends State<SearchList> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final results = widget.items
        .where((e) => e.search.toLowerCase().contains(query))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.9,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.status,
                      style: const TextStyle(
                        color: mint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close list',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                onChanged: (v) =>
                    setState(() => query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? Center(child: Text(widget.empty))
                  : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final item = results[i];
                        return ListTile(
                          leading: item.leading,
                          title: Text(item.title),
                          subtitle: Text(item.subtitle),
                          onTap: () => Navigator.pop(context, item.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
