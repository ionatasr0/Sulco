class Station {
  final String id;
  final String name;
  final String url;
  final String info;
  final bool hls;
  final bool custom;
  final String logo;
  final String place;

  const Station({
    required this.id,
    required this.name,
    required this.url,
    this.info = '',
    this.hls = false,
    this.custom = false,
    this.logo = '',
    this.place = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'info': info,
        'hls': hls,
        'custom': custom,
        'logo': logo,
        'place': place,
      };

  factory Station.fromJson(Map<String, dynamic> j) => Station(
        id: j['id'] as String,
        name: j['name'] as String,
        url: j['url'] as String,
        info: j['info'] as String? ?? '',
        hls: j['hls'] as bool? ?? false,
        custom: j['custom'] as bool? ?? false,
        logo: j['logo'] as String? ?? '',
        place: j['place'] as String? ?? '',
      );
}
