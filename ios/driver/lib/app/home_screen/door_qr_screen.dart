import 'package:driver/guide/guides.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/controllers/door_qr_controller.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/themes/responsive.dart';
import 'package:driver/utils/dark_theme_provider.dart';
import 'package:driver/widget/translated_text.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

/// Darwaze par QR dikhane wali screen.
///
/// Grahak ne COD chuna tha par ab online dena chahta hai. Yahan usi rakam ka
/// QR banta hai; paisa aate hi apne aap tick lag jaata hai — driver ko kuch
/// dabana nahi padta.
///
/// Screen band karne par `Get.back(result: true)` sirf tab jaata hai jab paisa
/// SACH MEIN aa gaya ho.
class DoorQrScreen extends StatelessWidget {
  const DoorQrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    final bool dark = themeChange.getThem();

    return GetX(
      init: DoorQrController(),
      builder: (controller) {
        return PopScope(
          // Paisa aane se pehle peeche jaana rok dete hain, warna QR chalu reh
          // jaata hai aur grahak baad mein de de to driver ko pata hi nahi
          // chalta. Peeche jaane ka saaf rasta neeche wala button hai.
          canPop: controller.status.value != 'showing',
          child: Scaffold(
            backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
            appBar: AppBar(
              actions: [GuideHelpButton(guide: Guides.doorQr, color: const Color(0xFF123A6B))],
              backgroundColor: dark ? AppThemeData.grey900 : AppThemeData.grey50,
              centerTitle: false,
              titleSpacing: 0,
              automaticallyImplyLeading: controller.status.value != 'showing',
              iconTheme: const IconThemeData(color: AppThemeData.grey900, size: 20),
              title: TranslatedText(
                "Online Payment",
                style: TextStyle(
                  color: dark ? AppThemeData.grey50 : AppThemeData.grey900,
                  fontSize: 18,
                  fontFamily: AppThemeData.medium,
                ),
              ),
            ),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: _body(context, controller, dark),
              ),
            ),
            bottomNavigationBar: _bottomButton(controller, dark),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, DoorQrController controller, bool dark) {
    switch (controller.status.value) {
      case 'creating':
        return _center([
          Constant.loader(),
          const SizedBox(height: 16),
          _text("QR ban raha hai...", dark, size: 16),
        ]);

      case 'paid':
        return _center([
          const Icon(Icons.check_circle, color: AppThemeData.success400, size: 92),
          const SizedBox(height: 18),
          _text("Paisa mil gaya", dark, size: 22, font: AppThemeData.bold),
          const SizedBox(height: 8),
          _text(
            Constant.amountShow(amount: controller.amount.value.toString()),
            dark,
            size: 28,
            font: AppThemeData.bold,
            color: AppThemeData.success400,
          ),
          const SizedBox(height: 14),
          _text("Ab order deliver kar dijiye. Is order ka cash mat lijiye.", dark, size: 14, color: AppThemeData.grey500),
        ]);

      case 'expired':
        return _center([
          const Icon(Icons.timer_off_outlined, color: AppThemeData.grey500, size: 80),
          const SizedBox(height: 16),
          _text("QR ka samay nikal gaya", dark, size: 18, font: AppThemeData.bold),
          const SizedBox(height: 8),
          _text("Naya QR bana lijiye, ya cash le lijiye.", dark, size: 14, color: AppThemeData.grey500),
          const SizedBox(height: 20),
          _outlineButton("Naya QR banao", () => controller.createQr()),
        ]);

      case 'failed':
        return _center([
          const Icon(Icons.error_outline, color: AppThemeData.danger300, size: 80),
          const SizedBox(height: 16),
          _text("QR nahi ban paya", dark, size: 18, font: AppThemeData.bold),
          const SizedBox(height: 8),
          _text(controller.errorText.value, dark, size: 14, color: AppThemeData.grey500),
          const SizedBox(height: 20),
          _outlineButton("Dobara koshish karo", () => controller.createQr()),
        ]);

      default:
        return _qrView(context, controller, dark);
    }
  }

  Widget _qrView(BuildContext context, DoorQrController controller, bool dark) {
    return SingleChildScrollView(
      child: Column(
        children: [
          _text("Grahak se kehiye — koi bhi UPI app se scan karein", dark, size: 15, color: AppThemeData.grey500),
          const SizedBox(height: 6),
          _text(
            Constant.amountShow(amount: controller.amount.value.toString()),
            dark,
            size: 34,
            font: AppThemeData.bold,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppThemeData.grey50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppThemeData.grey200),
            ),
            child: _qrImage(context, controller, dark),
          ),
          const SizedBox(height: 10),
          // Bachaav ka rasta — dekho `posterPura` ka comment controller mein.
          TextButton(
            onPressed: () => controller.posterPura.value = !controller.posterPura.value,
            child: _text(
              controller.posterPura.value ? "QR bada karo" : "Poora poster dekho",
              dark,
              size: 13,
              color: AppThemeData.grey500,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppThemeData.driverApp300,
                ),
              ),
              const SizedBox(width: 10),
              _text("Paise ka intezaar...", dark, size: 14, color: AppThemeData.grey500),
            ],
          ),
          const SizedBox(height: 10),
          _text("Paisa aate hi yahan apne aap tick lag jayega.", dark, size: 13, color: AppThemeData.grey500),
        ],
      ),
    );
  }

  // ==========================================================================
  //  QR ki tasveer — poster kaat kar sirf QR
  // --------------------------------------------------------------------------
  //  Razorpay `image_url` par 674x1644 ka poora poster deta hai. Usme asli QR
  //  sirf 379x379 ka chaukor hai, beech mein — yaani poster ke kul kshetrafal
  //  ka sirf 13%. Poore poster ko dabbe mein `contain` se daalne par QR itna
  //  chhota ho jaata tha ki phone par kareeb 1 cm ka bachta tha.
  //
  //  Neeche ke aankde asli poster naap kar nikale gaye hain (22 Aug 2026):
  //      QR: x 146..525, y 658..1037   poster: 674 x 1644
  //  Chaukor bilkul 1.000 baitha, isliye naap pakki hai.
  //
  //  Kaam kaise karta hai: poster ko itna bada bana kar rakhte hain ki uska QR
  //  wala hissa hamare dabbe jitna ho jaye, phir poster ko upar-baayein khiska
  //  kar QR ko dabbe mein le aate hain, aur baaki sab kaat dete hain.
  // ==========================================================================
  static const double _qrLeft = 0.2166; // 146 / 674
  static const double _qrTop = 0.4002; //  658 / 1644
  static const double _qrWidth = 0.5623; // 379 / 674
  static const double _qrHeight = 0.2305; // 379 / 1644

  Widget _qrImage(BuildContext context, DoorQrController controller, bool dark) {
    // Poster poora dekhna ho to lamba hota hai, isliye thoda chhota rakhte hain.
    final double side = Responsive.width(controller.posterPura.value ? 62 : 76, context);

    Widget fallback(String msg) => SizedBox(
          width: side,
          height: side,
          child: Center(
            child: _text(msg, dark, size: 14, color: AppThemeData.grey500),
          ),
        );

    // QR ki tasveer Razorpay ke server se aati hai. Net kamzor ho to driver ko
    // khaali dabba dikhega — isliye saaf likh dete hain ki cash lena hai.
    Widget img({double? w, double? h, BoxFit fit = BoxFit.contain}) => Image.network(
          controller.imageUrl.value,
          width: w ?? side,
          height: h ?? side,
          fit: fit,
          loadingBuilder: (context, child, progress) => progress == null
              ? child
              : SizedBox(
                  width: w ?? side,
                  height: h ?? side,
                  child: Center(child: Constant.loader()),
                ),
          errorBuilder: (context, error, stack) => fallback("QR nahi dikh paya.\nCash le lijiye."),
        );

    if (controller.posterPura.value) {
      return img();
    }

    // Poora poster kitna bada hoga, taaki uska QR `side` ke barabar aa jaye.
    final double posterW = side / _qrWidth;
    final double posterH = side / _qrHeight;

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: side,
        height: side,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: 0,
          minHeight: 0,
          maxWidth: posterW,
          maxHeight: posterH,
          child: Transform.translate(
            offset: Offset(-_qrLeft * posterW, -_qrTop * posterH),
            child: img(w: posterW, h: posterH, fit: BoxFit.fill),
          ),
        ),
      ),
    );
  }

  Widget? _bottomButton(DoorQrController controller, bool dark) {
    if (controller.status.value == 'paid') {
      return _fillButton("Ho gaya", AppThemeData.success400, () => Get.back(result: true));
    }
    if (controller.status.value == 'showing') {
      return _fillButton(
        controller.isClosing.value ? "Ruko..." : "Cash le liya / QR band karo",
        AppThemeData.driverApp300,
        () => controller.cancelQr(),
      );
    }
    if (controller.status.value == 'creating') {
      return null;
    }
    return _fillButton("Wapas jao", AppThemeData.driverApp300, () => Get.back(result: false));
  }

  // ---------------------------------------------------------------------------
  //  Chhote helper — screen ka code padhne laayak rahe
  // ---------------------------------------------------------------------------

  Widget _center(List<Widget> children) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: children,
        ),
      );

  Widget _text(String value, bool dark, {double size = 15, String font = AppThemeData.medium, Color? color}) => TranslatedText(
        value,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color ?? (dark ? AppThemeData.grey50 : AppThemeData.grey900),
          fontSize: size,
          fontFamily: font,
        ),
      );

  Widget _fillButton(String title, Color color, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Container(
          color: color,
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: TranslatedText(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppThemeData.grey50,
                fontSize: 16,
                fontFamily: AppThemeData.medium,
              ),
            ),
          ),
        ),
      );

  Widget _outlineButton(String title, VoidCallback onTap) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppThemeData.driverApp300),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
        child: TranslatedText(
          title,
          style: TextStyle(
            color: AppThemeData.driverApp300,
            fontSize: 15,
            fontFamily: AppThemeData.medium,
          ),
        ),
      );
}
