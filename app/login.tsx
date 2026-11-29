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
  ArrowRight,
  Eye,
  EyeOff,
  Lock,
  Mail,
  Moon,
  Sun,
} from 'lucide-react-native';
import { AtomBackground } from '@/components/AtomBackground';
import { NetworkStatusDot } from '@/components/NetworkStatusDot';
import { SamayLogo } from '@/components/SamayLogo';
import { CartoonStudyOwl } from '@/components/StudyIllustrations';
import { useApp } from '@/context/AppContext';

export default function LoginScreen() {
  const {
    themeMode,
    tokens,
    fonts,
    toggleTheme,
    signInWithEmail,
    resetPasswordForEmail,
  } = useApp();

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [focusedField, setFocusedField] = useState<'email' | 'password' | 'reset' | null>(null);
  const [loading, setLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState('');

  const [forgotMode, setForgotMode] = useState(false);
  const [resetEmail, setResetEmail] = useState('');
  const [resetLoading, setResetLoading] = useState(false);
  const [resetFeedback, setResetFeedback] = useState<{
    type: 'error' | 'ok';
    text: string;
  } | null>(null);

  const handleLogin = async () => {
    setErrorMsg('');
    if (!email.trim() || !password.trim()) {
      setErrorMsg('Enter your university email or username and password.');
      return;
    }
    setLoading(true);
    try {
      const res = await signInWithEmail(email.trim(), password, { silent: true });
      if (res.error) {
        setErrorMsg(res.error);
      }
    } finally {
      setLoading(false);
    }
  };

  const handleOpenForgot = () => {
    setResetFeedback(null);
    setResetEmail(email.includes('@') ? email.trim() : '');
    setForgotMode(true);
  };

  const handleSendReset = async () => {
    setResetFeedback(null);
    const target = resetEmail.trim();
    if (!target) {
      setResetFeedback({
        type: 'error',
        text: 'Enter your registered university email address.',
      });
      return;
    }
    setResetLoading(true);
    try {
      const res = await resetPasswordForEmail(target);
      if (res.error) {
        setResetFeedback({ type: 'error', text: res.error });
      } else {
        setResetFeedback({
          type: 'ok',
          text: `Password reset link sent to ${target.toLowerCase()}. Check your inbox and spam folder.`,
        });
      }
    } finally {
      setResetLoading(false);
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
            flexGrow: 1,
            padding: 20,
          }}
          keyboardShouldPersistTaps="always"
          showsVerticalScrollIndicator={false}
        >
        {/* Top Bar */}
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              gap: 8,
            }}
          >
            <NetworkStatusDot size={9} />
            <SamayLogo size={30} />
            <View
              style={{
                backgroundColor: tokens.accentSoft,
                borderColor: tokens.accentBorder,
                borderWidth: 1,
                paddingHorizontal: 10,
                paddingVertical: 5,
                borderRadius: 999,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11,
                  color: tokens.accentText,
                }}
              >
                SAMAY
              </Text>
            </View>
          </View>

          <Pressable
            onPress={toggleTheme}
            accessibilityRole="button"
            accessibilityLabel={
              themeMode === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'
            }
            style={{
              width: 34,
              height: 34,
              borderRadius: 17,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            {themeMode === 'dark' ? (
              <Sun size={16} color="#FBBF24" />
            ) : (
              <Moon size={16} color={tokens.inkSecondary} />
            )}
          </Pressable>
        </View>

        {/* Main Login Card */}
        <View
          style={{
            flex: 1,
            justifyContent: 'center',
            alignItems: 'center',
            paddingVertical: 24,
          }}
        >
          <View style={{ width: '100%', maxWidth: 390, gap: 18 }}>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 10,
              }}
            >
              <Text
                style={{
                  flex: 1,
                  fontFamily: fonts.bodyBold,
                  fontSize: 28,
                  letterSpacing: -0.5,
                  color: tokens.inkPrimary,
                }}
              >
                {forgotMode ? 'Reset password' : 'Welcome back'}
              </Text>
              <CartoonStudyOwl size={64} />
            </View>

          {forgotMode ? (
            <View
              style={{
                backgroundColor: tokens.surface,
                borderRadius: 20,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                padding: 18,
                gap: 14,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13,
                  lineHeight: 19,
                  color: tokens.inkSecondary,
                }}
              >
                Enter your registered university email and we will send you a password reset link.
              </Text>

              {resetFeedback ? (
                <View
                  style={{
                    backgroundColor:
                      resetFeedback.type === 'ok'
                        ? tokens.status.completed.bg
                        : tokens.status.urgent.bg,
                    borderColor:
                      resetFeedback.type === 'ok'
                        ? tokens.status.completed.border
                        : tokens.status.urgent.border,
                    borderWidth: 1,
                    borderRadius: 12,
                    padding: 10,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyMedium,
                      fontSize: 12,
                      color:
                        resetFeedback.type === 'ok'
                          ? tokens.status.completed.text
                          : tokens.status.urgent.text,
                    }}
                  >
                    {resetFeedback.text}
                  </Text>
                </View>
              ) : null}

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
                    borderColor: focusedField === 'reset' ? tokens.inkPrimary : tokens.surfaceBorder,
                    paddingHorizontal: 12,
                    height: 44,
                    gap: 8,
                  }}
                >
                  <Mail size={16} color={tokens.inkMuted} />
                  <TextInput
                    value={resetEmail}
                    onChangeText={setResetEmail}
                    onFocus={() => setFocusedField('reset')}
                    onBlur={() => setFocusedField((prev) => (prev === 'reset' ? null : prev))}
                    autoCapitalize="none"
                    autoCorrect={false}
                    keyboardType="email-address"
                    returnKeyType="send"
                    onSubmitEditing={handleSendReset}
                    placeholder="example@university.in"
                    placeholderTextColor={tokens.inkMuted}
                    style={{
                      flex: 1,
                      minWidth: 0,
                      fontFamily: fonts.bodyRegular,
                      fontSize: 14,
                      color: tokens.inkPrimary,
                    }}
                  />
                </View>
              </View>

              <Pressable
                onPress={handleSendReset}
                disabled={resetLoading}
                accessibilityRole="button"
                style={({ pressed }) => ({
                  height: 46,
                  borderRadius: 10,
                  backgroundColor: tokens.inkPrimary,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 8,
                  opacity: resetLoading || pressed ? 0.85 : 1,
                })}
              >
                {resetLoading ? (
                  <ActivityIndicator color={tokens.canvas} />
                ) : (
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14.5,
                      color: tokens.canvas,
                    }}
                  >
                    Send Reset Link
                  </Text>
                )}
              </Pressable>

              <Pressable
                onPress={() => {
                  setForgotMode(false);
                  setResetFeedback(null);
                }}
                accessibilityRole="button"
                style={({ pressed }) => ({
                  minHeight: 44,
                  borderRadius: 10,
                  backgroundColor: tokens.surface,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                  opacity: pressed ? 0.85 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                  }}
                >
                  Back to Sign In
                </Text>
              </Pressable>
            </View>
          ) : (
          <View
            style={{
              backgroundColor: tokens.surface,
              borderRadius: 12,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 20,
              gap: 14,
            }}
          >
            {errorMsg ? (
              <View
                style={{
                  backgroundColor: tokens.status.urgent.bg,
                  borderColor: tokens.status.urgent.border,
                  borderWidth: 1,
                  borderRadius: 10,
                  padding: 10,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 12,
                    color: tokens.status.urgent.text,
                  }}
                >
                  {errorMsg}
                </Text>
              </View>
            ) : null}

            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                University Email or Username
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
                <Mail size={16} color={tokens.inkMuted} />
                <TextInput
                  value={email}
                  onChangeText={setEmail}
                  onFocus={() => setFocusedField('email')}
                  onBlur={() => setFocusedField((prev) => (prev === 'email' ? null : prev))}
                  autoCapitalize="none"
                  autoCorrect={false}
                  keyboardType="default"
                  placeholder="example@university.in"
                  placeholderTextColor={tokens.inkMuted}
                  style={{
                    flex: 1,
                    minWidth: 0,
                    fontFamily: fonts.bodyRegular,
                    fontSize: 14,
                    color: tokens.inkPrimary,
                  }}
                />
              </View>
            </View>

            <View style={{ gap: 6 }}>
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.inkSecondary,
                  }}
                >
                  Password
                </Text>
                <Pressable
                  onPress={handleOpenForgot}
                  hitSlop={8}
                  accessibilityRole="button"
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 12,
                      color: tokens.accentText,
                    }}
                  >
                    Forgot password?
                  </Text>
                </Pressable>
              </View>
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
                <Lock size={16} color={tokens.inkMuted} />
                <TextInput
                  value={password}
                  onChangeText={setPassword}
                  onFocus={() => setFocusedField('password')}
                  onBlur={() => setFocusedField((prev) => (prev === 'password' ? null : prev))}
                  secureTextEntry={!showPassword}
                  returnKeyType="go"
                  onSubmitEditing={handleLogin}
                  placeholder="Enter password"
                  placeholderTextColor={tokens.inkMuted}
                  style={{
                    flex: 1,
                    minWidth: 0,
                    fontFamily: fonts.bodyRegular,
                    fontSize: 14,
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
                    <EyeOff size={17} color={tokens.inkMuted} />
                  ) : (
                    <Eye size={17} color={tokens.inkMuted} />
                  )}
                </Pressable>
              </View>
            </View>

            <Pressable
              onPress={handleLogin}
              disabled={loading}
              style={({ pressed }) => ({
                height: 46,
                borderRadius: 10,
                backgroundColor: tokens.inkPrimary,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                marginTop: 4,
                opacity: loading || pressed ? 0.85 : 1,
              })}
            >
              {loading ? (
                <ActivityIndicator color={tokens.canvas} />
              ) : (
                <>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14.5,
                      color: tokens.canvas,
                    }}
                  >
                    Sign In
                  </Text>
                  <ArrowRight size={16} color={tokens.canvas} />
                </>
              )}
            </Pressable>

            <Pressable
              onPress={() => router.push('/register')}
              style={({ pressed }) => ({
                minHeight: 46,
                paddingHorizontal: 16,
                paddingVertical: 11,
                borderRadius: 10,
                backgroundColor: tokens.surface,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13,
                  lineHeight: 20,
                  textAlign: 'center',
                  color: tokens.inkPrimary,
                }}
              >
                New student? Register with Secret Room Code
              </Text>
            </Pressable>
          </View>
          )}
          </View>
        </View>
        </ScrollView>
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}
