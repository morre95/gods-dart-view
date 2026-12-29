import 'package:material_ui/material_ui.dart';

void main() => runApp(const MainApp());

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gods Dart View',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF72E0CE),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF060F19),
      ),
      home: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: Semantics(label: 'Earth globe', container: true)),
              const ListTile(title: Text('Earthquakes')),
            ],
          ),
        ),
      ),
    );
  }
}
