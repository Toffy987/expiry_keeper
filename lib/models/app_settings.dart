import 'item.dart';

class AppSettings {
  AppSettings({
    Map<String, int>? leadDays,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.householdCode,
    this.memberName = 'ฉัน',
  }) : leadDays = leadDays ?? {};

  final Map<String, int> leadDays; // ระยะเตือนล่วงหน้าแยกตามหมวด
  int reminderHour;
  int reminderMinute;
  String? householdCode;
  String memberName;

  int leadDaysFor(ItemCategory c) => leadDays[c.name] ?? c.defaultLeadDays;

  Map<String, dynamic> toJson() => {
        'leadDays': leadDays,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'householdCode': householdCode,
        'memberName': memberName,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        leadDays: Map<String, int>.from((j['leadDays'] ?? {}) as Map),
        reminderHour: (j['reminderHour'] ?? 9) as int,
        reminderMinute: (j['reminderMinute'] ?? 0) as int,
        householdCode: j['householdCode'] as String?,
        memberName: (j['memberName'] ?? 'ฉัน') as String,
      );
}
