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

enum AvatarFaceShape {
  balanced('balanced', 'Classic'),
  round('round', 'Round'),
  square('square', 'Defined'),
  heart('heart', 'Soft Taper');

  const AvatarFaceShape(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarFaceShape fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarFaceShape.balanced;
  }
}

enum AvatarHairStyle {
  shortCrop('shortCrop', 'Short Crop', [AvatarGender.male, AvatarGender.neutral]),
  spiky('spiky', 'Spiky', [AvatarGender.male, AvatarGender.neutral]),
  sidePart('sidePart', 'Side Part', [AvatarGender.male, AvatarGender.neutral, AvatarGender.female]),
  curtainBangs('curtainBangs', 'Curtains', [AvatarGender.male, AvatarGender.neutral, AvatarGender.female]),
  undercutFade('undercutFade', 'Fade Cut', [AvatarGender.male, AvatarGender.neutral]),
  curly('curly', 'Curly', [AvatarGender.male, AvatarGender.female, AvatarGender.neutral]),
  afro('afro', 'Afro Crown', [AvatarGender.male, AvatarGender.female, AvatarGender.neutral]),
  buzz('buzz', 'Buzz Cut', [AvatarGender.male, AvatarGender.neutral]),
  messyWaves('messyWaves', 'Messy Waves', [AvatarGender.male, AvatarGender.female, AvatarGender.neutral]),
  longStraight('longStraight', 'Long Straight', [AvatarGender.female, AvatarGender.neutral]),
  wavyShoulder('wavyShoulder', 'Wavy', [AvatarGender.female, AvatarGender.neutral]),
  ponytail('ponytail', 'Ponytail', [AvatarGender.female, AvatarGender.neutral]),
  twintails('twintails', 'Twintails', [AvatarGender.female, AvatarGender.neutral]),
  bob('bob', 'Classic Bob', [AvatarGender.female, AvatarGender.neutral]),
  bun('bun', 'Top Bun', [AvatarGender.female, AvatarGender.neutral]),
  braids('braids', 'Braids', [AvatarGender.female, AvatarGender.neutral, AvatarGender.male]),
  hijab('hijab', 'Hijab', [AvatarGender.female]),
  turban('turban', 'Turban', [AvatarGender.male, AvatarGender.neutral]);

  const AvatarHairStyle(this.wireValue, this.displayLabel, this.suggestedGenders);
  final String wireValue;
  final String displayLabel;
  final List<AvatarGender> suggestedGenders;

  bool get coversTopAndEars =>
      this == AvatarHairStyle.hijab || this == AvatarHairStyle.turban;

  bool get hasBackVolume => switch (this) {
        AvatarHairStyle.longStraight ||
        AvatarHairStyle.wavyShoulder ||
        AvatarHairStyle.ponytail ||
        AvatarHairStyle.twintails ||
        AvatarHairStyle.bob ||
        AvatarHairStyle.bun ||
        AvatarHairStyle.braids ||
        AvatarHairStyle.curly ||
        AvatarHairStyle.afro ||
        AvatarHairStyle.messyWaves ||
        AvatarHairStyle.hijab =>
          true,
        _ => false,
      };

  static AvatarHairStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarHairStyle.sidePart;
  }
}

enum AvatarShirtStyle {
  crewTee('crewTee', 'Crew T-Shirt'),
  collarPolo('collarPolo', 'Collar Polo'),
  hoodie('hoodie', 'Hoodie'),
  vNeck('vNeck', 'V-Neck Tee'),
  varsityJacket('varsityJacket', 'Varsity Jacket'),
  sweater('sweater', 'Cozy Sweater'),
  blazerTie('blazerTie', 'Blazer & Tie'),
  kurta('kurta', 'Mandarin Kurta');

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
  wink('wink', 'Wink'),
  focused('focused', 'Focused'),
  sparkle('sparkle', 'Bright');

  const AvatarEyeStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  bool get usesOpenIris =>
      this == AvatarEyeStyle.classic ||
      this == AvatarEyeStyle.focused ||
      this == AvatarEyeStyle.sparkle ||
      this == AvatarEyeStyle.wink;

  static AvatarEyeStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarEyeStyle.classic;
  }
}

enum AvatarEyebrowStyle {
  natural('natural', 'Natural'),
  thick('thick', 'Bold'),
  arched('arched', 'Arched'),
  straight('straight', 'Straight'),
  playfulRaised('playfulRaised', 'Raised');

  const AvatarEyebrowStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarEyebrowStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarEyebrowStyle.natural;
  }
}

enum AvatarNoseStyle {
  softCurve('softCurve', 'Soft Curve'),
  button('button', 'Button'),
  straight('straight', 'Classic'),
  wide('wide', 'Broad');

  const AvatarNoseStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarNoseStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarNoseStyle.softCurve;
  }
}

enum AvatarMouthStyle {
  smile('smile', 'Smile'),
  grin('grin', 'Big Grin'),
  laugh('laugh', 'Laugh'),
  calm('calm', 'Calm'),
  smirk('smirk', 'Smirk'),
  catSmile('catSmile', 'Playful'),
  whistle('whistle', 'Oh!');

  const AvatarMouthStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarMouthStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarMouthStyle.smile;
  }
}

enum AvatarCheekDetail {
  none('none', 'Clean'),
  softBlush('softBlush', 'Soft Blush'),
  freckles('freckles', 'Freckles'),
  dimples('dimples', 'Dimples'),
  beautyMark('beautyMark', 'Mole');

  const AvatarCheekDetail(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarCheekDetail fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarCheekDetail.softBlush;
  }
}

enum AvatarFacialHair {
  none('none', 'Clean Shaven'),
  stubble('stubble', 'Light Stubble'),
  mustache('mustache', 'Mustache'),
  goatee('goatee', 'Goatee'),
  boxedBeard('boxedBeard', 'Short Beard'),
  fullBeard('fullBeard', 'Full Beard');

  const AvatarFacialHair(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarFacialHair fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarFacialHair.none;
  }
}

enum AvatarEyewear {
  none('none', 'None'),
  rectGlasses('rectGlasses', 'Square Frames'),
  roundGlasses('roundGlasses', 'Round Frames'),
  catEyeGlasses('catEyeGlasses', 'Cat-Eye'),
  sunglasses('sunglasses', 'Wayfarer'),
  aviators('aviators', 'Aviators');

  const AvatarEyewear(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarEyewear fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarEyewear.none;
  }
}

enum AvatarHeadwear {
  none('none', 'None'),
  cap('cap', 'Baseball Cap'),
  beanie('beanie', 'Knit Beanie'),
  headband('headband', 'Headband'),
  gradCap('gradCap', 'Grad Cap'),
  bucketHat('bucketHat', 'Bucket Hat');

  const AvatarHeadwear(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarHeadwear fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarHeadwear.none;
  }
}

enum AvatarEarwear {
  none('none', 'None'),
  headphones('headphones', 'Headphones'),
  studEarrings('studEarrings', 'Studs'),
  goldHoops('goldHoops', 'Hoops'),
  earbuds('earbuds', 'Earbuds');

  const AvatarEarwear(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarEarwear fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarEarwear.none;
  }
}

enum AvatarBgStyle {
  softGlow('softGlow', 'Soft Glow'),
  radialDual('radialDual', 'Dual Gradient'),
  diagonalSplit('diagonalSplit', 'Split Angle'),
  polkaDots('polkaDots', 'Polka Dots'),
  campusGrid('campusGrid', 'Grid Pattern');

  const AvatarBgStyle(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AvatarBgStyle fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue.toLowerCase() == normalized) return v;
    }
    return AvatarBgStyle.softGlow;
  }
}

/// Legacy single-slot enum preserved for backward compatibility with v1.0.18 callers/tests.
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

class AvatarLookPreset {
  const AvatarLookPreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.config,
  });

  final String id;
  final String label;
  final String subtitle;
  final AvatarConfig config;
}

class AvatarConfig {
  const AvatarConfig({
    required this.gender,
    required this.skinColor,
    required this.hairStyle,
    required this.hairColor,
    required this.shirtStyle,
    required this.shirtColor,
    this.faceShape = AvatarFaceShape.balanced,
    this.hairHighlightColor = '',
    this.eyeStyle = AvatarEyeStyle.classic,
    this.eyeColor = '#1E293B',
    this.eyebrowStyle = AvatarEyebrowStyle.natural,
    this.noseStyle = AvatarNoseStyle.softCurve,
    this.mouthStyle = AvatarMouthStyle.smile,
    this.cheekDetail = AvatarCheekDetail.softBlush,
    this.facialHair = AvatarFacialHair.none,
    this.facialHairColor = '',
    this.shirtAccentColor = '',
    this.eyewear = AvatarEyewear.none,
    this.eyewearColor = '#1E293B',
    this.headwear = AvatarHeadwear.none,
    this.headwearColor = '',
    this.earwear = AvatarEarwear.none,
    this.bgStyle = AvatarBgStyle.softGlow,
    this.bgColor = '#E8F1FE',
    this.bgSecondaryColor = '',
  });

  final AvatarGender gender;
  final AvatarFaceShape faceShape;
  final String skinColor;
  final AvatarHairStyle hairStyle;
  final String hairColor;
  final String hairHighlightColor;
  final AvatarShirtStyle shirtStyle;
  final String shirtColor;
  final String shirtAccentColor;
  final AvatarEyeStyle eyeStyle;
  final String eyeColor;
  final AvatarEyebrowStyle eyebrowStyle;
  final AvatarNoseStyle noseStyle;
  final AvatarMouthStyle mouthStyle;
  final AvatarCheekDetail cheekDetail;
  final AvatarFacialHair facialHair;
  final String facialHairColor;
  final AvatarEyewear eyewear;
  final String eyewearColor;
  final AvatarHeadwear headwear;
  final String headwearColor;
  final AvatarEarwear earwear;
  final AvatarBgStyle bgStyle;
  final String bgColor;
  final String bgSecondaryColor;

  /// Legacy single-slot view for compatibility with v1.0.18 tests/APIs.
  AvatarAccessory get accessory {
    if (eyewear == AvatarEyewear.rectGlasses) return AvatarAccessory.glasses;
    if (eyewear == AvatarEyewear.roundGlasses) return AvatarAccessory.roundGlasses;
    if (eyewear == AvatarEyewear.sunglasses || eyewear == AvatarEyewear.aviators) {
      return AvatarAccessory.sunglasses;
    }
    if (earwear == AvatarEarwear.headphones) return AvatarAccessory.headphones;
    if (headwear == AvatarHeadwear.cap) return AvatarAccessory.cap;
    return AvatarAccessory.none;
  }

  static const AvatarConfig defaults = AvatarConfig(
    gender: AvatarGender.neutral,
    faceShape: AvatarFaceShape.balanced,
    skinColor: '#E0A882',
    hairStyle: AvatarHairStyle.sidePart,
    hairColor: '#1A1D24',
    shirtStyle: AvatarShirtStyle.crewTee,
    shirtColor: '#0070F3',
    eyeStyle: AvatarEyeStyle.classic,
    eyeColor: '#1E293B',
    eyebrowStyle: AvatarEyebrowStyle.natural,
    noseStyle: AvatarNoseStyle.softCurve,
    mouthStyle: AvatarMouthStyle.smile,
    cheekDetail: AvatarCheekDetail.softBlush,
    facialHair: AvatarFacialHair.none,
    eyewear: AvatarEyewear.none,
    headwear: AvatarHeadwear.none,
    earwear: AvatarEarwear.none,
    bgStyle: AvatarBgStyle.softGlow,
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
    AvatarColorOption('#3E2212', 'Ebony'),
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
    AvatarColorOption('#7C3AED', 'Electric Lilac'),
    AvatarColorOption('#0D9488', 'Mint Teal'),
  ];

  static const List<AvatarColorOption> eyePalette = [
    AvatarColorOption('#1E293B', 'Obsidian'),
    AvatarColorOption('#4A2C18', 'Dark Brown'),
    AvatarColorOption('#78522E', 'Hazel'),
    AvatarColorOption('#B45309', 'Amber'),
    AvatarColorOption('#1D4ED8', 'Sapphire'),
    AvatarColorOption('#047857', 'Emerald'),
    AvatarColorOption('#475569', 'Steel Gray'),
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
    AvatarColorOption('#1E1B4B', 'Midnight'),
    AvatarColorOption('#F43F5E', 'Coral'),
  ];

  static const List<AvatarColorOption> eyewearPalette = [
    AvatarColorOption('#1E293B', 'Matte Black'),
    AvatarColorOption('#64748B', 'Silver Frame'),
    AvatarColorOption('#B45309', 'Tortoise Gold'),
    AvatarColorOption('#0070F3', 'Cobalt'),
    AvatarColorOption('#BE185D', 'Rose Berry'),
    AvatarColorOption('#F8FAFC', 'Chalk White'),
  ];

  static const List<AvatarColorOption> bgPalette = [
    AvatarColorOption('#E8F1FE', 'Ice Blue'),
    AvatarColorOption('#ECFDF5', 'Mint'),
    AvatarColorOption('#FFF7ED', 'Peach'),
    AvatarColorOption('#F5F3FF', 'Lavender'),
    AvatarColorOption('#F0FDFA', 'Aqua'),
    AvatarColorOption('#FEF2F2', 'Blush'),
    AvatarColorOption('#F1F5F9', 'Slate Mist'),
    AvatarColorOption('#FEF3C7', 'Warm Sun'),
    AvatarColorOption('#1E293B', 'Midnight'),
  ];

  static const List<AvatarLookPreset> presets = [
    AvatarLookPreset(
      id: 'campus_classic',
      label: 'Campus Classic',
      subtitle: 'Clean polo & frames',
      config: AvatarConfig(
        gender: AvatarGender.neutral,
        faceShape: AvatarFaceShape.balanced,
        skinColor: '#E0A882',
        hairStyle: AvatarHairStyle.curtainBangs,
        hairColor: '#1A1D24',
        shirtStyle: AvatarShirtStyle.collarPolo,
        shirtColor: '#0070F3',
        shirtAccentColor: '#FFFFFF',
        eyeStyle: AvatarEyeStyle.classic,
        eyeColor: '#4A2C18',
        eyebrowStyle: AvatarEyebrowStyle.natural,
        mouthStyle: AvatarMouthStyle.smile,
        eyewear: AvatarEyewear.rectGlasses,
        bgStyle: AvatarBgStyle.softGlow,
        bgColor: '#E8F1FE',
      ),
    ),
    AvatarLookPreset(
      id: 'night_coder',
      label: 'Night Coder',
      subtitle: 'Hoodie + headphones',
      config: AvatarConfig(
        gender: AvatarGender.male,
        faceShape: AvatarFaceShape.square,
        skinColor: '#C88A60',
        hairStyle: AvatarHairStyle.messyWaves,
        hairColor: '#1A1D24',
        shirtStyle: AvatarShirtStyle.hoodie,
        shirtColor: '#334155',
        shirtAccentColor: '#38BDF8',
        eyeStyle: AvatarEyeStyle.focused,
        eyeColor: '#1E293B',
        facialHair: AvatarFacialHair.stubble,
        eyewear: AvatarEyewear.roundGlasses,
        earwear: AvatarEarwear.headphones,
        bgStyle: AvatarBgStyle.campusGrid,
        bgColor: '#1E293B',
        bgSecondaryColor: '#334155',
      ),
    ),
    AvatarLookPreset(
      id: 'cozy_study',
      label: 'Cozy Study',
      subtitle: 'Sweater & round specs',
      config: AvatarConfig(
        gender: AvatarGender.female,
        faceShape: AvatarFaceShape.heart,
        skinColor: '#FAD6BF',
        hairStyle: AvatarHairStyle.wavyShoulder,
        hairColor: '#6B4226',
        hairHighlightColor: '#C89238',
        shirtStyle: AvatarShirtStyle.sweater,
        shirtColor: '#8B5CF6',
        shirtAccentColor: '#F5F3FF',
        eyeStyle: AvatarEyeStyle.sparkle,
        eyeColor: '#78522E',
        cheekDetail: AvatarCheekDetail.freckles,
        mouthStyle: AvatarMouthStyle.smile,
        eyewear: AvatarEyewear.roundGlasses,
        eyewearColor: '#B45309',
        earwear: AvatarEarwear.studEarrings,
        bgStyle: AvatarBgStyle.polkaDots,
        bgColor: '#F5F3FF',
        bgSecondaryColor: '#DDD6FE',
      ),
    ),
    AvatarLookPreset(
      id: 'varsity_vibe',
      label: 'Varsity Sport',
      subtitle: 'Cap & varsity jacket',
      config: AvatarConfig(
        gender: AvatarGender.male,
        faceShape: AvatarFaceShape.balanced,
        skinColor: '#A66D46',
        hairStyle: AvatarHairStyle.undercutFade,
        hairColor: '#1A1D24',
        shirtStyle: AvatarShirtStyle.varsityJacket,
        shirtColor: '#E11D48',
        shirtAccentColor: '#F8FAFC',
        eyeStyle: AvatarEyeStyle.wink,
        eyeColor: '#4A2C18',
        mouthStyle: AvatarMouthStyle.grin,
        headwear: AvatarHeadwear.cap,
        headwearColor: '#1E293B',
        earwear: AvatarEarwear.earbuds,
        bgStyle: AvatarBgStyle.diagonalSplit,
        bgColor: '#FEF2F2',
        bgSecondaryColor: '#FECDD3',
      ),
    ),
    AvatarLookPreset(
      id: 'grad_scholar',
      label: 'Honor Roll',
      subtitle: 'Blazer & grad cap',
      config: AvatarConfig(
        gender: AvatarGender.female,
        faceShape: AvatarFaceShape.balanced,
        skinColor: '#7F4E2E',
        hairStyle: AvatarHairStyle.braids,
        hairColor: '#1A1D24',
        shirtStyle: AvatarShirtStyle.blazerTie,
        shirtColor: '#1E1B4B',
        shirtAccentColor: '#0070F3',
        eyeStyle: AvatarEyeStyle.happy,
        mouthStyle: AvatarMouthStyle.laugh,
        headwear: AvatarHeadwear.gradCap,
        headwearColor: '#0F172A',
        earwear: AvatarEarwear.goldHoops,
        bgStyle: AvatarBgStyle.radialDual,
        bgColor: '#FEF3C7',
        bgSecondaryColor: '#FFF7ED',
      ),
    ),
    AvatarLookPreset(
      id: 'cool_shades',
      label: 'Weekend Chill',
      subtitle: 'Aviators & beanie',
      config: AvatarConfig(
        gender: AvatarGender.neutral,
        faceShape: AvatarFaceShape.round,
        skinColor: '#F0C0A0',
        hairStyle: AvatarHairStyle.curtainBangs,
        hairColor: '#8C3B2B',
        shirtStyle: AvatarShirtStyle.hoodie,
        shirtColor: '#0F766E',
        shirtAccentColor: '#99F6E4',
        eyeStyle: AvatarEyeStyle.relaxed,
        mouthStyle: AvatarMouthStyle.smirk,
        eyewear: AvatarEyewear.aviators,
        eyewearColor: '#B45309',
        headwear: AvatarHeadwear.beanie,
        headwearColor: '#D97706',
        bgStyle: AvatarBgStyle.radialDual,
        bgColor: '#ECFDF5',
        bgSecondaryColor: '#A7F3D0',
      ),
    ),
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
        .where((h) => h.suggestedGenders.contains(gender) && !h.coversTopAndEars)
        .toList();
    final hairStyle =
        candidateHairs[(hash >> 3) % candidateHairs.length];
    final skin = skinPalette[(hash >> 6) % 7].hex;
    final hairColor = hairPalette[(hash >> 9) % 6].hex;
    final shirtStyle =
        AvatarShirtStyle.values[(hash >> 12) % 4];
    final shirtColor = shirtPalette[(hash >> 15) % 7].hex;
    final bgColor = bgPalette[(hash >> 18) % 5].hex;
    final eyewear = ((hash >> 21) % 5 == 0)
        ? AvatarEyewear.rectGlasses
        : AvatarEyewear.none;

    return AvatarConfig(
      gender: gender,
      faceShape: AvatarFaceShape.balanced,
      skinColor: skin,
      hairStyle: hairStyle,
      hairColor: hairColor,
      shirtStyle: shirtStyle,
      shirtColor: shirtColor,
      eyeStyle: AvatarEyeStyle.classic,
      eyeColor: '#1E293B',
      eyebrowStyle: AvatarEyebrowStyle.natural,
      noseStyle: AvatarNoseStyle.softCurve,
      mouthStyle: AvatarMouthStyle.smile,
      cheekDetail: AvatarCheekDetail.softBlush,
      facialHair: AvatarFacialHair.none,
      eyewear: eyewear,
      headwear: AvatarHeadwear.none,
      earwear: AvatarEarwear.none,
      bgStyle: AvatarBgStyle.softGlow,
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

    String pickOptionalHex(dynamic value) {
      final candidate = (value?.toString() ?? '').trim();
      if (RegExp(r'^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$').hasMatch(candidate)) {
        return candidate.toUpperCase();
      }
      return '';
    }

    // Read multi-slot accessories with seamless fallback from legacy v1 `accessory` key.
    final legacyAcc = map['accessory'] != null
        ? AvatarAccessory.fromWire(map['accessory']?.toString())
        : null;

    var eyewear = map['eyewear'] != null
        ? AvatarEyewear.fromWire(map['eyewear']?.toString())
        : seedFallback.eyewear;
    var headwear = map['headwear'] != null
        ? AvatarHeadwear.fromWire(map['headwear']?.toString())
        : seedFallback.headwear;
    var earwear = map['earwear'] != null
        ? AvatarEarwear.fromWire(map['earwear']?.toString())
        : seedFallback.earwear;

    if (legacyAcc != null &&
        map['eyewear'] == null &&
        map['headwear'] == null &&
        map['earwear'] == null) {
      switch (legacyAcc) {
        case AvatarAccessory.none:
          eyewear = AvatarEyewear.none;
          headwear = AvatarHeadwear.none;
          earwear = AvatarEarwear.none;
        case AvatarAccessory.glasses:
          eyewear = AvatarEyewear.rectGlasses;
        case AvatarAccessory.roundGlasses:
          eyewear = AvatarEyewear.roundGlasses;
        case AvatarAccessory.sunglasses:
          eyewear = AvatarEyewear.sunglasses;
        case AvatarAccessory.headphones:
          earwear = AvatarEarwear.headphones;
        case AvatarAccessory.cap:
          headwear = AvatarHeadwear.cap;
      }
    }

    return AvatarConfig(
      gender: map['gender'] != null
          ? AvatarGender.fromWire(map['gender']?.toString())
          : seedFallback.gender,
      faceShape: (map['faceShape'] ?? map['face_shape']) != null
          ? AvatarFaceShape.fromWire(
              (map['faceShape'] ?? map['face_shape'])?.toString(),
            )
          : seedFallback.faceShape,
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
      hairHighlightColor: pickOptionalHex(
        map['hairHighlightColor'] ?? map['hair_highlight_color'],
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
      shirtAccentColor: pickOptionalHex(
        map['shirtAccentColor'] ?? map['shirt_accent_color'],
      ),
      eyeStyle: (map['eyeStyle'] ?? map['eye_style']) != null
          ? AvatarEyeStyle.fromWire(
              (map['eyeStyle'] ?? map['eye_style'])?.toString(),
            )
          : seedFallback.eyeStyle,
      eyeColor: pickHex(
        map['eyeColor'] ?? map['eye_color'],
        seedFallback.eyeColor,
      ),
      eyebrowStyle: (map['eyebrowStyle'] ?? map['eyebrow_style']) != null
          ? AvatarEyebrowStyle.fromWire(
              (map['eyebrowStyle'] ?? map['eyebrow_style'])?.toString(),
            )
          : seedFallback.eyebrowStyle,
      noseStyle: (map['noseStyle'] ?? map['nose_style']) != null
          ? AvatarNoseStyle.fromWire(
              (map['noseStyle'] ?? map['nose_style'])?.toString(),
            )
          : seedFallback.noseStyle,
      mouthStyle: (map['mouthStyle'] ?? map['mouth_style']) != null
          ? AvatarMouthStyle.fromWire(
              (map['mouthStyle'] ?? map['mouth_style'])?.toString(),
            )
          : seedFallback.mouthStyle,
      cheekDetail: (map['cheekDetail'] ?? map['cheek_detail']) != null
          ? AvatarCheekDetail.fromWire(
              (map['cheekDetail'] ?? map['cheek_detail'])?.toString(),
            )
          : seedFallback.cheekDetail,
      facialHair: (map['facialHair'] ?? map['facial_hair']) != null
          ? AvatarFacialHair.fromWire(
              (map['facialHair'] ?? map['facial_hair'])?.toString(),
            )
          : seedFallback.facialHair,
      facialHairColor: pickOptionalHex(
        map['facialHairColor'] ?? map['facial_hair_color'],
      ),
      eyewear: eyewear,
      eyewearColor: pickHex(
        map['eyewearColor'] ?? map['eyewear_color'],
        seedFallback.eyewearColor,
      ),
      headwear: headwear,
      headwearColor: pickOptionalHex(
        map['headwearColor'] ?? map['headwear_color'],
      ),
      earwear: earwear,
      bgStyle: (map['bgStyle'] ?? map['bg_style']) != null
          ? AvatarBgStyle.fromWire(
              (map['bgStyle'] ?? map['bg_style'])?.toString(),
            )
          : seedFallback.bgStyle,
      bgColor: pickHex(
        map['bgColor'] ?? map['bg_color'],
        seedFallback.bgColor,
      ),
      bgSecondaryColor: pickOptionalHex(
        map['bgSecondaryColor'] ?? map['bg_secondary_color'],
      ),
    );
  }

  /// Compact JSON payload (< 800 bytes) compliant with Postgres `pg_column_size <= 4096`.
  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'v': 2,
      'gender': gender.wireValue,
      'skinColor': skinColor,
      'hairStyle': hairStyle.wireValue,
      'hairColor': hairColor,
      'shirtStyle': shirtStyle.wireValue,
      'shirtColor': shirtColor,
      'eyeStyle': eyeStyle.wireValue,
      'mouthStyle': mouthStyle.wireValue,
      'bgColor': bgColor,
    };
    if (faceShape != AvatarFaceShape.balanced) {
      map['faceShape'] = faceShape.wireValue;
    }
    if (hairHighlightColor.isNotEmpty) {
      map['hairHighlightColor'] = hairHighlightColor;
    }
    if (shirtAccentColor.isNotEmpty) {
      map['shirtAccentColor'] = shirtAccentColor;
    }
    if (eyeColor.toUpperCase() != '#1E293B') {
      map['eyeColor'] = eyeColor;
    }
    if (eyebrowStyle != AvatarEyebrowStyle.natural) {
      map['eyebrowStyle'] = eyebrowStyle.wireValue;
    }
    if (noseStyle != AvatarNoseStyle.softCurve) {
      map['noseStyle'] = noseStyle.wireValue;
    }
    if (cheekDetail != AvatarCheekDetail.softBlush) {
      map['cheekDetail'] = cheekDetail.wireValue;
    }
    if (facialHair != AvatarFacialHair.none) {
      map['facialHair'] = facialHair.wireValue;
    }
    if (facialHairColor.isNotEmpty) {
      map['facialHairColor'] = facialHairColor;
    }
    if (eyewear != AvatarEyewear.none) {
      map['eyewear'] = eyewear.wireValue;
    }
    if (eyewearColor.toUpperCase() != '#1E293B') {
      map['eyewearColor'] = eyewearColor;
    }
    if (headwear != AvatarHeadwear.none) {
      map['headwear'] = headwear.wireValue;
    }
    if (headwearColor.isNotEmpty) {
      map['headwearColor'] = headwearColor;
    }
    if (earwear != AvatarEarwear.none) {
      map['earwear'] = earwear.wireValue;
    }
    if (bgStyle != AvatarBgStyle.softGlow) {
      map['bgStyle'] = bgStyle.wireValue;
    }
    if (bgSecondaryColor.isNotEmpty) {
      map['bgSecondaryColor'] = bgSecondaryColor;
    }
    return map;
  }

  AvatarConfig copyWith({
    AvatarGender? gender,
    AvatarFaceShape? faceShape,
    String? skinColor,
    AvatarHairStyle? hairStyle,
    String? hairColor,
    String? hairHighlightColor,
    AvatarShirtStyle? shirtStyle,
    String? shirtColor,
    String? shirtAccentColor,
    AvatarEyeStyle? eyeStyle,
    String? eyeColor,
    AvatarEyebrowStyle? eyebrowStyle,
    AvatarNoseStyle? noseStyle,
    AvatarMouthStyle? mouthStyle,
    AvatarCheekDetail? cheekDetail,
    AvatarFacialHair? facialHair,
    String? facialHairColor,
    AvatarEyewear? eyewear,
    String? eyewearColor,
    AvatarHeadwear? headwear,
    String? headwearColor,
    AvatarEarwear? earwear,
    AvatarBgStyle? bgStyle,
    String? bgColor,
    String? bgSecondaryColor,
    AvatarAccessory? accessory,
  }) {
    var nextEyewear = eyewear ?? this.eyewear;
    var nextHeadwear = headwear ?? this.headwear;
    var nextEarwear = earwear ?? this.earwear;

    if (accessory != null) {
      switch (accessory) {
        case AvatarAccessory.none:
          nextEyewear = AvatarEyewear.none;
          nextHeadwear = AvatarHeadwear.none;
          nextEarwear = AvatarEarwear.none;
        case AvatarAccessory.glasses:
          nextEyewear = AvatarEyewear.rectGlasses;
        case AvatarAccessory.roundGlasses:
          nextEyewear = AvatarEyewear.roundGlasses;
        case AvatarAccessory.sunglasses:
          nextEyewear = AvatarEyewear.sunglasses;
        case AvatarAccessory.headphones:
          nextEarwear = AvatarEarwear.headphones;
        case AvatarAccessory.cap:
          nextHeadwear = AvatarHeadwear.cap;
      }
    }

    return AvatarConfig(
      gender: gender ?? this.gender,
      faceShape: faceShape ?? this.faceShape,
      skinColor: skinColor ?? this.skinColor,
      hairStyle: hairStyle ?? this.hairStyle,
      hairColor: hairColor ?? this.hairColor,
      hairHighlightColor: hairHighlightColor ?? this.hairHighlightColor,
      shirtStyle: shirtStyle ?? this.shirtStyle,
      shirtColor: shirtColor ?? this.shirtColor,
      shirtAccentColor: shirtAccentColor ?? this.shirtAccentColor,
      eyeStyle: eyeStyle ?? this.eyeStyle,
      eyeColor: eyeColor ?? this.eyeColor,
      eyebrowStyle: eyebrowStyle ?? this.eyebrowStyle,
      noseStyle: noseStyle ?? this.noseStyle,
      mouthStyle: mouthStyle ?? this.mouthStyle,
      cheekDetail: cheekDetail ?? this.cheekDetail,
      facialHair: facialHair ?? this.facialHair,
      facialHairColor: facialHairColor ?? this.facialHairColor,
      eyewear: nextEyewear,
      eyewearColor: eyewearColor ?? this.eyewearColor,
      headwear: nextHeadwear,
      headwearColor: headwearColor ?? this.headwearColor,
      earwear: nextEarwear,
      bgStyle: bgStyle ?? this.bgStyle,
      bgColor: bgColor ?? this.bgColor,
      bgSecondaryColor: bgSecondaryColor ?? this.bgSecondaryColor,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AvatarConfig &&
        other.gender == gender &&
        other.faceShape == faceShape &&
        other.skinColor.toUpperCase() == skinColor.toUpperCase() &&
        other.hairStyle == hairStyle &&
        other.hairColor.toUpperCase() == hairColor.toUpperCase() &&
        other.hairHighlightColor.toUpperCase() ==
            hairHighlightColor.toUpperCase() &&
        other.shirtStyle == shirtStyle &&
        other.shirtColor.toUpperCase() == shirtColor.toUpperCase() &&
        other.shirtAccentColor.toUpperCase() ==
            shirtAccentColor.toUpperCase() &&
        other.eyeStyle == eyeStyle &&
        other.eyeColor.toUpperCase() == eyeColor.toUpperCase() &&
        other.eyebrowStyle == eyebrowStyle &&
        other.noseStyle == noseStyle &&
        other.mouthStyle == mouthStyle &&
        other.cheekDetail == cheekDetail &&
        other.facialHair == facialHair &&
        other.facialHairColor.toUpperCase() == facialHairColor.toUpperCase() &&
        other.eyewear == eyewear &&
        other.eyewearColor.toUpperCase() == eyewearColor.toUpperCase() &&
        other.headwear == headwear &&
        other.headwearColor.toUpperCase() == headwearColor.toUpperCase() &&
        other.earwear == earwear &&
        other.bgStyle == bgStyle &&
        other.bgColor.toUpperCase() == bgColor.toUpperCase() &&
        other.bgSecondaryColor.toUpperCase() == bgSecondaryColor.toUpperCase();
  }

  @override
  int get hashCode => Object.hashAll([
        gender,
        faceShape,
        skinColor.toUpperCase(),
        hairStyle,
        hairColor.toUpperCase(),
        hairHighlightColor.toUpperCase(),
        shirtStyle,
        shirtColor.toUpperCase(),
        shirtAccentColor.toUpperCase(),
        eyeStyle,
        eyeColor.toUpperCase(),
        eyebrowStyle,
        noseStyle,
        mouthStyle,
        cheekDetail,
        facialHair,
        facialHairColor.toUpperCase(),
        eyewear,
        eyewearColor.toUpperCase(),
        headwear,
        headwearColor.toUpperCase(),
        earwear,
        bgStyle,
        bgColor.toUpperCase(),
        bgSecondaryColor.toUpperCase(),
      ]);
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
