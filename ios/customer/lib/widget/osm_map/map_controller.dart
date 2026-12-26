// ============================================================================
//  OSM (OpenStreetMap) ka pata dhoondhne wala controller
// ----------------------------------------------------------------------------
//  7 Sep 2026 — map OSM par laane se pehle teen cheezein theek karni padi. Ye
//  code pehle sirf naam ka pada tha, kyunki app Google map par chal rahi thi.
//
//  1. 🔴 HAR AKSHAR PAR EK REQUEST JAATI THI.
//     `searchPlace` seedha `onChanged` se bulaya jaata hai. "jhabua" likhne par
//     chaar request ek second ke andar chali jaati thi. Nominatim (OSM ka apna
//     free geocoder) ki saaf hadd hai: **1 request per second**. Usse zyada par
//     wo 429/403 dene lagta hai — aur code jawab ka code dekhta bhi nahi tha,
//     bas purane nateeje pade rehte the. Grahak ko lagta "search kaam hi nahi
//     karta".
//     → Ab 600 ms ka intezaar (debounce), aur purani request beech mein chhod
//       di jaati hai.
//
//  2. 🔴 USER-AGENT MEIN PURANE DEVELOPER KA EMAIL PADA THA
//     (`FlutterMapApp/1.0 (menil.siddhiinfosoft@gmail.com)`). Nominatim asli
//     pehchan maangta hai, aur hadd todne par wahi contact block hota hai.
//     → Ab Pawanveg ka apna naam aur page.
//
//  3. Jawab 200 na aaye to kuch hota hi nahi tha — purani list padi rehti thi
//     aur grahak galat jagah chun leta.
//     → Ab list saaf ho jaati hai aur wajah logcat mein jaati hai.
//
//  Saath mein: nateeje ab **sirf India** ke aate hain (`countrycodes=in`),
//  warna "Bazar" par duniya bhar ki jagah aa jaati thi.
// ============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:customer/utils/utils.dart';
import 'package:customer/widget/osm_map/place_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Nominatim ko batana padta hai ki bula kaun raha hai. Ye asli hona chahiye —
/// unki policy ka hissa hai, aur hadd todne par yahi contact block hota hai.
const String kOsmUserAgent = 'PawanVeg/1.0 (+https://pawanveg-official.web.app)';

/// Tile ka pata.
///
/// ⚠️ `{s}.tile.openstreetmap.org` wala purana roop mat lagana — OSM ne
/// subdomain band kar diye hain aur wo kabhi bhi chalna band ho sakta hai.
const String kOsmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// `flutter_map` isi naam se apna User-Agent banata hai. Pehle yahan
/// CodeCanyon ka `com.foodies.customer.android` pada tha.
const String kOsmTilePackage = 'com.pawanveg.user';

class OSMMapController extends GetxController {
  final mapController = MapController();

  // Store only one picked place instead of multiple
  var pickedPlace = Rxn<PlaceModel>(); // Use Rxn to hold a nullable value
  var searchResults = [].obs;

  /// Search chal rahi hai ya nahi.
  final RxBool dhoondhRahe = false.obs;

  Timer? _intezaar;

  /// Har request ko ek number milta hai. Jawab aane tak agar nayi request chal
  /// padi ho to purana jawab **phenk diya jaata hai** — warna dheema jawab naye
  /// ko dhak deta hai.
  int _kaunsiRequest = 0;

  @override
  void onClose() {
    _intezaar?.cancel();
    super.onClose();
  }

  /// Screen har akshar par yahi bulati hai. Asli request 600 ms ruk kar jaati
  /// hai — yaani jab grahak type karna band kare.
  Future<void> searchPlace(String query) async {
    _intezaar?.cancel();

    final String saaf = query.trim();
    if (saaf.length < 3) {
      searchResults.clear();
      dhoondhRahe.value = false;
      return;
    }

    dhoondhRahe.value = true;
    _intezaar = Timer(const Duration(milliseconds: 600), () => _abDhoondho(saaf));
  }

  Future<void> _abDhoondho(String query) async {
    final int mera = ++_kaunsiRequest;

    final Uri url = Uri.parse(
      'https://nominatim.openstreetmap.org/search'
      '?q=${Uri.encodeQueryComponent(query)}'
      '&format=json&addressdetails=1&limit=10&countrycodes=in',
    );

    try {
      final http.Response response = await http.get(url, headers: {
        'User-Agent': kOsmUserAgent,
        'Accept-Language': 'en,hi',
      }).timeout(const Duration(seconds: 10));

      // Beech mein nayi search chal padi — ye jawab purana ho chuka.
      if (mera != _kaunsiRequest) return;

      if (response.statusCode == 200) {
        searchResults.value = json.decode(response.body);
      } else {
        // 429 = "bahut tez poochh rahe ho". Purani list dikhate rehna sabse
        // bura hai — grahak galat jagah chun leta hai.
        debugPrint('[osm] search par ${response.statusCode} aaya');
        searchResults.clear();
      }
    } catch (e) {
      if (mera != _kaunsiRequest) return;
      debugPrint('[osm] search nahi ho payi: $e');
      searchResults.clear();
    } finally {
      if (mera == _kaunsiRequest) dhoondhRahe.value = false;
    }
  }

  void selectSearchResult(Map<String, dynamic> place) {
    final lat = double.parse(place['lat']);
    final lon = double.parse(place['lon']);
    final address = place['display_name'];

    // Store only the selected place
    pickedPlace.value = PlaceModel(
      coordinates: LatLng(lat, lon),
      address: address,
    );
    searchResults.clear();
  }

  void addLatLngOnly(LatLng coords) async {
    final address = await _getAddressFromLatLng(coords);
    pickedPlace.value = PlaceModel(coordinates: coords, address: address);
  }

  /// Lat/lng se pata. Naam na mile to bhi **jagah chun li jaati hai** — order
  /// lat/lng se jaata hai, naam sirf dikhane ke liye hai.
  Future<String> _getAddressFromLatLng(LatLng coords) async {
    final Uri url = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse'
      '?lat=${coords.latitude}&lon=${coords.longitude}&format=json',
    );

    try {
      final http.Response response = await http.get(url, headers: {
        'User-Agent': kOsmUserAgent,
        'Accept-Language': 'en,hi',
      }).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String? naam = data['display_name'];
        if (naam != null && naam.trim().isNotEmpty) return naam;
      } else {
        debugPrint('[osm] reverse par ${response.statusCode} aaya');
      }
    } catch (e) {
      debugPrint('[osm] pata nahi mila: $e');
    }
    return 'Unknown location';
  }

  void clearAll() {
    pickedPlace.value = null; // Clear the selected place
  }

  @override
  void onInit() {
    super.onInit();
    getCurrentLocation();
  }

  getCurrentLocation() async {
    Position? location = await Utils.getCurrentLocation();
    LatLng latlng = LatLng(location?.latitude ?? 0.0, location?.longitude ?? 0.0);
    addLatLngOnly(LatLng(location?.latitude ?? 0.0, location?.longitude ?? 0.0));
    mapController.move(latlng, mapController.camera.zoom);
  }
}
