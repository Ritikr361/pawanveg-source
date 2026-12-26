import 'package:driver/themes/app_them_data.dart';
import 'package:driver/themes/responsive.dart';
import 'package:driver/widget/translated_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// 16 Oct 2026: saare app ka button — naye saaf design jaisa.
// App ka mukhya rang (driverApp300) panel ki setting se peela aata hai, jis par
// safed akshar padhe nahi jaate the. Ab wahi rang ho to naranga gradient, aur
// har button: kam se kam 52 ki unchai, gol kone, mote akshar, dabane par dabna.
class RoundedButtonFill extends StatefulWidget {
  final String title;
  final double? width;
  final double? height;
  final double? fontSizes;
  final double? borderRadius;
  final Color? color;
  final Color? textColor;
  final Widget? icon;
  final bool? isRight;
  final Function()? onPress;

  const RoundedButtonFill({super.key, required this.title, this.borderRadius, this.height, required this.onPress, this.width, this.color, this.icon, this.fontSizes, this.textColor, this.isRight});

  @override
  State<RoundedButtonFill> createState() => _RoundedButtonFillState();
}

class _RoundedButtonFillState extends State<RoundedButtonFill> {
  bool _neeche = false;

  @override
  Widget build(BuildContext context) {
    final mukhya = widget.color == AppThemeData.driverApp300;
    final h = Responsive.height(widget.height ?? 6, context);
    final safed = widget.color == AppThemeData.grey50 || widget.color == Colors.white;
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
          height: h < 52 ? 52 : h,
          decoration: BoxDecoration(
            color: mukhya ? null : widget.color,
            gradient: mukhya ? const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)]) : null,
            borderRadius: BorderRadius.circular((widget.borderRadius ?? 16) > 30 ? 30 : (widget.borderRadius ?? 16)),
            border: safed ? Border.all(color: const Color(0xFFE2E6EE)) : null,
            boxShadow: mukhya ? const [BoxShadow(color: Color(0x40E8460C), blurRadius: 12, offset: Offset(0, 4))] : null,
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
                    color: mukhya ? Colors.white : (widget.textColor ?? AppThemeData.grey800),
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

/// Screen ke neeche ka bada button (purani poori-chaudi peeli patti ki jagah)
class NeecheButton extends StatelessWidget {
  final String title;
  final VoidCallback? onTap;

  const NeecheButton({super.key, required this.title, this.onTap});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: RoundedButtonFill(title: title, height: 6.5, onPress: onTap),
        ),
      );
}
