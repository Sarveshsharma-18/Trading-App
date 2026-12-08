import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../data/market/feed_settings.dart';
import '../../data/market/market_feed.dart';
import '../../data/storage/portfolio_repository.dart';
import '../../domain/portfolio_controller.dart';
import '../../domain/theme_controller.dart';

/// Appearance and debug controls for the mock feed.
///
/// The tick rate is adjustable at runtime so the "does it survive load"
/// requirement can be demonstrated live: pick 20/sec per symbol (200/sec
/// overall) and scroll any screen.
class FeedSettingsScreen extends StatelessWidget {
  const FeedSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const FeedSettingsScreen());

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings = context.watch<FeedSettings>();
    final symbolCount = context.read<MarketFeed>().universe.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'System follows the device setting.',
            style: TextStyle(color: colors.muted, fontSize: 14),
          ),
          const SizedBox(height: 12),
          const _AppearancePicker(),
          const Divider(height: 32),
          Text('Tick rate', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '${settings.ticksPerSecondPerSymbol.toStringAsFixed(1)} ticks/sec per stock '
            '· ${settings.totalTicksPerSecond(symbolCount).toStringAsFixed(0)} ticks/sec overall',
            style: TextStyle(color: colors.muted, fontFeatures: AppTheme.tabular),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final rate in FeedSettings.kRatePresets)
                ChoiceChip(
                  label: Text(
                    rate == FeedSettings.kRatePresets.last
                        ? '${rate.toStringAsFixed(0)}/s · stress'
                        : '${rate == rate.roundToDouble() ? rate.toStringAsFixed(0) : rate}/s',
                  ),
                  selected: settings.ticksPerSecondPerSymbol == rate,
                  onSelected: (_) => settings.ticksPerSecondPerSymbol = rate,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Ticks are generated on a fixed 50 ms cycle and delivered once per '
            'frame, so raising the rate adds no extra UI work.',
            style: TextStyle(color: colors.subtle, fontSize: 14),
          ),
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pause feed'),
            subtitle: const Text('Freeze prices to inspect a value'),
            value: settings.paused,
            onChanged: (value) => settings.paused = value,
          ),
          const Divider(height: 32),
          Text('Account', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _confirmReset(context),
            icon: const Icon(Icons.restart_alt),
            label: Text(
              'Reset wallet to '
              '${formatInr(PortfolioRepository.openingBalance, decimals: 0)}, '
              'clear holdings & orders',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final portfolio = context.read<PortfolioController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset account?'),
        content: const Text('This clears all holdings and order history.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
        ],
      ),
    );
    if (confirmed ?? false) portfolio.resetAccount();
  }
}

/// System / Light / Dark, persisted the moment it changes.
class _AppearancePicker extends StatelessWidget {
  const _AppearancePicker();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    return SegmentedButton<ThemeMode>(
      segments: [
        for (final mode in ThemeMode.values)
          ButtonSegment(
            value: mode,
            icon: Icon(ThemeController.iconOf(mode), size: 18),
            label: Text(ThemeController.labelOf(mode)),
          ),
      ],
      selected: {controller.mode},
      showSelectedIcon: false,
      onSelectionChanged: (selection) => controller.mode = selection.first,
    );
  }
}
