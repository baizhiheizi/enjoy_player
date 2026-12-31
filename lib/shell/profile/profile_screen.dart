/// View and edit the signed-in Enjoy profile.
library;

import 'package:enjoy_player/shell/profile/profile_content.dart';
import 'package:material_ui/material_ui.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProfileContent();
  }
}
