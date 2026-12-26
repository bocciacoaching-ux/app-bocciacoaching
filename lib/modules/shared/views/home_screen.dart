import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/services/auth_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import 'package:boccia_coaching_app/core/theme/app_dimens.dart';

class HomeScreen extends StatelessWidget {
  final AuthService? authService;
  const HomeScreen({super.key, this.authService});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      appBar: AppBar(
        title: const Text('Boccia Coaching'),
        actions: [
          IconButton(tooltip: 'nav.cerrarSesion'.tr,
            icon: const Icon(Symbols.logout_rounded),
            onPressed: () async {
              await (authService ?? AuthService.instance)
                  .logout(navigate: false);
              // Avoid using the BuildContext across the async gap if the
              // widget was removed from the tree while signing out.
              if (!context.mounted) return;
              Navigator.of(context).pushReplacementNamed('/');
            },
          )
        ],
      ),
      body: Center(
        child: Text(
          'home.bienvenidoBocciaCoaching'.tr,
          style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
