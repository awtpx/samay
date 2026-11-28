import React, { useMemo, useRef, useState } from 'react';
import {
  Modal,
  Platform,
  Pressable,
  Text,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import {
  ArrowLeft,
  CheckCircle2,
  ExternalLink,
  Lock,
  RefreshCw,
  ScanSearch,
  ShieldCheck,
  X,
} from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import type { AttendanceSnapshot } from '@/lib/attendance';
import { CUE_PORTAL_URL } from '@/lib/cueExtractor';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { CuePortalWebView } from './CuePortalWebView';
import type { CuePortalWebViewHandle } from './CuePortalWebView.types';

interface CueSyncModalProps {
  visible: boolean;
  userId: string;
  initialUrl?: string;
  savedCredentials?: { username: string; password: string } | null;
  onCredentialsCaptured?: (creds: { username: string; password: string }) => void;
  onClose: () => void;
  onSynced: (snapshot: AttendanceSnapshot) => void;
}

type PortalStatus =
  | 'loading'
  | 'auth_required'
  | 'cloudflare_check'
  | 'redirecting_attendance'
  | 'authenticated_browsing';

export function CueSyncModal({
  visible,
  userId,
  initialUrl = CUE_PORTAL_URL,
  savedCredentials,
  onCredentialsCaptured,
  onClose,
  onSynced,
}: CueSyncModalProps) {
  const { tokens, showToast } = useApp();
  const webViewRef = useRef<CuePortalWebViewHandle | null>(null);
  const [status, setStatus] = useState<PortalStatus>('loading');
  const [currentUrl, setCurrentUrl] = useState(initialUrl);
  const [errorBanner, setErrorBanner] = useState<string | null>(null);
  const [inspectSummary, setInspectSummary] = useState<string | null>(null);

  const isOnAttendancePath =
    currentUrl.toLowerCase().includes('/main/attendence') ||
    currentUrl.toLowerCase().includes('/main/attendance');

  const hasSavedCreds = Boolean(
    savedCredentials?.username && savedCredentials?.password
  );

  const statusMeta = useMemo(() => {
    switch (status) {
      case 'cloudflare_check':
        return {
          label: hasSavedCreds
            ? 'Login filled — verify & tap Sign In'
            : 'Complete verification below',
          color: tokens.status.dueSoon.text,
          bg: tokens.status.dueSoon.bg,
          border: tokens.status.dueSoon.border,
        };
      case 'auth_required':
        return {
          label: hasSavedCreds
            ? 'Signing in with saved login...'
            : 'Sign in with student login',
          color: tokens.accentText,
          bg: tokens.accentSoft,
          border: tokens.accentBorder,
        };
      case 'redirecting_attendance':
        return {
          label: 'Opening Attendance...',
          color: tokens.status.completed.text,
          bg: tokens.status.completed.bg,
          border: tokens.status.completed.border,
        };
      case 'authenticated_browsing':
        return {
          label: isOnAttendancePath
            ? 'Reading attendance...'
            : 'Tap Attendance or Read',
          color: tokens.status.completed.text,
          bg: tokens.status.completed.bg,
          border: tokens.status.completed.border,
        };
      default:
        return {
          label: 'Connecting to CUE...',
          color: tokens.inkSecondary,
          bg: tokens.chipFill,
          border: tokens.chipBorder,
        };
    }
  }, [hasSavedCreds, isOnAttendancePath, status, tokens]);

  return (
    <Modal
      visible={visible}
      animationType="slide"
      presentationStyle="pageSheet"
      onRequestClose={onClose}
    >
      <SafeAreaView
        edges={['top', 'bottom']}
        style={{ flex: 1, backgroundColor: tokens.canvas }}
      >
        <View
          style={{
            flex: 1,
            width: '100%',
            maxWidth: Platform.OS === 'web' ? 430 : undefined,
            alignSelf: 'center',
            backgroundColor: tokens.canvas,
          }}
        >
          {/* Branded Header */}
          <View
            style={{
              paddingHorizontal: 14,
              paddingVertical: 12,
              backgroundColor: tokens.surface,
              borderBottomWidth: 1,
              borderBottomColor: tokens.divider,
              gap: 10,
            }}
          >
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 10,
              }}
            >
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
                <View
                  style={{
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    backgroundColor: tokens.accentSoft,
                    borderWidth: 1,
                    borderColor: tokens.accentBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <ShieldCheck size={17} color={tokens.accentText} />
                </View>
                <View style={{ flex: 1 }}>
                  <Text
                    numberOfLines={1}
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 15,
                      color: tokens.inkPrimary,
                    }}
                  >
                    CUE Portal Sync
                  </Text>
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
                    <Lock size={10} color={tokens.inkMuted} />
                    <Text
                      numberOfLines={1}
                      style={{
                        fontFamily: fonts.bodyRegular,
                        fontSize: 11,
                        color: tokens.inkMuted,
                      }}
                    >
                      {currentUrl.replace(/^https?:\/\//, '')}
                    </Text>
                  </View>
                </View>
              </View>

              <Pressable
                onPress={onClose}
                accessibilityRole="button"
                accessibilityLabel="Close portal sync"
                style={({ pressed }) => ({
                  width: 34,
                  height: 34,
                  borderRadius: 17,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                  opacity: pressed ? 0.75 : 1,
                })}
              >
                <X size={16} color={tokens.inkPrimary} />
              </Pressable>
            </View>

            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 8,
              }}
            >
              <View
                style={{
                  flex: 1,
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 6,
                  backgroundColor: statusMeta.bg,
                  borderColor: statusMeta.border,
                  borderWidth: 1,
                  paddingHorizontal: 10,
                  paddingVertical: 6,
                  borderRadius: 999,
                }}
              >
                <CheckCircle2 size={13} color={statusMeta.color} />
                <Text
                  numberOfLines={1}
                  style={{
                    flex: 1,
                    fontFamily: fonts.bodyBold,
                    fontSize: 11,
                    color: statusMeta.color,
                  }}
                >
                  {statusMeta.label}
                </Text>
              </View>

              {Platform.OS !== 'web' && (
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                  <Pressable
                    onPress={() => {
                      triggerSelectionHaptic();
                      webViewRef.current?.goBack();
                    }}
                    accessibilityLabel="Portal back"
                    style={({ pressed }) => ({
                      width: 30,
                      height: 30,
                      borderRadius: 9,
                      backgroundColor: tokens.chipFill,
                      borderWidth: 1,
                      borderColor: tokens.chipBorder,
                      alignItems: 'center',
                      justifyContent: 'center',
                      opacity: pressed ? 0.75 : 1,
                    })}
                  >
                    <ArrowLeft size={14} color={tokens.inkSecondary} />
                  </Pressable>
                  <Pressable
                    onPress={() => {
                      triggerSelectionHaptic();
                      setErrorBanner(null);
                      setInspectSummary(null);
                      webViewRef.current?.reload();
                    }}
                    accessibilityLabel="Reload portal"
                    style={({ pressed }) => ({
                      width: 30,
                      height: 30,
                      borderRadius: 9,
                      backgroundColor: tokens.chipFill,
                      borderWidth: 1,
                      borderColor: tokens.chipBorder,
                      alignItems: 'center',
                      justifyContent: 'center',
                      opacity: pressed ? 0.75 : 1,
                    })}
                  >
                    <RefreshCw size={14} color={tokens.inkSecondary} />
                  </Pressable>

                  {status === 'authenticated_browsing' && !isOnAttendancePath && (
                    <Pressable
                      onPress={() => {
                        triggerSelectionHaptic();
                        setInspectSummary(null);
                        webViewRef.current?.navigateToAttendance();
                      }}
                      accessibilityLabel="Open Attendance route"
                      style={({ pressed }) => ({
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 4,
                        paddingHorizontal: 8,
                        height: 30,
                        borderRadius: 9,
                        backgroundColor: tokens.accentSoft,
                        borderWidth: 1,
                        borderColor: tokens.accentBorder,
                        opacity: pressed ? 0.85 : 1,
                      })}
                    >
                      <ExternalLink size={12} color={tokens.accentText} />
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 10.5,
                          color: tokens.accentText,
                        }}
                      >
                        Attendance
                      </Text>
                    </Pressable>
                  )}

                  <Pressable
                    onPress={() => {
                      triggerSelectionHaptic();
                      setInspectSummary(null);
                      webViewRef.current?.scanNow();
                      showToast('Scanning page...');
                    }}
                    accessibilityLabel="Read attendance from current page"
                    style={({ pressed }) => ({
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 4,
                      paddingHorizontal: 10,
                      height: 30,
                      borderRadius: 9,
                      backgroundColor: tokens.accent,
                      opacity: pressed ? 0.85 : 1,
                    })}
                  >
                    <ScanSearch size={13} color={tokens.accentInk} />
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11,
                        color: tokens.accentInk,
                      }}
                    >
                      Read
                    </Text>
                  </Pressable>
                </View>
              )}
            </View>

            {errorBanner ? (
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11.5,
                  color: tokens.status.urgent.text,
                }}
              >
                {errorBanner}
              </Text>
            ) : null}

            {inspectSummary ? (
              <View
                style={{
                  backgroundColor: tokens.chipFill,
                  borderColor: tokens.chipBorder,
                  borderWidth: 1,
                  borderRadius: 10,
                  paddingHorizontal: 10,
                  paddingVertical: 7,
                }}
              >
                <Text
                  selectable
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 11,
                    color: tokens.inkSecondary,
                  }}
                >
                  {inspectSummary}
                </Text>
              </View>
            ) : null}
          </View>

          <View style={{ flex: 1 }}>
            {visible ? (
              <CuePortalWebView
                ref={webViewRef}
                url={initialUrl}
                userId={userId}
                savedCredentials={savedCredentials}
                onCredentialsCaptured={onCredentialsCaptured}
                onAutoLoginFailed={() => {
                  setErrorBanner(
                    'Saved portal login needed manual check. Sign in below to update.'
                  );
                }}
                onStatusChange={(next) => {
                  setStatus(next);
                  setErrorBanner(null);
                  if (next !== 'authenticated_browsing') {
                    setInspectSummary(null);
                  }
                }}
                onUrlChange={setCurrentUrl}
                onLoadError={setErrorBanner}
                onDomInspect={(info) => {
                  const path = info.url.replace(/^https?:\/\/[^/]+/i, '') || '/';
                  setInspectSummary(
                    `No table matched on ${path} (${info.viewport}, tables: ${info.tableCount}). Ensure Course Overview is open.`
                  );
                }}
                onAttendanceExtracted={(snapshot) => {
                  setInspectSummary(null);
                  triggerSelectionHaptic();
                  onSynced(snapshot);
                }}
              />
            ) : null}
          </View>
        </View>
      </SafeAreaView>
    </Modal>
  );
}
