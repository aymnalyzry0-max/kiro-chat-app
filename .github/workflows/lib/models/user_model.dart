class KiroUser {
  final String uid;
  final String name;
  final String kiroCode;

  const KiroUser({
    required this.uid,
    required this.name,
    required this.kiroCode,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'kiroCode': kiroCode,
    };
  }

  factory KiroUser.fromMap(Map<String, dynamic> map, {String? fallbackUid}) {
    return KiroUser(
      uid: (map['uid'] as String?) ?? fallbackUid ?? '',
      name: (map['name'] as String?) ?? 'مستخدم كيرو',
      kiroCode: (map['kiroCode'] as String?) ?? '',
    );
  }
}
