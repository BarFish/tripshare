import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme.dart';

/// One tab in the dark pill: its name and how to draw its icon
/// (open or not; e.g. a filled icon when open, or the user's avatar).
class FloatingNavItem {
  final String label;
  final Widget Function(bool selected) icon;

  const FloatingNavItem(this.label, this.icon);
}

/// The floating bar at the bottom (example.png): a dark navy pill with the
/// tabs, and a separate round blue + for Create. The open tab becomes a
/// white pill with its name.
class FloatingNavBar extends StatelessWidget {
  final List<FloatingNavItem> items;

  /// The open tab's index in [items]; null when Create is open.
  final int? selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onCreate;

  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onCreate,
  });

  static const height = 64.0;

  @override
  Widget build(BuildContext context) {
    // SafeArea keeps it above Android's gesture bar.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Row(
              children: [
                Expanded(child: _pill()),
                const SizedBox(width: 10),
                _CreateButton(onPressed: onCreate, open: selected == null),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill() {
    return Container(
      height: height,
      padding: const EdgeInsets.all(6),
      decoration: const ShapeDecoration(
        color: AppColors.navy,
        shape: StadiumBorder(),
        shadows: [_shadow],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (var i = 0; i < items.length; i++)
            // The open tab takes the free space (room for its name);
            // the others are round buttons of a fixed size.
            if (i == selected)
              Expanded(
                child: _Tab(items[i], selected: true, onTap: () => onSelect(i)),
              )
            else
              SizedBox(
                width: 48,
                child: _Tab(
                  items[i],
                  selected: false,
                  onTap: () => onSelect(i),
                ),
              ),
        ],
      ),
    );
  }
}

const _shadow = BoxShadow(
  color: Color(0x400B1220), // navy at 25%
  blurRadius: 20,
  offset: Offset(0, 8),
);

class _Tab extends StatelessWidget {
  final FloatingNavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _Tab(this.item, {required this.selected, required this.onTap});

  /// Below this width the open tab has no room for its name.
  static const _minForLabel = 80.0;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.ink
        : Colors.white.withValues(alpha: 0.75);

    return Tooltip(
      message: item.label,
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? Colors.white : Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias, // the tap ripple stays in the pill
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 52,
              // How wide this tab really is decides if its name fits:
              // on a very narrow phone the open tab shows only its icon.
              child: LayoutBuilder(
                builder: (context, size) {
                  final showLabel = selected && size.maxWidth >= _minForLabel;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconTheme(
                        data: IconThemeData(color: color, size: 22),
                        child: item.icon(selected),
                      ),
                      if (showLabel) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The round blue + next to the pill. When Create is open it gets a white
/// ring, so the user can see where they are.
class _CreateButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool open;

  const _CreateButton({required this.onPressed, required this.open});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Create',
      child: Semantics(
        button: true,
        selected: open,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [_shadow],
          ),
          child: Material(
            color: AppColors.blue,
            shape: CircleBorder(
              side: open
                  ? const BorderSide(color: Colors.white, width: 3)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            elevation: 0,
            child: InkWell(
              onTap: onPressed,
              child: const SizedBox.square(
                dimension: FloatingNavBar.height,
                child: Icon(
                  PhosphorIconsBold.plus,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
