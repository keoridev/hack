import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/presentation/widgets/pay_card.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final w = store.user;
    if (w == null) return const Scaffold(body: SizedBox.shrink());

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            PageTitle(store.t('prof.title')),
            const SizedBox(height: 16),
            Panel(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: c.accent,
                    child: Text(
                      w.initials,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          w.fullName,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w500,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${store.t('prof.tab')} ${w.tabNo}',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            color: c.textSecondary,
                          ),
                        ),
                        if (w.formattedPhone.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              w.formattedPhone,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        Text(
                          '${w.position} · ${w.department}',
                          style: TextStyle(fontSize: 16, color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            PayCard(worker: w),
            const SizedBox(height: 20),
            _ChoiceBlock<String>(
              title: store.t('prof.lang'),
              value: store.lang,
              options: const [
                ('ru', 'Русский'),
                ('ky', 'Кыргызча'),
                ('en', 'English'),
              ],
              onChanged: store.setLang,
            ),
            const SizedBox(height: 16),
            _ChoiceBlock<double>(
              title: store.t('prof.text'),
              value: store.textScale,
              options: [
                (1.0, store.t('prof.text.normal')),
                (1.15, store.t('prof.text.large')),
                (1.3, store.t('prof.text.xl')),
              ],
              onChanged: store.setTextScale,
            ),
            const SizedBox(height: 16),
            _ChoiceBlock<ThemePref>(
              title: store.t('prof.theme'),
              hint: store.t('prof.themeHint'),
              value: store.themePref,
              options: [
                (ThemePref.auto, store.t('prof.theme.auto')),
                (ThemePref.light, store.t('prof.theme.light')),
                (ThemePref.dark, store.t('prof.theme.dark')),
              ],
              onChanged: store.setTheme,
            ),
            const SizedBox(height: 20),
            Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.support_agent_outlined,
                    size: 28,
                    color: c.accent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.t('prof.help'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          store.t('prof.helpText'),
                          style: TextStyle(
                            fontSize: 16,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            BigButton(
              label: store.t('prof.logout'),
              icon: Icons.logout_outlined,
              kind: BigButtonKind.danger,
              onPressed: () {
                ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
                store.logout();
              },
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.wifi_outlined, size: 18, color: c.success),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    store.t('prof.server'),
                    style: TextStyle(fontSize: 14, color: c.textMuted),
                  ),
                ),
              ],
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceBlock<T> extends StatelessWidget {
  const _ChoiceBlock({
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
  });

  final String title;
  final String? hint;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Caption(title),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              for (final (v, label) in options)
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(v),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 52,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: v == value ? c.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                        border: v == value
                            ? Border.all(color: c.borderStrong)
                            : null,
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: v == value ? c.textPrimary : c.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (hint != null) ...[
          const SizedBox(height: 8),
          Text(hint!, style: TextStyle(fontSize: 14, color: c.textMuted)),
        ],
      ],
    );
  }
}
