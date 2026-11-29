import 'package:material_ui/material_ui.dart';

import '../core/theme/omniplay_theme.dart';
import '../features/auth/presentation/auth_gate.dart';
import 'app_dependencies.dart';

class OmniPlayApp extends StatefulWidget {
  const OmniPlayApp({super.key, required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<OmniPlayApp> createState() => _OmniPlayAppState();
}

class _OmniPlayAppState extends State<OmniPlayApp> {
  @override
  void dispose() {
    widget.dependencies.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'OmniPlay',
    debugShowCheckedModeBanner: false,
    theme: OmniPlayTheme.light(),
    home: AuthGate(dependencies: widget.dependencies),
  );
}
