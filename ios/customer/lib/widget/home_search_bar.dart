import 'dart:async';

import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ============================================================================
//  HOME KA SEARCH BAR — 15 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "search bar bahut casual lag raha hai, thoda accha banao."
//  Pehle ek saada band TextField tha. Ab Zomato jaisa: safed gol dabba,
//  halki parchhai, laal search icon, aur andar badalta hua naam —
//  "Search 'Pizza'", "Search 'Paneer'" ... (har 2.2 sec upar sarak kar).
//  Dabane par wahi purana SearchScreen khulta hai (onTap).
// ============================================================================

const _cheezein = ['Pizza', 'Paneer', 'Burger', 'Thali', 'Noodles', 'Cake', 'Dosa', 'Sandwich'];

class HomeSearchBar extends StatefulWidget {
  const HomeSearchBar({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<HomeSearchBar> createState() => _HomeSearchBarState();
}

class _HomeSearchBarState extends State<HomeSearchBar> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (mounted) setState(() => _i = (_i + 1) % _cheezein.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final hint = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final naam = dark ? AppThemeData.grey50 : AppThemeData.grey900;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: dark ? AppThemeData.grey900 : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: dark ? AppThemeData.grey800 : const Color(0xFFEDEDED)),
            boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: AppThemeData.primary300, size: 26),
              const SizedBox(width: 10),
              Text('Search ', style: TextStyle(color: hint, fontSize: 15, fontFamily: AppThemeData.medium)),
              Expanded(
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, if (cur != null) cur]),
                    transitionBuilder: (child, a) {
                      final andar = child.key == ValueKey(_i);
                      return SlideTransition(
                        position: Tween<Offset>(begin: Offset(0, andar ? 1 : -1), end: Offset.zero).animate(a),
                        child: FadeTransition(opacity: a, child: child),
                      );
                    },
                    child: Text(
                      "'${_cheezein[_i]}'",
                      key: ValueKey(_i),
                      maxLines: 1,
                      style: TextStyle(color: naam, fontSize: 15, fontFamily: AppThemeData.semiBold),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
