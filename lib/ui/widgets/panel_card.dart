import 'package:flutter/material.dart';

/// Tarjeta contenedora heredada de `curso_web_flutter` con:
/// - Zoom lógico (reflow real mediante MediaQuery + TextScaler entre 50% y 250%)
/// - Controles de columna: Minimizar, Restaurar tamaño predefinido y Maximizar.
class PanelCard extends StatefulWidget {
  final String title;
  final Widget child;
  final Color borderColor;
  final IconData icon;
  final bool isMaximized;
  final VoidCallback? onMinimize;
  final VoidCallback? onRestore;
  final VoidCallback? onToggleMaximize;
  final List<Widget> extraHeaderActions;
  final Color? contentBackgroundColor;

  const PanelCard({
    super.key,
    required this.title,
    required this.child,
    required this.borderColor,
    required this.icon,
    this.isMaximized = false,
    this.onMinimize,
    this.onRestore,
    this.onToggleMaximize,
    this.extraHeaderActions = const [],
    this.contentBackgroundColor,
  });

  @override
  State<PanelCard> createState() => _PanelCardState();
}

class _PanelCardState extends State<PanelCard> {
  double _scale = 1.0;

  void _zoomIn() {
    if (_scale < 2.5) {
      setState(() {
        _scale = double.parse((_scale + 0.1).toStringAsFixed(1));
      });
    }
  }

  void _zoomOut() {
    if (_scale > 0.5) {
      setState(() {
        _scale = double.parse((_scale - 0.1).toStringAsFixed(1));
      });
    }
  }

  void _resetZoom() {
    setState(() {
      _scale = 1.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const headerForeground = Colors.white;

    final frameColor = Color.alphaBlend(
      widget.borderColor.withValues(alpha: 0.42),
      theme.colorScheme.surface,
    );
    final contentBgColor = widget.contentBackgroundColor ??
        Color.alphaBlend(
          widget.borderColor.withValues(alpha: 0.03),
          theme.colorScheme.surface,
        );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // --- CONTENEDOR DE CONTENIDO (SIEMPRE OCUPA 100% ANCHO Y ALTO) ---
        Positioned.fill(
          top: 20.0,
          child: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: widget.borderColor, width: 1.5),
              borderRadius: BorderRadius.circular(12),
              color: frameColor,
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.only(
                top: 28.0,
                left: 4,
                right: 4,
                bottom: 4,
              ),
              child: Container(
                width: double.infinity,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: contentBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                clipBehavior: Clip.antiAlias,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(_scale),
                  ),
                  child: Theme(
                    data: theme.copyWith(
                      iconTheme: theme.iconTheme.copyWith(
                        size: (theme.iconTheme.size ?? 24.0) * _scale,
                      ),
                    ),
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        ),

        // --- CABECERA DEL PANEL (TÍTULO, ZOOM Y CONTROLES DE COLUMNA) ---
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 40,
          child: Container(
            decoration: BoxDecoration(
              color: widget.borderColor,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: theme.shadowColor.withValues(alpha: 0.22),
                  blurRadius: 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showFullZoom = constraints.maxWidth >= 215;
                final showColumnControls = widget.onMinimize != null ||
                    widget.onRestore != null ||
                    widget.onToggleMaximize != null;

                return Row(
                  children: [
                    const SizedBox(width: 8),
                    Icon(widget.icon, color: headerForeground, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.title.toUpperCase(),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: headerForeground,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.7,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                    ...widget.extraHeaderActions,

                    // --- CONTROLES DE ZOOM LÓGICO ---
                    if (showFullZoom) ...[
                      _HeaderActionButton(
                        icon: Icons.remove_circle_outline,
                        tooltip: 'Reducir zoom',
                        onTap: _scale > 0.5 ? _zoomOut : null,
                      ),
                      Tooltip(
                        message: 'Restablecer zoom (100%)',
                        child: InkWell(
                          onTap: _resetZoom,
                          borderRadius: BorderRadius.circular(4),
                          child: SizedBox(
                            width: 34,
                            height: 24,
                            child: Center(
                              child: Text(
                                '${(_scale * 100).toInt()}%',
                                style: const TextStyle(
                                  color: headerForeground,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _HeaderActionButton(
                        icon: Icons.add_circle_outline,
                        tooltip: 'Aumentar zoom',
                        onTap: _scale < 2.5 ? _zoomIn : null,
                      ),
                    ],

                    // --- CONTROLES DE COLUMNA (MINIMIZAR / RESTAURAR / MAXIMIZAR) ---
                    if (showColumnControls) ...[
                      Container(
                        width: 1,
                        height: 16,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        color: headerForeground.withValues(alpha: 0.3),
                      ),
                      if (widget.onMinimize != null)
                        _HeaderActionButton(
                          icon: Icons.minimize_rounded,
                          tooltip: 'Minimizar panel',
                          onTap: widget.onMinimize,
                        ),
                      if (widget.onRestore != null)
                        _HeaderActionButton(
                          icon: Icons.view_column_outlined,
                          tooltip: 'Restaurar tamaño predefinido',
                          onTap: widget.onRestore,
                        ),
                      if (widget.onToggleMaximize != null)
                        _HeaderActionButton(
                          icon: widget.isMaximized
                              ? Icons.close_fullscreen_rounded
                              : Icons.open_in_full_rounded,
                          tooltip: widget.isMaximized
                              ? 'Restaurar panel'
                              : 'Maximizar panel',
                          onTap: widget.onToggleMaximize,
                          iconSize: 15,
                        ),
                    ],
                    const SizedBox(width: 6),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double iconSize;

  const _HeaderActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            width: 24,
            height: 26,
            child: Center(
              child: Icon(
                icon,
                size: iconSize,
                color: enabled
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
