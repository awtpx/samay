import React, { useState } from 'react';
import {
  ActivityIndicator,
  KeyboardAvoidingView,
  Platform,
  Pressable,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { router } from 'expo-router';
import {
  ArrowLeft,
  CheckCircle2,
  Eye,
  EyeOff,
  KeyRound,
  Lock,
  Mail,
  User,
} from 'lucide-react-native';
import { AtomBackground } from '@/components/AtomBackground';
import { NetworkStatusDot } from '@/components/NetworkStatusDot';
import { ClassRoom } from '@/constants/mockData';
import { useApp } from '@/context/AppContext';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { safeGoBack } from '@/utils/navigation';

export default function RegisterScreen() {
  const { fonts, themeMode, tokens, verifyRoomCode, signUpWithEmail } = useApp();

  const [roomCode, setRoomCode] = useState('');
  const [verifiedRoom, setVerifiedRoom] = useState<ClassRoom | null>(null);
  const [verifyingRoom, setVerifyingRoom] = useState(false);

  const [fullName, setFullName] = useState('');
  const [rollNumber, setRollNumber] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [focusedField, setFocusedField] = useState<
    'room' | 'name' | 'roll' | 'email' | 'password' | null
  >(null);

  const [loading, setLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState('');
  const [successMsg, setSuccessMsg] = useState('');

  const handleVerifyRoom = async () => {
    setErrorMsg('');
    if (!roomCode.trim()) {
      setErrorMsg('Enter your class secret room code first.');
      return;
    }
    setVerifyingRoom(true);
    try {
      const matched = await verifyRoomCode(roomCode);
      if (!matched) {
        setVerifiedRoom(null);
        setErrorMsg(
          'Invalid secret room code. Ask your Admin for the active class room ID.'
        );
      } else {
        triggerSelectionHaptic();
        setVerifiedRoom(matched);
      }
    } finally {
      setVerifyingRoom(false);
    }
  };

  const handleRegister = async () => {
    setErrorMsg('');
    setSuccessMsg('');

    if (!verifiedRoom) {
      setErrorMsg('You must verify a valid secret room code before registering.');
      return;
    }
    if (!fullName.trim() || !rollNumber.trim() || !email.trim() || !password.trim()) {
      setErrorMsg('Complete all required registration fields including Roll Number.');
      return;
    }
    if (!email.trim().includes('@')) {
      setErrorMsg('Enter a valid university email address.');
      return;
    }
    if (password.length < 6) {
      setErrorMsg('Password must be at least 6 characters long.');
      return;
    }

    setLoading(true);
    try {
      const res = await signUpWithEmail(
        {
          email: email.trim(),
          password,
          fullName: fullName.trim().toUpperCase(),
          rollNumber: rollNumber.trim().toUpperCase(),
          roomCode: verifiedRoom.secretCode,
        },
        { silent: true }
      );

      if (res.error) {
        setErrorMsg(res.error);
      } else if (res.needsEmailConfirm) {
        setSuccessMsg(
          `Registered in ${verifiedRoom.roomName}! Confirm your email, then sign in.`
        );
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <SafeAreaView
      edges={['top', 'bottom']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      <AtomBackground mode={themeMode} />
      <KeyboardAvoidingView
        style={{ flex: 1, zIndex: 2 }}
        behavior={Platform.OS === 'ios' ? 'padding' : 'height'}
      >
        <ScrollView
          style={{ flex: 1 }}
          contentContainerStyle={{
            padding: 20,
            gap: 18,
            paddingBottom: 36,
          }}
          keyboardShouldPersistTaps="always"
          showsVerticalScrollIndicator={false}
        >
        {/* Back Header + Network Dot */}
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <NetworkStatusDot size={8} />
          <Pressable
            onPress={() => safeGoBack('/login')}
            accessibilityRole="button"
            accessibilityLabel="Back to Sign In"
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              gap: 6,
              paddingVertical: 4,
            }}
          >
            <ArrowLeft size={18} color={tokens.inkPrimary} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13.5,
                color: tokens.inkPrimary,
              }}
            >
              Back to Sign In
            </Text>
          </Pressable>
        </View>

        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 26,
            letterSpacing: -0.4,
            color: tokens.inkPrimary,
          }}
        >
          Join your class room
        </Text>

        {errorMsg ? (
          <View
            style={{
              backgroundColor: tokens.status.urgent.bg,
              borderColor: tokens.status.urgent.border,
              borderWidth: 1,
              borderRadius: 12,
              padding: 12,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 12.5,
                color: tokens.status.urgent.text,
              }}
            >
              {errorMsg}
            </Text>
          </View>
        ) : null}

        {successMsg ? (
          <View
            style={{
              backgroundColor: tokens.status.completed.bg,
              borderColor: tokens.status.completed.border,
              borderWidth: 1,
              borderRadius: 12,
              padding: 12,
              gap: 8,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 12.5,
                color: tokens.status.completed.text,
              }}
            >
              {successMsg}
            </Text>
            <Pressable onPress={() => router.replace('/login')}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12.5,
                  color: tokens.accentText,
                }}
              >
                Go to Sign In →
              </Text>
            </Pressable>
          </View>
        ) : null}

        {/* Step 1: Secret Room Code Gate */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: verifiedRoom
              ? tokens.status.completed.border
              : tokens.surfaceBorder,
            padding: 16,
            gap: 10,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 13,
              color: tokens.inkPrimary,
            }}
          >
            1. Room Code
          </Text>

          <View style={{ flexDirection: 'row', gap: 8 }}>
            <View
              style={{
                flex: 1,
                flexDirection: 'row',
                alignItems: 'center',
                backgroundColor: tokens.inputFill,
                borderRadius: 10,
                borderWidth: 1,
                borderColor: focusedField === 'room' ? tokens.inkPrimary : tokens.surfaceBorder,
                paddingHorizontal: 12,
                height: 44,
                gap: 8,
              }}
            >
              <KeyRound size={15} color={tokens.inkMuted} />
              <TextInput
                value={roomCode}
                onChangeText={(text) => {
                  setRoomCode(text);
                  if (verifiedRoom) setVerifiedRoom(null);
                }}
                onFocus={() => setFocusedField('room')}
                onBlur={() => setFocusedField((prev) => (prev === 'room' ? null : prev))}
                autoCapitalize="characters"
                placeholder="e.g. CSE-SEM3-2026"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  flex: 1,
                  minWidth: 0,
                  fontFamily: fonts.bodyBold,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
            </View>

            <Pressable
              onPress={handleVerifyRoom}
              disabled={verifyingRoom}
              style={({ pressed }) => ({
                paddingHorizontal: 16,
                height: 44,
                borderRadius: 10,
                backgroundColor: verifiedRoom
                  ? tokens.status.completed.text
                  : tokens.inkPrimary,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: verifyingRoom || pressed ? 0.85 : 1,
              })}
            >
              {verifyingRoom ? (
                <ActivityIndicator color={tokens.canvas} size="small" />
              ) : (
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: verifiedRoom ? '#FFFFFF' : tokens.canvas,
                  }}
                >
                  {verifiedRoom ? 'Verified' : 'Verify'}
                </Text>
              )}
            </Pressable>
          </View>

          {verifiedRoom ? (
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                gap: 6,
                backgroundColor: tokens.status.completed.bg,
                paddingHorizontal: 10,
                paddingVertical: 7,
                borderRadius: 8,
              }}
            >
              <CheckCircle2
                size={14}
                color={tokens.status.completed.text}
              />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.status.completed.text,
                }}
              >
                {verifiedRoom.roomName} • {verifiedRoom.semesterBadge}
              </Text>
            </View>
          ) : null}
        </View>

        {/* Step 2: Account Form (Locked until room is verified) */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 16,
            gap: 12,
            opacity: verifiedRoom ? 1 : 0.5,
          }}
          pointerEvents={verifiedRoom ? 'auto' : 'none'}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 13,
              color: tokens.inkPrimary,
            }}
          >
            2. Student Details
          </Text>

          <View style={{ gap: 6 }}>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: tokens.inkSecondary,
              }}
            >
              Full Name
            </Text>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                backgroundColor: tokens.inputFill,
                borderRadius: 10,
                borderWidth: 1,
                borderColor: focusedField === 'name' ? tokens.inkPrimary : tokens.surfaceBorder,
                paddingHorizontal: 12,
                height: 44,
                gap: 8,
              }}
            >
              <User size={15} color={tokens.inkMuted} />
              <TextInput
                value={fullName}
                onChangeText={(text) => setFullName(text.toUpperCase())}
                onFocus={() => setFocusedField('name')}
                onBlur={() => setFocusedField((prev) => (prev === 'name' ? null : prev))}
                autoCapitalize="characters"
                placeholder="ADHUVAID P S"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  flex: 1,
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
            </View>
          </View>

          <View style={{ gap: 6 }}>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: tokens.inkSecondary,
              }}
            >
              Roll Number
            </Text>
            <TextInput
              value={rollNumber}
              onChangeText={setRollNumber}
              onFocus={() => setFocusedField('roll')}
              onBlur={() => setFocusedField((prev) => (prev === 'roll' ? null : prev))}
              autoCapitalize="characters"
              placeholder="e.g. 23CSE1042"
              placeholderTextColor={tokens.inkMuted}
              style={{
                backgroundColor: tokens.inputFill,
                borderRadius: 10,
                borderWidth: 1,
                borderColor: focusedField === 'roll' ? tokens.inkPrimary : tokens.surfaceBorder,
                paddingHorizontal: 12,
                height: 44,
                fontFamily: fonts.bodyMedium,
                fontSize: 13.5,
                color: tokens.inkPrimary,
              }}
            />
          </View>

          <View style={{ gap: 6 }}>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: tokens.inkSecondary,
              }}
            >
              University Email
            </Text>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                backgroundColor: tokens.inputFill,
                borderRadius: 10,
                borderWidth: 1,
                borderColor: focusedField === 'email' ? tokens.inkPrimary : tokens.surfaceBorder,
                paddingHorizontal: 12,
                height: 44,
                gap: 8,
              }}
            >
              <Mail size={15} color={tokens.inkMuted} />
              <TextInput
                value={email}
                onChangeText={setEmail}
                onFocus={() => setFocusedField('email')}
                onBlur={() => setFocusedField((prev) => (prev === 'email' ? null : prev))}
                autoCapitalize="none"
                keyboardType="email-address"
                placeholder="example@university.in"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  flex: 1,
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
            </View>
          </View>

          <View style={{ gap: 6 }}>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: tokens.inkSecondary,
              }}
            >
              Password
            </Text>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                backgroundColor: tokens.inputFill,
                borderRadius: 10,
                borderWidth: 1,
                borderColor: focusedField === 'password' ? tokens.inkPrimary : tokens.surfaceBorder,
                paddingHorizontal: 12,
                height: 44,
                gap: 8,
              }}
            >
              <Lock size={15} color={tokens.inkMuted} />
              <TextInput
                value={password}
                onChangeText={setPassword}
                onFocus={() => setFocusedField('password')}
                onBlur={() => setFocusedField((prev) => (prev === 'password' ? null : prev))}
                secureTextEntry={!showPassword}
                placeholder="Minimum 6 characters"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  flex: 1,
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
              <Pressable
                onPress={() => setShowPassword((prev) => !prev)}
                hitSlop={8}
                accessibilityRole="button"
                accessibilityLabel={
                  showPassword ? 'Hide password' : 'Show password'
                }
              >
                {showPassword ? (
                  <EyeOff size={16} color={tokens.inkMuted} />
                ) : (
                  <Eye size={16} color={tokens.inkMuted} />
                )}
              </Pressable>
            </View>
          </View>

          <Pressable
            onPress={handleRegister}
            disabled={loading || !verifiedRoom}
            style={({ pressed }) => ({
              marginTop: 4,
              height: 46,
              borderRadius: 10,
              backgroundColor: tokens.inkPrimary,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: loading || !verifiedRoom || pressed ? 0.75 : 1,
            })}
          >
            {loading ? (
              <ActivityIndicator color={tokens.canvas} />
            ) : (
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 14.5,
                  color: tokens.canvas,
                }}
              >
                Create Account
              </Text>
            )}
          </Pressable>
        </View>
        </ScrollView>
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}
