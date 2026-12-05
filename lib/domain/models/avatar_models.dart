import 'package:flutter/material.dart';

enum AvatarGender {
  male('male', 'Male'),
  female('female', 'Female'),
  neutral('neutral', 'Neutral');

  const AvatarGender(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarGender fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue == normalized) return v;
    }
    return AvatarGender.neutral;
  }
}

enum AvatarHairStyle {
  shortCrop('shortCrop', 'Short Crop', [AvatarGender.male, AvatarGender.neutral]),
  spiky('spiky', 'Spiky', [AvatarGender.male, AvatarGender.neutral]),
  sidePart('sidePart', 'Side Part', [AvatarGender.male, AvatarGender.neutral, AvatarGender.female]),
  curly('curly', 'Curly', [AvatarGender.male, AvatarGender.female, AvatarGender.neutral]),
  buzz('buzz', 'Buzz Cut', [AvatarGender.male, AvatarGender.neutral]),
  longStraight('longStraight', 'Long Straight', [AvatarGender.female, AvatarGender.neutral]),
  wavyShoulder('wavyShoulder', 'Wavy', [AvatarGender.female, AvatarGender.neutral]),
  ponytail('ponytail', 'Ponytail', [AvatarGender.female, AvatarGender.neutral]),
  bob('bob', 'Classic Bob', [AvatarGender.female, AvatarGender.neutral]),
  bun('bun', 'Top Bun', [AvatarGender.female, AvatarGender.neutral]);

  const AvatarHairStyle(this.wireValue, this.displayLabel, this.suggestedGenders);
  final String wireValue;
  final String displayLabel;
  final List<AvatarGender> suggestedGenders;

  static AvatarHairStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized.toLowerCase()) return v;
    }
    return AvatarHairStyle.sidePart;
  }
}

enum AvatarShirtStyle {
  crewTee('crewTee', 'Crew T-Shirt'),
  collarPolo('collarPolo', 'Collar Polo'),
  hoodie('hoodie', 'Hoodie'),
  vNeck('vNeck', 'V-Neck Tee');

  const AvatarShirtStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarShirtStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarShirtStyle.crewTee;
  }
}

enum AvatarEyeStyle {
  classic('classic', 'Classic'),
  happy('happy', 'Happy'),
  relaxed('relaxed', 'Relaxed'),
  wink('wink', 'Wink');

  const AvatarEyeStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarEyeStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue == normalized) return v;
    }
    return AvatarEyeStyle.classic;
  }
}

enum AvatarMouthStyle {
  smile('smile', 'Smile'),
  grin('grin', 'Big Grin'),
  calm('calm', 'Calm'),
  smirk('smirk', 'Smirk');

  const AvatarMouthStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarMouthStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue == normalized) return v;
    }
    return AvatarMouthStyle.smile;
  }
}

enum AvatarAccessory {
  none('none', 'None'),
  glasses('glasses', 'Glasses'),
  roundGlasses('roundGlasses', 'Round Frames'),
  sunglasses('sunglasses', 'Sunglasses'),
  headphones('headphones', 'Headphones'),
  cap('cap', 'Cap');

  const AvatarAccessory(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarAccessory fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarAccessory.none;
  }
}

class AvatarColorOption {
  const AvatarColorOption(this.hex, this.label);
  final String hex;
  final String label;
}

class AvatarConfig {
  const AvatarConfig({
    required this.gender,
    required this.skinColor,
    required this.hairStyle,
    required this.hairColor,
    required this.shirtStyle,
    required this.shirtColor,
    this.eyeStyle = AvatarEyeStyle.classic,
    this.mouthStyle = AvatarMouthStyle.smile,
    this.accessory = AvatarAccessory.none,
    this.bgColor = '#E8F1FE',
  });

  final AvatarGender gender;
  final String skinColor;
  final AvatarHairStyle hairStyle;
  final String hairColor;
  final AvatarShirtStyle shirtStyle;
  final String shirtColor;
  final AvatarEyeStyle eyeStyle;
  final AvatarMouthStyle mouthStyle;
  final AvatarAccessory accessory;
  final String bgColor;

  static const AvatarConfig defaults = AvatarConfig(
    gender: AvatarGender.neutral,
    skinColor: '#E0A882',
    hairStyle: AvatarHairStyle.sidePart,
    hairColor: '#1A1D24',
    shirtStyle: AvatarShirtStyle.crewTee,
    shirtColor: '#0070F3',
    eyeStyle: AvatarEyeStyle.classic,
    mouthStyle: AvatarMouthStyle.smile,
    accessory: AvatarAccessory.none,
    bgColor: '#E8F1FE',
  );

  static const List<AvatarColorOption> skinPalette = [
    AvatarColorOption('#FAD6BF', 'Fair'),
    AvatarColorOption('#F0C0A0', 'Warm Ivory'),
    AvatarColorOption('#E0A882', 'Olive'),
    AvatarColorOption('#C88A60', 'Golden Tan'),
    AvatarColorOption('#A66D46', 'Caramel'),
    AvatarColorOption('#7F4E2E', 'Rich Brown'),
    AvatarColorOption('#57331D', 'Deep Espresso'),
  ];

  static const List<AvatarColorOption> hairPalette = [
    AvatarColorOption('#1A1D24', 'Jet Black'),
    AvatarColorOption('#3B261D', 'Espresso'),
    AvatarColorOption('#6B4226', 'Chestnut'),
    AvatarColorOption('#8C3B2B', 'Auburn'),
    AvatarColorOption('#C89238', 'Golden Blonde'),
    AvatarColorOption('#4F5666', 'Ash Slate'),
    AvatarColorOption('#8D99AE', 'Silver'),
    AvatarColorOption('#2563EB', 'Cobalt Blue'),
    AvatarColorOption('#BE185D', 'Berry Rose'),
  ];

  static const List<AvatarColorOption> shirtPalette = [
    AvatarColorOption('#0070F3', 'Samay Blue'),
    AvatarColorOption('#10B981', 'Emerald'),
    AvatarColorOption('#F97316', 'Tangerine'),
    AvatarColorOption('#8B5CF6', 'Violet'),
    AvatarColorOption('#E11D48', 'Crimson'),
    AvatarColorOption('#0F766E', 'Teal'),
    AvatarColorOption('#334155', 'Charcoal'),
    AvatarColorOption('#D97706', 'Amber'),
    AvatarColorOption('#0284C7', 'Sky Blue'),
    AvatarColorOption('#CBD5E1', 'Cloud Gray'),
  ];

  static const List<AvatarColorOption> bgPalette = [
    AvatarColorOption('#E8F1FE', 'Ice Blue'),
    AvatarColorOption('#ECFDF5', 'Mint'),
    AvatarColorOption('#FFF7ED', 'Peach'),
    AvatarColorOption('#F5F3FF', 'Lavender'),
    AvatarColorOption('#F0FDFA', 'Aqua'),
    AvatarColorOption('#FEF2F2', 'Blush'),
    AvatarColorOption('#F1F5F9', 'Slate Mist'),
  ];

  /// Deterministic FNV-1a starter demo avatar for newly created or uncustomized accounts.
  factory AvatarConfig.demoForSeed(String seed) {
    final clean = seed.trim().isEmpty ? 'samay-default' : seed.trim();
    var hash = 0x811c9dc5;
    for (final unit in clean.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }

    final gender = AvatarGender.values[hash % AvatarGender.values.length];
    final candidateHairs = AvatarHairStyle.values
        .where((h) => h.suggestedGenders.contains(gender))
        .toList();
    final hairStyle =
        candidateHairs[(hash >> 3) % candidateHairs.length];
    final skin = skinPalette[(hash >> 6) % skinPalette.length].hex;
    final hairColor = hairPalette[(hash >> 9) % 6].hex;
    final shirtStyle =
        AvatarShirtStyle.values[(hash >> 12) % AvatarShirtStyle.values.length];
    final shirtColor = shirtPalette[(hash >> 15) % 7].hex;
    final bgColor = bgPalette[(hash >> 18) % bgPalette.length].hex;
    final accessory =
        ((hash >> 21) % 5 == 0) ? AvatarAccessory.glasses : AvatarAccessory.none;

    return AvatarConfig(
      gender: gender,
      skinColor: skin,
      hairStyle: hairStyle,
      hairColor: hairColor,
      shirtStyle: shirtStyle,
      shirtColor: shirtColor,
      eyeStyle: AvatarEyeStyle.classic,
      mouthStyle: AvatarMouthStyle.smile,
      accessory: accessory,
      bgColor: bgColor,
    );
  }

  factory AvatarConfig.fromJson(dynamic raw, {String? fallbackSeed}) {
    if (raw is! Map || raw.isEmpty) {
      return fallbackSeed != null && fallbackSeed.trim().isNotEmpty
          ? AvatarConfig.demoForSeed(fallbackSeed)
          : defaults;
    }
    final map = Map<String, dynamic>.from(raw);
    final seedFallback = fallbackSeed != null && fallbackSeed.trim().isNotEmpty
        ? AvatarConfig.demoForSeed(fallbackSeed)
        : defaults;

    String pickHex(dynamic value, String fallbackHex) {
      final candidate = (value?.toString() ?? '').trim();
      if (RegExp(r'^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$').hasMatch(candidate)) {
        return candidate.toUpperCase();
      }
      return fallbackHex;
    }

    return AvatarConfig(
      gender: map['gender'] != null
          ? AvatarGender.fromWire(map['gender']?.toString())
          : seedFallback.gender,
      skinColor: pickHex(
        map['skinColor'] ?? map['skin_color'],
        seedFallback.skinColor,
      ),
      hairStyle: (map['hairStyle'] ?? map['hair_style']) != null
          ? AvatarHairStyle.fromWire(
              (map['hairStyle'] ?? map['hair_style'])?.toString(),
            )
          : seedFallback.hairStyle,
      hairColor: pickHex(
        map['hairColor'] ?? map['hair_color'],
        seedFallback.hairColor,
      ),
      shirtStyle: (map['shirtStyle'] ?? map['shirt_style']) != null
          ? AvatarShirtStyle.fromWire(
              (map['shirtStyle'] ?? map['shirt_style'])?.toString(),
            )
          : seedFallback.shirtStyle,
      shirtColor: pickHex(
        map['shirtColor'] ?? map['shirt_color'],
        seedFallback.shirtColor,
      ),
      eyeStyle: (map['eyeStyle'] ?? map['eye_style']) != null
          ? AvatarEyeStyle.fromWire(
              (map['eyeStyle'] ?? map['eye_style'])?.toString(),
            )
          : seedFallback.eyeStyle,
      mouthStyle: (map['mouthStyle'] ?? map['mouth_style']) != null
          ? AvatarMouthStyle.fromWire(
              (map['mouthStyle'] ?? map['mouth_style'])?.toString(),
            )
          : seedFallback.mouthStyle,
      accessory: map['accessory'] != null
          ? AvatarAccessory.fromWire(map['accessory']?.toString())
          : seedFallback.accessory,
      bgColor: pickHex(
        map['bgColor'] ?? map['bg_color'],
        seedFallback.bgColor,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'gender': gender.wireValue,
        'skinColor': skinColor,
        'hairStyle': hairStyle.wireValue,
        'hairColor': hairColor,
        'shirtStyle': shirtStyle.wireValue,
        'shirtColor': shirtColor,
        'eyeStyle': eyeStyle.wireValue,
        'mouthStyle': mouthStyle.wireValue,
        'accessory': accessory.wireValue,
        'bgColor': bgColor,
      };

  AvatarConfig copyWith({
    AvatarGender? gender,
    String? skinColor,
    AvatarHairStyle? hairStyle,
    String? hairColor,
    AvatarShirtStyle? shirtStyle,
    String? shirtColor,
    AvatarEyeStyle? eyeStyle,
    AvatarMouthStyle? mouthStyle,
    AvatarAccessory? accessory,
    String? bgColor,
  }) =>
      AvatarConfig(
        gender: gender ?? this.gender,
        skinColor: skinColor ?? this.skinColor,
        hairStyle: hairStyle ?? this.hairStyle,
        hairColor: hairColor ?? this.hairColor,
        shirtStyle: shirtStyle ?? this.shirtStyle,
        shirtColor: shirtColor ?? this.shirtColor,
        eyeStyle: eyeStyle ?? this.eyeStyle,
        mouthStyle: mouthStyle ?? this.mouthStyle,
        accessory: accessory ?? this.accessory,
        bgColor: bgColor ?? this.bgColor,
      );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AvatarConfig &&
        other.gender == gender &&
        other.skinColor.toUpperCase() == skinColor.toUpperCase() &&
        other.hairStyle == hairStyle &&
        other.hairColor.toUpperCase() == hairColor.toUpperCase() &&
        other.shirtStyle == shirtStyle &&
        other.shirtColor.toUpperCase() == shirtColor.toUpperCase() &&
        other.eyeStyle == eyeStyle &&
        other.mouthStyle == mouthStyle &&
        other.accessory == accessory &&
        other.bgColor.toUpperCase() == bgColor.toUpperCase();
  }

  @override
  int get hashCode => Object.hash(
        gender,
        skinColor.toUpperCase(),
        hairStyle,
        hairColor.toUpperCase(),
        shirtStyle,
        shirtColor.toUpperCase(),
        eyeStyle,
        mouthStyle,
        accessory,
        bgColor.toUpperCase(),
      );
}

Color parseAvatarHex(String rawHex, Color fallback) {
  final cleaned = rawHex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    final parsed = int.tryParse('FF$cleaned', radix: 16);
    if (parsed != null) return Color(parsed);
  } else if (cleaned.length == 8) {
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return fallback;
}
