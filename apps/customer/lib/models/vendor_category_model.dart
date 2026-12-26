class VendorCategoryModel {
  List<dynamic>? reviewAttributes;
  String? photo;
  String? description;
  String? id;
  String? title;

  /// Category kis kram mein dikhe. Panel mein iska koi khaana nahi hai —
  /// ye 23 Aug 2026 ko script se likha gaya (jo category jitni zyada
  /// dukaanon mein hai, uska number utna chhota). Jinme ye nahi hai wo
  /// aakhir mein chali jaati hain.
  int? pvOrder;

  VendorCategoryModel({this.reviewAttributes, this.photo, this.description, this.id, this.title, this.pvOrder});

  VendorCategoryModel.fromJson(Map<String, dynamic> json) {
    reviewAttributes = json['review_attributes'] ?? [];
    photo = json['photo'] ?? "";
    description = json['description'] ?? '';
    id = json['id'] ?? "";
    title = json['title'] ?? "";
    pvOrder = json['pv_order'] is int ? json['pv_order'] : int.tryParse('${json['pv_order'] ?? ''}');
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['review_attributes'] = reviewAttributes;
    data['photo'] = photo;
    data['description'] = description;
    data['id'] = id;
    data['title'] = title;
    // `pv_order` app kabhi likhta nahi — sirf padhta hai. Isliye jaan-boojh
    // kar yahan nahi bheja, warna app ka `.set()` ise mita dega.
    return data;
  }
}
