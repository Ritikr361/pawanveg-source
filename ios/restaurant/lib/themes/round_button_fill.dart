import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/themes/responsive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:restaurant/widget/translated_text.dart';

// 16 Oct 2026: dukaan app ke saare button — driver app ke saaf design jaisa.
// Kam se kam 48 ki unchai, gol kone (pehle poora gol 200 — chhote button
// patli goli lagte the), mote akshar, dabane par halka dabna.
class RoundedButtonFill extends StatefulWidget {
  final String title;
  final double? width;
  final double? height;
  final double? fontSizes;
  final double? radius;
  final Color? color;
  final Color? textColor;
  final Widget? icon;
  final bool? isRight;
  final Function()? onPress;

  const RoundedButtonFill({super.key, required this.title, this.height, required this.onPress, this.width, this.color, this.icon, this.fontSizes, this.textColor, this.isRight, this.radius});

  @override
  State<RoundedButtonFill> createState() => _RoundedButtonFillState();
}

class _RoundedButtonFillState extends State<RoundedButtonFill> {
  bool _neeche = false;

  @override
  Widget build(BuildContext context) {
    final h = Responsive.height(widget.height ?? 6, context);
    final r = (widget.radius ?? 16) > 30 ? 16.0 : (widget.radius ?? 16);
    final safed = widget.color == AppThemeData.grey50 || widget.color == Colors.white || widget.color == null;
    return GestureDetector(
      onTapDown: (_) => setState(() => _neeche = true),
      onTapCancel: () => setState(() => _neeche = false),
      onTapUp: (_) => setState(() => _neeche = false),
      onTap: () {
        HapticFeedback.selectionClick();
        FocusManager.instance.primaryFocus?.unfocus();
        widget.onPress?.call();
      },
      child: AnimatedScale(
        scale: _neeche ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: Responsive.width(widget.width ?? 100, context),
          height: h < 48 ? 48 : h,
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(r),
            border: safed && widget.color != null ? Border.all(color: const Color(0xFFE2E6EE)) : null,
            boxShadow: safed ? null : [BoxShadow(color: (widget.color ?? Colors.black).withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              (widget.isRight == false) ? Padding(padding: const EdgeInsets.only(right: 6), child: widget.icon) : const SizedBox(),
              Flexible(
                child: TranslatedText(
                  widget.title.toString(),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppThemeData.extraBold,
                    color: widget.textColor ?? AppThemeData.grey800,
                    fontSize: (widget.fontSizes ?? 15) < 15 ? 15 : widget.fontSizes ?? 15,
                  ),
                ),
              ),
              (widget.isRight == true) ? Padding(padding: const EdgeInsets.only(left: 6), child: widget.icon) : const SizedBox(),
            ],
          ),
        ),
      ),
    );
  }
}
