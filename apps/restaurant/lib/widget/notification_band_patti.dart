import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/utils/notification_service.dart';

// ============================================================================
//  "NOTIFICATION BAND HAI" WALI LAAL PATTI
// ----------------------------------------------------------------------------
//  1 Sep 2026. Sachin: "kuch mobile mein bina permission mange notification
//  baj jata hai, kuch mein pehle app ke andar jaakar saari permission deni
//  padti hai."
//
//  Android 13 (API 33) se notification ki apni permission hai. Dukaandar ne
//  "Don't allow" daba diya — ya dabaya hi nahi — to Android har notification
//  CHUP-CHAAP gira deta hai. App mein kahin kuch nahi dikhta, aur dukaandar
//  ko lagta hai ki order aa hi nahi rahe.
//
//  Ye patti wahi khaamoshi todti hai. Notification band ho to home screen par
//  sabse upar dikhti hai; tap karne par permission maangi jaati hai, aur
//  Android ne dialog hamesha ke liye band kar diya ho to seedha phone ki
//  settings khul jaati hain.
//
//  Permission mil jaye to patti apne aap gayab ho jaati hai — `Obx` seedha
//  `NotificationService.notificationBand` ko dekhta hai.
//
//  ⚠️ Laal rang jaan-boojh kar hai. Dukaan ka app navy hai, isliye laal patti
//  turant aankh mein aati hai. Ye chetavni hai, saja nahi — bhasha isliye
//  narm rakhi hai aur seedha ek hi kaam bataya gaya hai.
// ============================================================================
class NotificationBandPatti extends StatelessWidget {
  const NotificationBandPatti({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!NotificationService.notificationBand.value) {
        return const SizedBox.shrink();
      }
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            await NotificationService.maangoYaSettingKholo();
            // Settings se laut kar aane par haal dobara dekho, warna patti
            // permission milne ke baad bhi padi rehti.
            await NotificationService.haalDekho();
          },
          child: Container(
            width: double.infinity,
            color: AppThemeData.danger300,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.notifications_off_outlined, color: Colors.white, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notification band hai',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontFamily: AppThemeData.semiBold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Naye order ki awaaz nahi bajegi. Chalu karne ke liye yahan dabayein.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 13,
                          fontFamily: AppThemeData.regular,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      );
    });
  }
}
