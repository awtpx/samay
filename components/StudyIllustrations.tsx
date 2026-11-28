import React, { useEffect, useRef } from 'react';
import { Animated, Easing, ViewStyle } from 'react-native';
import Svg, {
  Circle,
  Ellipse,
  Path,
  Rect,
} from 'react-native-svg';
import { useApp } from '@/context/AppContext';

export function AnimatedFloatView({
  children,
  distance = 4,
  duration = 2400,
  style,
}: {
  children: React.ReactNode;
  distance?: number;
  duration?: number;
  style?: ViewStyle;
}) {
  const floatVal = useRef(new Animated.Value(0)).current;

  useEffect(() => {
    const loop = Animated.loop(
      Animated.sequence([
        Animated.timing(floatVal, {
          toValue: 1,
          duration: duration / 2,
          easing: Easing.inOut(Easing.sin),
          useNativeDriver: true,
        }),
        Animated.timing(floatVal, {
          toValue: 0,
          duration: duration / 2,
          easing: Easing.inOut(Easing.sin),
          useNativeDriver: true,
        }),
      ])
    );
    loop.start();
    return () => loop.stop();
  }, [duration, floatVal]);

  const translateY = floatVal.interpolate({
    inputRange: [0, 1],
    outputRange: [0, -distance],
  });

  return (
    <Animated.View style={[style, { transform: [{ translateY }] }]}>
      {children}
    </Animated.View>
  );
}

/**
 * Cheerful graduation-capped cartoon owl buddy holding a mini book.
 * Renders crisply from vector SVG (< 2KB) for instant low-RAM performance.
 */
export function CartoonStudyOwl({
  size = 86,
  invertedOnHero = false,
}: {
  size?: number;
  invertedOnHero?: boolean;
}) {
  const { tokens } = useApp();
  const bodyColor = invertedOnHero
    ? '#1E293B'
    : tokens.mode === 'dark'
      ? '#1E4EA8'
      : tokens.accent;
  const bellyColor = invertedOnHero ? '#F8FAFC' : tokens.surface;
  const capColor = invertedOnHero ? '#0F172A' : '#0B1224';
  const tasselColor = '#FACC15';
  const beakColor = '#F59E0B';

  return (
    <AnimatedFloatView distance={4} duration={2600}>
      <Svg width={size} height={size} viewBox="0 0 96 96">
        {/* Soft background aura */}
        <Circle
          cx="48"
          cy="54"
          r="34"
          fill={invertedOnHero ? 'rgba(255,255,255,0.22)' : tokens.accentSoft}
        />

        {/* Owl body */}
        <Ellipse cx="48" cy="56" rx="24" ry="26" fill={bodyColor} />
        {/* Wings */}
        <Ellipse
          cx="25"
          cy="58"
          rx="7"
          ry="14"
          transform="rotate(-14 25 58)"
          fill={bodyColor}
        />
        <Ellipse
          cx="71"
          cy="58"
          rx="7"
          ry="14"
          transform="rotate(14 71 58)"
          fill={bodyColor}
        />
        {/* Belly */}
        <Ellipse cx="48" cy="63" rx="15" ry="15" fill={bellyColor} />

        {/* Big friendly eyes */}
        <Circle cx="39" cy="46" r="8.5" fill="#FFFFFF" />
        <Circle cx="57" cy="46" r="8.5" fill="#FFFFFF" />
        <Circle cx="40" cy="46" r="4.2" fill="#0F172A" />
        <Circle cx="56" cy="46" r="4.2" fill="#0F172A" />
        <Circle cx="41.5" cy="44.2" r="1.5" fill="#FFFFFF" />
        <Circle cx="57.5" cy="44.2" r="1.5" fill="#FFFFFF" />

        {/* Cute rosy cheeks */}
        <Circle cx="31" cy="53" r="3" fill="#FB7185" opacity={0.65} />
        <Circle cx="65" cy="53" r="3" fill="#FB7185" opacity={0.65} />

        {/* Beak */}
        <Path d="M44 50 L52 50 L48 56 Z" fill={beakColor} />

        {/* Mini open book */}
        <Rect x="34" y="65" width="28" height="14" rx="3" fill="#FFFFFF" />
        <Path d="M48 65 L48 79" stroke={capColor} strokeWidth="2" />
        <Path d="M37 70 L45 70 M51 70 L59 70" stroke={tokens.accent} strokeWidth="1.8" strokeLinecap="round" />

        {/* Graduation cap */}
        <Path d="M25 27 L48 18 L71 27 L48 36 Z" fill={capColor} />
        <Rect x="35" y="29" width="26" height="6" rx="2" fill={capColor} />
        <Path d="M68 28 L68 38" stroke={tasselColor} strokeWidth="2.2" strokeLinecap="round" />
        <Circle cx="68" cy="40" r="2.6" fill={tasselColor} />

        {/* Sparkle */}
        <Path
          d="M80 22 L81.8 26.2 L86 28 L81.8 29.8 L80 34 L78.2 29.8 L74 28 L78.2 26.2 Z"
          fill={tasselColor}
        />
      </Svg>
    </AnimatedFloatView>
  );
}

/**
 * Friendly smiling cartoon notebook + pencil mascot for study folders / empty feeds.
 */
export function CartoonBooksBuddy({ size = 82 }: { size?: number }) {
  const { tokens } = useApp();
  return (
    <AnimatedFloatView distance={3.5} duration={2800}>
      <Svg width={size} height={size} viewBox="0 0 96 96">
        <Circle cx="48" cy="48" r="36" fill={tokens.accentSoft} />

        {/* Back book */}
        <Rect
          x="22"
          y="30"
          width="34"
          height="42"
          rx="6"
          transform="rotate(-8 22 30)"
          fill="#60A5FA"
        />

        {/* Front smiling notebook */}
        <Rect x="34" y="24" width="38" height="48" rx="8" fill={tokens.accent} />
        <Rect x="39" y="24" width="5" height="48" fill="rgba(0,0,0,0.14)" />

        {/* Cute face on notebook */}
        <Circle cx="50" cy="44" r="2.6" fill={tokens.accentInk} />
        <Circle cx="62" cy="44" r="2.6" fill={tokens.accentInk} />
        <Path
          d="M52 51 Q56 56 60 51"
          stroke={tokens.accentInk}
          strokeWidth="2.4"
          strokeLinecap="round"
          fill="none"
        />

        {/* Floating golden star */}
        <Path
          d="M78 20 L79.8 24 L84 25.5 L79.8 27 L78 31 L76.2 27 L72 25.5 L76.2 24 Z"
          fill="#FACC15"
        />
      </Svg>
    </AnimatedFloatView>
  );
}

/**
 * Cute cartoon rocket-book buddy for the update / loading screen.
 */
export function CartoonUpdateBuddy({ size = 72 }: { size?: number }) {
  const { tokens } = useApp();
  return (
    <AnimatedFloatView distance={4} duration={2100}>
      <Svg width={size} height={size} viewBox="0 0 88 88">
        <Circle cx="44" cy="44" r="36" fill={tokens.accentSoft} />
        {/* Rocket body */}
        <Path
          d="M44 14 C56 26 58 44 54 58 L34 58 C30 44 32 26 44 14 Z"
          fill={tokens.accent}
        />
        {/* Window */}
        <Circle cx="44" cy="36" r="7" fill="#FFFFFF" />
        <Circle cx="44" cy="36" r="3.8" fill="#0F172A" />
        {/* Left & Right fins */}
        <Path d="M33 48 L24 60 L34 57 Z" fill="#F59E0B" />
        <Path d="M55 48 L64 60 L54 57 Z" fill="#F59E0B" />
        {/* Exhaust puff */}
        <Circle cx="44" cy="67" r="6" fill="#FACC15" />
        <Circle cx="44" cy="74" r="3.5" fill="#FB7185" />
      </Svg>
    </AnimatedFloatView>
  );
}
