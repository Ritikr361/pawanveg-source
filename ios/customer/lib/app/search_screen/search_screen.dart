import 'package:customer/app/restaurant_details_screen/restaurant_details_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/search_controller.dart';
import 'package:customer/models/product_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/network_image_widget.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

// ============================================================================
//  SEARCH SCREEN — naya roop (Nov 2026)
// ----------------------------------------------------------------------------
//  Sachin: "search bahut classic lagta hai". Ab kholte hi Recent + Popular,
//  likhte hi sujhav, aur dish ka chhota card (photo, daam, dukaan, ADD).
//  Dukaan ka bada card hataya — wo dish ko neeche dhakel deta tha.
//
//  ADD yahin cart mein nahi daalta: dish ke size/add-on aur "doosri dukaan ka
//  cart" wala sawaal dukaan ki screen sambhalti hai, isliye ADD us dukaan ke
//  menu mein seedha isi dish par le jaata hai (`productId`).
//
//  List lazy hai (slivers): pehle shrinkWrap se saare card ek saath bante the.
// ============================================================================

class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    return GetX(
      init: SearchScreenController(),
      builder: (controller) {
        return Scaffold(
          backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
          body: SafeArea(
            child: Column(
              children: [
                _SearchPatti(controller: controller, dark: dark),
                if (controller.menuLoadHoRaha.value && controller.likha.value.isNotEmpty) LinearProgressIndicator(minHeight: 2, color: AppThemeData.primary300),
                Expanded(
                  child: controller.isLoading.value
                      ? Constant.loader()
                      : controller.likha.value.isEmpty
                          ? _Shuruaat(controller: controller, dark: dark)
                          : _Natije(controller: controller, dark: dark),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Color _mukhya(bool dark) => dark ? AppThemeData.grey50 : AppThemeData.grey900;
Color _halka(bool dark) => dark ? AppThemeData.grey400 : AppThemeData.grey500;
Color _chipRang(bool dark) => dark ? AppThemeData.grey800 : AppThemeData.grey100;

class _SearchPatti extends StatelessWidget {
  const _SearchPatti({required this.controller, required this.dark});

  final SearchScreenController controller;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
      child: Row(
        children: [
          IconButton(onPressed: () => Get.back(), icon: Icon(Icons.arrow_back, color: _mukhya(dark))),
          Expanded(
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: dark ? AppThemeData.grey900 : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: dark ? AppThemeData.grey700 : AppThemeData.grey200),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 3))],
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Icon(Icons.search_rounded, color: AppThemeData.primary300),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: controller.searchTextController.value,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: controller.onSearchTextChanged,
                      onSubmitted: controller.recentMeinDalo,
                      style: TextStyle(fontFamily: AppThemeData.medium, fontSize: 16, color: _mukhya(dark)),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        hintText: 'Search dishes or restaurants'.tr,
                        hintStyle: TextStyle(fontFamily: AppThemeData.regular, fontSize: 15, color: _halka(dark)),
                      ),
                    ),
                  ),
                  controller.likha.value.isEmpty
                      ? IconButton(onPressed: controller.voiceSearch, icon: Icon(Icons.mic_none_rounded, color: AppThemeData.primary300))
                      : IconButton(onPressed: controller.saafKaro, icon: Icon(Icons.close_rounded, color: _halka(dark))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.icon, required this.dark, required this.onTap});

  final String text;
  final IconData icon;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _chipRang(dark),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: _halka(dark)),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: AppThemeData.medium, fontSize: 14, color: _mukhya(dark))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sirshak extends StatelessWidget {
  const _Sirshak(this.text, {required this.dark, this.action});

  final String text;
  final bool dark;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: TranslatedText(text, style: TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 16, color: _mukhya(dark)))),
        if (action != null) action!,
      ],
    );
  }
}

/// Kuch likhne se pehle: Recent + Popular. (Pehle yahan "Not Found" aata tha.)
class _Shuruaat extends StatelessWidget {
  const _Shuruaat({required this.controller, required this.dark});

  final SearchScreenController controller;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (controller.recent.isNotEmpty) ...[
          _Sirshak(
            'Recent searches',
            dark: dark,
            action: GestureDetector(
              onTap: controller.recentSaafKaro,
              child: TranslatedText('Clear', style: TextStyle(fontFamily: AppThemeData.medium, fontSize: 14, color: AppThemeData.primary300)),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: controller.recent.map((e) => _Chip(text: e, icon: Icons.history_rounded, dark: dark, onTap: () => controller.yeDhoondho(e))).toList(),
          ),
          const SizedBox(height: 24),
        ],
        _Sirshak('Popular searches', dark: dark),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SearchScreenController.popular.map((e) => _Chip(text: e, icon: Icons.trending_up_rounded, dark: dark, onTap: () => controller.yeDhoondho(e))).toList(),
        ),
      ],
    );
  }
}

class _Natije extends StatelessWidget {
  const _Natije({required this.controller, required this.dark});

  final SearchScreenController controller;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final dukaan = controller.vendorSearchList;
    final dish = controller.productSearchList;

    if (dukaan.isEmpty && dish.isEmpty) {
      // Menu abhi aa raha ho to "Not Found" jhooth hota.
      if (controller.menuLoadHoRaha.value) return Center(child: Constant.loader());
      return _KuchNahiMila(controller: controller, dark: dark);
    }

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (controller.andaazaHai.value)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TranslatedText('No exact match. Showing similar items.', style: TextStyle(fontFamily: AppThemeData.medium, fontSize: 13, color: _halka(dark))),
            ),
          ),
        if (controller.sujhav.isNotEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: controller.sujhav.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _Chip(
                  text: controller.sujhav[i],
                  icon: Icons.search_rounded,
                  dark: dark,
                  onTap: () => controller.yeDhoondho(controller.sujhav[i]),
                ),
              ),
            ),
          ),
        if (dukaan.isNotEmpty) ...[
          SliverPadding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), sliver: SliverToBoxAdapter(child: _Sirshak('Restaurants', dark: dark))),
          SliverList.builder(
            itemCount: dukaan.length > 3 ? 3 : dukaan.length,
            itemBuilder: (_, i) => _DukaanPatti(vendor: dukaan[i], controller: controller, dark: dark),
          ),
        ],
        if (dish.isNotEmpty) ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            sliver: SliverToBoxAdapter(child: _Sirshak('${'Dishes'.tr} (${dish.length})', dark: dark)),
          ),
          SliverList.builder(
            itemCount: dish.length,
            itemBuilder: (_, i) => _DishCard(product: dish[i], controller: controller, dark: dark),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _KuchNahiMila extends StatelessWidget {
  const _KuchNahiMila({required this.controller, required this.dark});

  final SearchScreenController controller;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Icon(Icons.search_off_rounded, size: 56, color: _halka(dark)),
        const SizedBox(height: 12),
        Text(
          '${'No results for'.tr} "${controller.likha.value}"',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 16, color: _mukhya(dark)),
        ),
        const SizedBox(height: 24),
        _Sirshak('Try these', dark: dark),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SearchScreenController.popular.map((e) => _Chip(text: e, icon: Icons.trending_up_rounded, dark: dark, onTap: () => controller.yeDhoondho(e))).toList(),
        ),
      ],
    );
  }
}

class _DukaanPatti extends StatelessWidget {
  const _DukaanPatti({required this.vendor, required this.controller, required this.dark});

  final VendorModel vendor;
  final SearchScreenController controller;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final khuli = controller.dukaanKhuli(vendor.id);
    return InkWell(
      onTap: () {
        controller.recentMeinDalo(controller.likha.value);
        Get.to(const RestaurantDetailsScreen(), arguments: {"vendorModel": vendor});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Opacity(
                opacity: khuli ? 1 : 0.5,
                child: NetworkImageWidget(imageUrl: vendor.photo.toString(), width: 52, height: 52, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vendor.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 15, color: _mukhya(dark))),
                  const SizedBox(height: 2),
                  TranslatedText(
                    khuli ? 'Open' : 'Closed',
                    style: TextStyle(fontFamily: AppThemeData.medium, fontSize: 13, color: khuli ? AppThemeData.success400 : AppThemeData.danger300),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: _halka(dark)),
          ],
        ),
      ),
    );
  }
}

class _DishCard extends StatelessWidget {
  const _DishCard({required this.product, required this.controller, required this.dark});

  final ProductModel product;
  final SearchScreenController controller;
  final bool dark;

  void _khol() {
    final dukaan = controller.dukaanById[product.vendorID ?? ''];
    if (dukaan == null) return;
    controller.recentMeinDalo(controller.likha.value);
    // `productId` se dukaan khulte hi menu seedha isi dish par pahunchti hai.
    Get.to(const RestaurantDetailsScreen(), arguments: {"vendorModel": dukaan, "productId": product.id.toString()});
  }

  @override
  Widget build(BuildContext context) {
    final khuli = controller.dukaanKhuli(product.vendorID);
    final daam = controller.daam(product);
    // Chhoot tabhi jab sach mein kam ho: kai item par disPrice == price hota hai,
    // tab "Rs 160 ~~Rs 160~~" dikhna galat lagta tha.
    final poora = double.tryParse(daam.price) ?? 0;
    final chhootDaam = double.tryParse(daam.disPrice) ?? 0;
    final chhoot = chhootDaam > 0 && chhootDaam < poora;
    final dikhao = chhootDaam > 0 ? daam.disPrice : daam.price;
    final reviews = product.reviewsCount ?? 0;
    final dukaanNaam = controller.dukaanById[product.vendorID ?? '']?.title ?? '';

    return InkWell(
      onTap: _khol,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SvgPicture.asset(product.nonveg == true ? "assets/icons/ic_nonveg.svg" : "assets/icons/ic_veg.svg", width: 14, height: 14),
                  const SizedBox(height: 4),
                  TranslatedText(
                    product.name ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 15, color: _mukhya(dark)),
                  ),
                  const SizedBox(height: 2),
                  Text(dukaanNaam, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: AppThemeData.regular, fontSize: 13, color: _halka(dark))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        Constant.amountShow(amount: dikhao),
                        style: TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 15, color: _mukhya(dark)),
                      ),
                      if (chhoot) ...[
                        const SizedBox(width: 6),
                        Text(
                          Constant.amountShow(amount: daam.price),
                          style: TextStyle(fontFamily: AppThemeData.regular, fontSize: 13, color: _halka(dark), decoration: TextDecoration.lineThrough),
                        ),
                      ],
                      if (reviews > 0) ...[
                        const SizedBox(width: 10),
                        Icon(Icons.star_rounded, size: 15, color: AppThemeData.warning300),
                        const SizedBox(width: 2),
                        Text(
                          Constant.calculateReview(reviewCount: reviews.toStringAsFixed(0), reviewSum: (product.reviewsSum ?? 0).toString()),
                          style: TextStyle(fontFamily: AppThemeData.medium, fontSize: 13, color: _halka(dark)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 100,
              height: 104,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Opacity(
                      opacity: khuli ? 1 : 0.5,
                      child: NetworkImageWidget(imageUrl: product.photo.toString(), width: 100, height: 90, fit: BoxFit.cover),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                      decoration: BoxDecoration(
                        color: dark ? AppThemeData.grey900 : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: khuli ? AppThemeData.primary300 : AppThemeData.grey400),
                      ),
                      child: TranslatedText(
                        khuli ? 'ADD' : 'Closed',
                        style: TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 13, color: khuli ? AppThemeData.primary300 : AppThemeData.grey500),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
