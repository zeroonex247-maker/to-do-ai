import 'package:material_ui/material_ui.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class AccountTab extends StatelessWidget {
  final AppController controller;
  const AccountTab({super.key, required this.controller});

  void _showExportDialog(BuildContext context) {
    final json = controller.exportJsonSnapshot();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Portable JSON Backup'),
        content: SizedBox(
          width: double.maxFinite,
          height: 260,
          child: SingleChildScrollView(
            child: SelectableText(
              json,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showEditApiUrlDialog(BuildContext context) {
    final ctrl = TextEditingController(text: controller.api.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backend API Endpoint'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://api.yourdomain.com',
            helperText: 'Use http://10.0.2.2:4000 for emulator or LAN IP for phone.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final next = ctrl.text.trim();
              if (next.startsWith('http://') || next.startsWith('https://')) {
                controller.setApiBaseUrl(next);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account?'),
        content: const Text(
          'This permanently deletes your profile, tasks, habits, and consistency history. This satisfies Google Play account deletion requirements.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.danger,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await controller.deleteAccount();
            },
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = context.palette;
    final u = c.user;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Text(
            'Account',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: p.inkPrimary,
              letterSpacing: -0.7,
            ),
          ),
          const SizedBox(height: 14),

          EditorialCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: p.accent,
                  child: Text(
                    (u?.displayName ?? 'U').substring(0, 1).toUpperCase(),
                    style: TextStyle(
                      color: p.onAccent,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u?.displayName ?? 'User',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: p.inkPrimary,
                        ),
                      ),
                      Text(
                        '${u?.email ?? ''} · ${c.isPro ? 'Pro' : 'Free'}',
                        style: TextStyle(fontSize: 12.5, color: p.inkSecondary),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: c.syncing ? null : c.syncNow,
                  child: c.syncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Sync'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          EditorialCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Appearance',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Change your theme preference anytime.',
                  style: TextStyle(
                    fontSize: 12,
                    color: p.inkSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    _ThemeChip(
                      label: 'Paper Light',
                      selected: c.themeKey == 'light',
                      onTap: () => c.setTheme('light'),
                    ),
                    _ThemeChip(
                      label: 'Espresso Dark',
                      selected: c.themeKey == 'dark',
                      onTap: () => c.setTheme('dark'),
                    ),
                    _ThemeChip(
                      label: c.isPro ? 'Pro Sage' : 'Pro Sage 🔒',
                      selected: c.themeKey == 'sage',
                      onTap: () async {
                        final ok = await c.setTheme('sage');
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(c.errorMessage ?? 'Pro required'),
                              action: SnackBarAction(
                                label: 'Upgrade',
                                onPressed: () => c.setTab(3),
                              ),
                            ),
                          );
                          c.clearError();
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          EditorialCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Daily Consistency Goal',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.inkPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${u?.dailyGoal ?? 3} / day',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.accent,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: 1,
                  max: 10,
                  divisions: 9,
                  value: (u?.dailyGoal ?? 3).toDouble(),
                  activeColor: p.accent,
                  onChanged: (v) => c.setDailyGoal(v.round()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          EditorialCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_done_outlined),
                  title: const Text('Backend API Endpoint'),
                  subtitle: Text(
                    '${c.api.baseUrl}\nLast sync: ${c.lastSyncedAt ?? 'Never'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.edit_outlined, size: 18),
                  onTap: () => _showEditApiUrlDialog(context),
                ),
                Divider(height: 1, color: p.borderSubtle),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Export JSON Backup'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showExportDialog(context),
                ),
                Divider(height: 1, color: p.borderSubtle),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Sign Out'),
                  onTap: c.logout,
                ),
                Divider(height: 1, color: p.borderSubtle),
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: p.danger),
                  title: Text(
                    'Delete Account',
                    style: TextStyle(color: p.danger),
                  ),
                  onTap: () => _confirmDeleteAccount(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: p.accent,
      showCheckmark: false,
      labelStyle: TextStyle(
        color: selected ? p.onAccent : p.inkPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 12.5,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
