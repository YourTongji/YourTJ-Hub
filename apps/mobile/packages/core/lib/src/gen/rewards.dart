/// Private projections from the shared OpenAPI contract. Never cache these in
/// the offline page store or accept a client-selected account or grant price.
final class RewardProduct {
  RewardProduct.fromJson(Map<String, dynamic> json)
    : sku = json['sku'] as String,
      price = json['price'] as int,
      grantOnly = json['grantOnly'] as bool,
      owned = json['owned'] as bool,
      pending = json['pending'] as bool,
      available = json['available'] as bool;
  final String sku;
  final int price;
  final bool grantOnly, owned, pending, available;
}

final class CreditChange {
  CreditChange.fromJson(Map<String, dynamic> json)
    : day = json['day'] as String,
      kind = json['kind'] as String,
      delta = json['delta'] as int;
  final String day, kind;
  final int delta;
}

final class RewardWallet {
  RewardWallet.fromJson(Map<String, dynamic> json)
    : eligible = json['eligible'] as bool,
      paused = json['paused'] as bool,
      level = json['level'] as int,
      experience = json['experience'] as int,
      todayXp = json['todayXp'] as int,
      levelFloor = json['levelFloor'] as int,
      nextLevel = json['nextLevel'] as int,
      planLimit = json['planLimit'] as int,
      stickerLimit = json['stickerLimit'] as int,
      balance = json['balance'] as int,
      products = (json['products'] as List)
          .cast<Map<String, dynamic>>()
          .map(RewardProduct.fromJson)
          .toList(growable: false),
      movements = (json['movements'] as List)
          .cast<Map<String, dynamic>>()
          .map(CreditChange.fromJson)
          .toList(growable: false);
  final bool eligible, paused;
  final int level,
      experience,
      todayXp,
      levelFloor,
      nextLevel,
      planLimit,
      stickerLimit,
      balance;
  final List<RewardProduct> products;
  final List<CreditChange> movements;
}

final class RewardReceipt {
  const RewardReceipt(this.status);
  factory RewardReceipt.fromJson(Map<String, dynamic> json) =>
      RewardReceipt(json['status'] as String);
  final String status;
}
