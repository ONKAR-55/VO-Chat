class DeviceInfo {
  final String id;
  final String identifier;
  final String name;
  final String platform;
  final bool isActive;
  final bool isCurrentDevice;
  final DateTime? lastSeenAt;
  final DateTime? createdAt;

  const DeviceInfo({
    required this.id,
    required this.identifier,
    required this.name,
    required this.platform,
    required this.isActive,
    required this.isCurrentDevice,
    this.lastSeenAt,
    this.createdAt,
  });

  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    return DeviceInfo(
      id: json['id'] as String,
      identifier: json['identifier'] as String,
      name: json['name'] as String,
      platform: json['platform'] as String,
      isActive: json['isActive'] as bool? ?? true,
      isCurrentDevice: json['isCurrentDevice'] as bool? ?? false,
      lastSeenAt: json['lastSeenAt'] != null ? DateTime.tryParse(json['lastSeenAt'] as String) : null,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'] as String) : null,
    );
  }
}
