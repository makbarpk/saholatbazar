import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import 'login_screen.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> _refreshAccount(BuildContext context) async {
  try {
    await context.read<AppState>().refreshAccount();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account and wallet updated from website.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not refresh account: $e')),
      );
    }
  }
}

Future<void> _contactSupport(BuildContext context) async {
  final uri = Uri.https('wa.me', '/923032277707', {
    'text': 'Assalam-o-Alaikum, I need help with Saholat Bazar Reseller App.',
  });
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('WhatsApp could not be opened. Please try again.')),
    );
  }
}

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Account'),
      actions: [
        if (context.watch<AppState>().isLoggedIn)
          IconButton(
            tooltip: 'Refresh account from website',
            onPressed: context.watch<AppState>().syncingAccount
                ? null
                : () => _refreshAccount(context),
            icon: context.watch<AppState>().syncingAccount
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
      ],
    ),
    body: Consumer<AppState>(builder: (context, state, _) {
      if (!state.isLoggedIn) {
        return Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircleAvatar(radius: 38, child: Icon(Icons.person_outline, size: 40)),
            const SizedBox(height: 16),
            const Text('Browsing as Guest', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('You can browse products without an account. Login is required only when you proceed to checkout.', textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
              icon: const Icon(Icons.login),
              label: const Text('LOGIN'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _contactSupport(context),
              icon: const Icon(Icons.support_agent),
              label: const Text('CONTACT SUPPORT'),
            ),
          ]),
        ));
      }
      final u = state.user ?? {};
      final name = u['display_name']?.toString() ?? u['name']?.toString() ?? 'Reseller';
      final email = u['email']?.toString() ?? '';
      return ListView(padding: const EdgeInsets.all(16), children: [
        CircleAvatar(radius: 38, backgroundColor: const Color(0xFF6D1735).withValues(alpha: .1), child: const Icon(Icons.person, color: Color(0xFF6D1735), size: 40)),
        const SizedBox(height: 14),
        Center(child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        Center(child: Text(email, style: const TextStyle(color: Colors.black54))),
        const SizedBox(height: 24),
        const ListTile(leading: Icon(Icons.verified_user_outlined), title: Text('Reseller workspace'), subtitle: Text('Your existing website account permissions apply.')),
        if (state.accountSyncError != null)
          ListTile(
            leading: const Icon(Icons.sync_problem, color: Colors.orange),
            title: const Text('Website sync needs attention'),
            subtitle: Text(state.accountSyncError!),
          ),
        ListTile(
          leading: const Icon(Icons.support_agent, color: Color(0xFF6D1735)),
          title: const Text('Contact Saholat Bazar Support'),
          subtitle: const Text('Get help on WhatsApp'),
          trailing: const Icon(Icons.open_in_new),
          onTap: () => _contactSupport(context),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => showDialog<void>(context: context, builder: (_) => AlertDialog(
            title: const Text('Log out?'),
            content: const Text('You will need your website account credentials to log in again.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              FilledButton(onPressed: () async { Navigator.pop(context); await state.logout(); }, child: const Text('Log out')),
            ],
          )),
          icon: const Icon(Icons.logout), label: const Text('LOG OUT'),
        ),
      ]);
    }),
  );
}