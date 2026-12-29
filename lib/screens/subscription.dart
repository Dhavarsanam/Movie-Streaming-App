import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';

/// Switches plans. The limits are real; billing is not connected, and the
/// screen says so. A payment gateway belongs in [_choose].
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  Plan? choice;

  void _choose(AppState state, Plan plan) {
    state.update(() {
      state.plan = plan;
      if (state.quality.height > plan.maxHeight) state.quality = Quality.auto;
    });
    toast(context, 'You are on the ${plan.label} plan');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final selected = choice ?? (state.plan == Plan.free ? Plan.premium : state.plan);
    final current = selected == state.plan;
    return Scaffold(
      body: Aurora(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(alignment: Alignment.centerLeft, child: RoundBackButton()),
                const Icon(Icons.workspace_premium_rounded, size: 64, color: AppColors.gold),
                const SizedBox(height: 12),
                const Text('Choose your plan',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                const SizedBox(height: 24),
                for (final plan in Plan.values)
                  Reveal(
                    order: plan.index,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Pressable(
                        onTap: () => setState(() => choice = plan),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            color: context.fade(.04),
                            border: Border.all(
                              width: 2,
                              color: selected == plan ? AppColors.primary : context.fade(.12),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      plan == state.plan
                                          ? '${plan.label} (current)'
                                          : plan.label,
                                      style: const TextStyle(
                                          fontSize: 18, fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(plan.perks,
                                        style: TextStyle(fontSize: 12, color: context.muted)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text('${plan.price}/mo',
                                  style: const TextStyle(fontWeight: FontWeight.w900)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Text(
                  'Billing is not connected yet. Switching plans works, and nothing is charged.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
                const SizedBox(height: 16),
                GradientButton(
                  label: current
                      ? 'Keep ${selected.label}'
                      : selected == Plan.free
                          ? 'Cancel plan'
                          : 'Switch to ${selected.label}',
                  onTap: () =>
                      current ? Navigator.pop(context) : _choose(state, selected),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
