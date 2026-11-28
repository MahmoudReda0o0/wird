import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_guide/app/router/app_routes.dart';
import 'package:my_guide/core/theme/app_theme.dart';
import 'package:my_guide/features/adhan/cubit/adhan_cubit.dart';

/// Wraps a notification control. While «إشعارات التطبيق» is off in Settings,
/// the control is greyed out and can't be used, and [NotificationsOffNote]
/// shows under it (unless [showNote] is false, e.g. a small icon button in
/// a row that already has a note below).
class NotificationsLock extends StatelessWidget {
  const NotificationsLock({
    super.key,
    required this.child,
    this.showNote = true,
  });

  final Widget child;
  final bool showNote;

  // Greyscale (luminance weights) so the primary color goes grey too.
  static const _grey = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final on = context.select((AdhanCubit c) => c.state.appNotifications);
    if (on) return child;
    final locked = IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: 0.45,
          child: ColorFiltered(colorFilter: _grey, child: child),
        ),
      ),
    );
    if (!showNote) return locked;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [locked, const NotificationsOffNote()],
    );
  }
}

/// «الإشعارات مقفولة من الإعدادات ›»: taps open Settings.
class NotificationsOffNote extends StatelessWidget {
  const NotificationsOffNote({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.wird;
    return Semantics(
      button: true,
      label: 'الإشعارات مقفولة من الإعدادات، افتح الإعدادات',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoutes.settings),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_off_rounded,
                  size: 18,
                  color: c.warning,
                ),
                const SizedBox(width: AppSpace.s2),
                Expanded(
                  child: Text(
                    'الإشعارات مقفولة من الإعدادات',
                    style: AppText.caption.copyWith(color: c.warning),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: c.warning,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
