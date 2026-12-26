class Station {
  final String id;
  final String name;
  final String url;
  final String info;
  final bool hls;
  final bool custom;

  const Station({
    required this.id,
    required this.name,
    required this.url,
    this.info = '',
    this.hls = false,
    this.custom = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'info': info,
        'hls': hls,
        'custom': custom,
      };

  factory Station.fromJson(Map<String, dynamic> j) => Station(
        id: j['id'] as String,
        name: j['name'] as String,
        url: j['url'] as String,
        info: j['info'] as String? ?? '',
        hls: j['hls'] as bool? ?? false,
        custom: j['custom'] as bool? ?? false,
      );
}
