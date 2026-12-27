import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class ProPaywallTab extends StatefulWidget {
  final AppController controller;
  const ProPaywallTab({super.key, required this.controller});

  @override
  State<ProPaywallTab> createState() => _ProPaywallTabState();
}

class _ProPaywallTabState extends State<ProPaywallTab> {
  String _selectedPlanId = 'pro_monthly';

  String _priceLabel(BillingPlan plan, bool usd) {
    if (usd) return '\$${plan.priceUsd.toStringAsFixed(2)}';
    return '₹${plan.priceInr}';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = context.palette;
    final plans = BillingPlan.defaults;
    final selectedPlan =
        plans.firstWhere((pl) => pl.id == _selectedPlanId, orElse: () => plans[1]);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'To-Do AI Pro',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: p.inkPrimary,
                        letterSpacing: -0.7,
                      ),
                    ),
                    Text(
                      'Google Play Billing · Pre-launch Sandbox Mode',
                      style: TextStyle(fontSize: 12.5, color: p.inkSecondary),
                    ),
                  ],
                ),
              ),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('INR')),
                  ButtonSegment(value: true, label: Text('USD')),
                ],
                selected: {c.showUsd},
                onSelectionChanged: (s) => c.setCurrencyUsd(s.first),
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (c.isPro)
            EditorialCard(
              color: p.lowSoft,
              child: Row(
                children: [
                  Icon(Icons.verified_rounded, color: p.low, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pro Active (${c.entitlements.planId})',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: p.inkPrimary,
                          ),
                        ),
                        Text(
                          'Status: ${c.entitlements.status} · Provider: ${c.entitlements.provider}',
                          style: TextStyle(fontSize: 12, color: p.inkSecondary),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: c.cancelSubscription,
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: p.danger),
                    ),
                  ),
                ],
              ),
            ),
          if (c.isPro) const SizedBox(height: 14),

          ...plans.map((plan) {
            final active = _selectedPlanId == plan.id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: EditorialCard(
                onTap: () => setState(() => _selectedPlanId = plan.id),
                color: active ? p.accentSoft : p.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Text(
                                plan.name,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: p.inkPrimary,
                                ),
                              ),
                              if (plan.badge != null) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: p.accent,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    plan.badge!,
                                    style: TextStyle(
                                      color: p.onAccent,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          _priceLabel(plan, c.showUsd),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: p.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      plan.tagline,
                      style: TextStyle(fontSize: 12.5, color: p.inkSecondary),
                    ),
                    if (plan.trialDays > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Includes ${plan.trialDays}-day free trial · UPI, Cards & Play Balance',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: p.low,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 8),

          FilledButton(
            onPressed: c.loading
                ? null
                : () async {
                    final ok = await c.purchasePlan(selectedPlan);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'Unlocked ${selectedPlan.name} (verified via backend billing ledger)!'
                              : (c.errorMessage ?? 'Purchase failed'),
                        ),
                      ),
                    );
                    c.clearError();
                  },
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: c.loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    selectedPlan.trialDays > 0
                        ? 'Start ${selectedPlan.trialDays}-Day Free Trial'
                        : 'Unlock ${selectedPlan.name} · ${_priceLabel(selectedPlan, c.showUsd)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Restore Purchases queries Google Play Billing Library when installed from Play Store.',
                    ),
                  ),
                );
              },
              child: Text('Restore Purchases',
                  style: TextStyle(color: p.inkSecondary)),
            ),
          ),
          const SizedBox(height: 12),

          EditorialCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Free vs Pro',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                const _CompareRow('Tasks & smart quick-add', 'Unlimited', 'Unlimited'),
                const _CompareRow('Custom lists', '4 lists', 'Unlimited'),
                const _CompareRow('Heatmap history', '4 weeks', '16+ weeks'),
                const _CompareRow('Monthly streak freezes', '1 / mo', '3 / mo'),
                const _CompareRow('Pro Sage editorial theme', '—', 'Included'),
                const _CompareRow('Backend RTDN sync', 'Basic', 'Priority'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  final String feature;
  final String free;
  final String pro;
  const _CompareRow(this.feature, this.free, this.pro);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(feature,
                style: TextStyle(fontSize: 12.5, color: p.inkPrimary)),
          ),
          Expanded(
            flex: 2,
            child: Text(free,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: p.inkTertiary)),
          ),
          Expanded(
            flex: 2,
            child: Text(pro,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.accent,
                )),
          ),
        ],
      ),
    );
  }
}
