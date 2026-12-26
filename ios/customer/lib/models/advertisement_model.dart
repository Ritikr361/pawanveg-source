import 'package:cloud_firestore/cloud_firestore.dart';

class AdvertisementModel {
  String? coverImage;
  Timestamp? createdAt;
  String? description;
  Timestamp? endDate;
  String? id;
  bool? paymentStatus;
  String? priority;
  String? profileImage;
  bool? showRating;
  bool? showReview;
  Timestamp? startDate;
  String? status;
  String? title;
  String? type;
  String? vendorId;
  String? video;
  dynamic isPaused;
  Timestamp? updatedAt;
  String? canceledNote;
  String? pauseNote;

  // 27 Nov 2026: bahar ke business ka ad (panel -> "Bahar ke Ads").
  // Inme dukaan nahi hoti (`vendorId` khaali). Dabane par call / WhatsApp / link.
  String? advertiserType; // 'bahar' ya null (dukaan ka ad)
  String? businessName;
  String? buttonType; // 'call' | 'whatsapp' | 'link'
  String? buttonValue;
  List<String>? jagah; // 'line' = home ki ad line, 'list' = dukaanon ki list ke beech,
  //                     'open' = app khulte hi poori screen (skip ke saath), 'order' = order hone ke baad

  // 28 Nov 2026: ad ko asli ad jaisa banane ke liye
  String? kism; // 'ad' (bahar ka business, "Ad" likha aata hai) | 'notice' (PawanVeg ki apni suchna)
  String? ctaText; // button par kya likha ho — khaali ho to buttonType se apne aap
  String? offerTag; // media par chhota ribbon, jaise "10% OFF"
  int? skipAfter; // app-open: kitne second baad Skip aaye (default 5)
  int? capHours; // app-open: ek grahak ko kitne ghante mein ek baar (default 24)
  String? openImage; // app-open: khadi (9:16) photo — na ho to coverImage/video hi

  bool get isBahar => advertiserType == 'bahar';

  // `jagah` na ho (ya khaali) to dono jagah — panel hamesha bharta hai, ye sirf bachav hai
  bool get lineMeDikhe => (jagah == null || jagah!.isEmpty) || jagah!.contains('line');
  bool get listMeDikhe => (jagah == null || jagah!.isEmpty) || jagah!.contains('list');
  bool get openMeDikhe => jagah?.contains('open') ?? false;
  bool get orderMeDikhe => jagah?.contains('order') ?? false;
  bool get isNotice => kism == 'notice';
  bool get hasButton => buttonType != null && buttonType != 'none' && (buttonValue ?? '').trim().isNotEmpty;

  AdvertisementModel({
    this.coverImage,
    this.createdAt,
    this.description,
    this.endDate,
    this.id,
    this.paymentStatus,
    this.priority,
    this.profileImage,
    this.showRating,
    this.showReview,
    this.startDate,
    this.status,
    this.title,
    this.type,
    this.vendorId,
    this.video,
    this.isPaused,
    this.updatedAt,
    this.canceledNote,
    this.pauseNote,
    this.advertiserType,
    this.businessName,
    this.buttonType,
    this.buttonValue,
    this.jagah,
    this.kism,
    this.ctaText,
    this.offerTag,
    this.skipAfter,
    this.capHours,
    this.openImage,
  });

  factory AdvertisementModel.fromJson(Map<String, dynamic> json) {
    return AdvertisementModel(
        coverImage: json['coverImage'],
        createdAt: json['createdAt'],
        description: json['description'],
        endDate: json['endDate'],
        id: json['id'],
        paymentStatus: json['paymentStatus'],
        priority: json['priority'],
        profileImage: json['profileImage'],
        showRating: json['showRating'],
        showReview: json['showReview'],
        startDate: json['startDate'],
        status: json['status'],
        title: json['title'],
        type: json['type'],
        vendorId: json['vendorId'],
        video: json['video'],
        isPaused: json['isPaused'],
        updatedAt: json['updatedAt'],
        canceledNote: json['canceledNote'],
        pauseNote: json['pauseNote'],
        advertiserType: json['advertiserType'],
        businessName: json['businessName'],
        buttonType: json['buttonType'],
        buttonValue: json['buttonValue']?.toString(),
        jagah: json['jagah'] is List ? (json['jagah'] as List).map((e) => e.toString()).toList() : null,
        kism: json['kism'],
        ctaText: json['ctaText'],
        offerTag: json['offerTag'],
        skipAfter: json['skipAfter'] is num ? (json['skipAfter'] as num).toInt() : null,
        capHours: json['capHours'] is num ? (json['capHours'] as num).toInt() : null,
        openImage: json['openImage']);
  }

  Map<String, dynamic> toJson() {
    return {
      'coverImage': coverImage,
      'createdAt': createdAt,
      'description': description,
      'endDate': endDate,
      'id': id,
      'paymentStatus': paymentStatus,
      'priority': priority,
      'profileImage': profileImage,
      'showRating': showRating,
      'showReview': showReview,
      'startDate': startDate,
      'status': status,
      'title': title,
      'type': type,
      'vendorId': vendorId,
      'video': video,
      'isPaused': isPaused,
      'updatedAt': updatedAt,
      'canceledNote': canceledNote,
      'pauseNote': pauseNote,
      'advertiserType': advertiserType,
      'businessName': businessName,
      'buttonType': buttonType,
      'buttonValue': buttonValue,
      'jagah': jagah,
      'kism': kism,
      'ctaText': ctaText,
      'offerTag': offerTag,
      'skipAfter': skipAfter,
      'capHours': capHours,
      'openImage': openImage,
    };
  }
}
