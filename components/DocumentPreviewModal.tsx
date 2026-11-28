import React, { useEffect, useState } from 'react';
import {
  ActivityIndicator,
  Image,
  Linking,
  Modal,
  Platform,
  Pressable,
  ScrollView,
  Text,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import {
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Download,
  ExternalLink,
  File,
  FileArchive,
  FileSpreadsheet,
  FileText,
  Film,
  Image as ImageIcon,
  Presentation,
  ShieldCheck,
  User,
  X,
} from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { openOfflineLocalFile } from '@/lib/apkUpdater';
import {
  ensureAssetDownloadedOffline,
  getCachedAssetRecord,
  OfflineAssetRecord,
} from '@/lib/offlineAssets';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

function sanitizeRemoteHttpUrl(rawUrl: string): string | null {
  const trimmed = rawUrl.trim();
  if (!trimmed || /[\u0000-\u001F\u007F]/.test(trimmed)) return null;
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
      return parsed.toString();
    }
  } catch {
    // Reject non-URL or unsupported schemes
  }
  return null;
}

export function DocumentPreviewModal() {
  const {
    tokens,
    previewAsset,
    closePreviewAsset,
    markAssetOfflineCached,
    showErrorPopup,
    showToast,
  } = useApp();
  const [pageIndex, setPageIndex] = useState(0);
  const [cachedRecord, setCachedRecord] = useState<OfflineAssetRecord | null>(
    null
  );
  const [openingFile, setOpeningFile] = useState(false);
  const [autoCaching, setAutoCaching] = useState(false);

  useEffect(() => {
    setPageIndex(0);
    setCachedRecord(null);
    setOpeningFile(false);
    setAutoCaching(false);
    let active = true;
    if (previewAsset?.id) {
      void getCachedAssetRecord(previewAsset.id)
        .then(async (rec) => {
          if (!active) return;
          if (rec) {
            setCachedRecord(rec);
            markAssetOfflineCached(previewAsset.id);
            return;
          }
          if (previewAsset.fileUrl && Platform.OS !== 'web') {
            setAutoCaching(true);
            try {
              const outcome = await ensureAssetDownloadedOffline(previewAsset);
              if (!active) return;
              if (outcome.record) {
                setCachedRecord(outcome.record);
                markAssetOfflineCached(previewAsset.id);
              }
            } catch {
              // Offline or download unavailable right now; manual retry still available
            } finally {
              if (active) setAutoCaching(false);
            }
          }
        });
    }
    return () => {
      active = false;
    };
  }, [markAssetOfflineCached, previewAsset]);

  if (!previewAsset) return null;

  const pages = previewAsset.previewPages;
  const totalPages = pages.length;
  const currentPage = pages[Math.min(pageIndex, totalPages - 1)];

  const FileIcon =
    previewAsset.fileType === 'ZIP'
      ? FileArchive
      : previewAsset.fileType === 'DOCX'
        ? FileSpreadsheet
        : previewAsset.fileType === 'PPT'
          ? Presentation
          : previewAsset.fileType === 'VIDEO'
            ? Film
            : previewAsset.fileType === 'IMAGE'
              ? ImageIcon
              : previewAsset.fileType === 'FILE'
                ? File
                : FileText;

  const isOfflineReady = Boolean(cachedRecord) || previewAsset.offlineCached;

  const handleOpenAttachedFile = async () => {
    if (openingFile) return;
    setOpeningFile(true);
    try {
      const outcome = await ensureAssetDownloadedOffline(previewAsset);
      if (outcome.record) {
        setCachedRecord(outcome.record);
        markAssetOfflineCached(previewAsset.id);
        if (!outcome.fromCache) {
          showToast('Saved to device for offline access.');
        }
        const openedNatively = await openOfflineLocalFile(
          outcome.record.localUri,
          outcome.record.mimeType
        );
        if (openedNatively) return;
        const canOpenLocal = await Linking.canOpenURL(outcome.record.localUri);
        if (canOpenLocal) {
          await Linking.openURL(outcome.record.localUri);
          return;
        }
      }

      const fallbackUrl = outcome.remoteFallbackUrl || previewAsset.fileUrl;
      if (fallbackUrl) {
        const safeRemoteUrl = sanitizeRemoteHttpUrl(fallbackUrl);
        if (safeRemoteUrl) {
          const supported = await Linking.canOpenURL(safeRemoteUrl);
          if (supported) {
            await Linking.openURL(safeRemoteUrl);
            return;
          }
        }
      }

      showErrorPopup(
        'Cannot Open File',
        'No compatible viewer found on this device.'
      );
    } catch (err) {
      showErrorPopup(
        'Open File Failed',
        err instanceof Error && err.message
          ? err.message
          : 'Unable to download or open this file.'
      );
    } finally {
      setOpeningFile(false);
    }
  };

  const handlePrev = () => {
    if (pageIndex > 0) {
      triggerSelectionHaptic();
      setPageIndex((p) => p - 1);
    }
  };

  const handleNext = () => {
    if (pageIndex < totalPages - 1) {
      triggerSelectionHaptic();
      setPageIndex((p) => p + 1);
    }
  };

  return (
    <Modal
      visible={!!previewAsset}
      animationType="slide"
      presentationStyle="pageSheet"
      transparent={false}
      onRequestClose={closePreviewAsset}
    >
      <SafeAreaView
        edges={['top', 'bottom']}
        style={{
          flex: 1,
          backgroundColor: tokens.canvas,
        }}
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
          {/* iOS Modal Header */}
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              paddingHorizontal: 16,
              paddingVertical: 12,
              borderBottomWidth: 1,
              borderBottomColor: tokens.divider,
              backgroundColor: tokens.surface,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
              <View
                style={{
                  width: 36,
                  height: 36,
                  borderRadius: 10,
                  backgroundColor: tokens.accentSoft,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <FileIcon size={18} color={tokens.accent} strokeWidth={2} />
              </View>
              <View style={{ flex: 1, paddingRight: 8 }}>
                <Text
                  numberOfLines={1}
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 15,
                    color: tokens.inkPrimary,
                  }}
                >
                  {previewAsset.title}
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 11.5,
                    color: tokens.inkMuted,
                    marginTop: 1,
                  }}
                >
                  {previewAsset.courseCode} • {previewAsset.fileType} • {previewAsset.sizeLabel}
                </Text>
              </View>
            </View>

            <Pressable
              onPress={closePreviewAsset}
              accessibilityRole="button"
              accessibilityLabel="Close document preview"
              style={({ pressed }) => ({
                width: 32,
                height: 32,
                borderRadius: 16,
                backgroundColor: tokens.chipFill,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.75 : 1,
              })}
            >
              <X size={16} color={tokens.inkPrimary} strokeWidth={2.2} />
            </Pressable>
          </View>

          <ScrollView
            contentContainerStyle={{
              padding: 16,
              paddingBottom: 24,
              gap: 14,
            }}
            showsVerticalScrollIndicator={false}
          >
            {/* Document Metadata Card */}
            <View
              style={{
                backgroundColor: tokens.surface,
                borderRadius: 16,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                padding: 14,
                gap: 10,
              }}
            >
              <View
                style={{
                  flexDirection: 'row',
                  flexWrap: 'wrap',
                  alignItems: 'center',
                  gap: 8,
                }}
              >
                <View
                  style={{
                    backgroundColor: tokens.accentSoft,
                    paddingHorizontal: 9,
                    paddingVertical: 4,
                    borderRadius: 8,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.displaySemiBold,
                      fontSize: 11,
                      color: tokens.accent,
                    }}
                  >
                    {previewAsset.category}
                  </Text>
                </View>

                <View
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: 4,
                    backgroundColor: tokens.chipFill,
                    paddingHorizontal: 9,
                    paddingVertical: 4,
                    borderRadius: 8,
                  }}
                >
                  {previewAsset.uploaderRole === 'Faculty' ? (
                    <ShieldCheck size={12} color={tokens.accent} />
                  ) : (
                    <User size={12} color={tokens.inkSecondary} />
                  )}
                  <Text
                    style={{
                      fontFamily: fonts.bodyMedium,
                      fontSize: 11,
                      color: tokens.inkSecondary,
                    }}
                  >
                    {previewAsset.uploaderName} ({previewAsset.uploaderRole})
                  </Text>
                </View>

                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 11.5,
                    color: tokens.inkMuted,
                  }}
                >
                  • {previewAsset.uploadedAt}
                </Text>
              </View>

              <Text
                style={{
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13,
                  lineHeight: 22,
                  color: tokens.inkBody,
                }}
              >
                {previewAsset.summary}
              </Text>
            </View>

            {previewAsset.fileType === 'IMAGE' &&
            (cachedRecord?.localUri || previewAsset.fileUrl) ? (
              <View
                style={{
                  backgroundColor: tokens.surface,
                  borderRadius: 16,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  overflow: 'hidden',
                }}
              >
                <Image
                  source={{ uri: cachedRecord?.localUri || previewAsset.fileUrl! }}
                  resizeMode="contain"
                  style={{
                    width: '100%',
                    height: 260,
                    backgroundColor: tokens.inputFill,
                  }}
                />
              </View>
            ) : null}

            {/* Simulated Multi-Page Document Canvas */}
            <View
              style={{
                backgroundColor: tokens.surface,
                borderRadius: 18,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                padding: 18,
                minHeight: 330,
                justifyContent: 'space-between',
                shadowColor: '#000',
                shadowOpacity: tokens.mode === 'light' ? 0.05 : 0.25,
                shadowRadius: 12,
                shadowOffset: { width: 0, height: 4 },
              }}
            >
              <View>
                {/* Page Header Strip */}
                <View
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    marginBottom: 14,
                    paddingBottom: 10,
                    borderBottomWidth: 1,
                    borderBottomColor: tokens.divider,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.displaySemiBold,
                      fontSize: 10,
                      letterSpacing: 0.8,
                      color: tokens.accent,
                    }}
                  >
                    {currentPage.sectionTag}
                  </Text>
                  <Text
                    style={{
                      fontFamily: fonts.displayMedium,
                      fontSize: 11,
                      color: tokens.inkMuted,
                    }}
                  >
                    PAGE {currentPage.pageNumber} / {totalPages}
                  </Text>
                </View>

                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 18,
                    color: tokens.inkPrimary,
                    marginBottom: 8,
                  }}
                >
                  {currentPage.heading}
                </Text>

                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 13.5,
                    lineHeight: 23,
                    color: tokens.inkBody,
                    marginBottom: 14,
                  }}
                >
                  {currentPage.body}
                </Text>

                {/* Bullet Points */}
                <View style={{ gap: 9 }}>
                  {currentPage.bullets.map((bullet, idx) => (
                    <View
                      key={idx}
                      style={{
                        flexDirection: 'row',
                        alignItems: 'flex-start',
                        gap: 9,
                      }}
                    >
                      <View
                        style={{
                          width: 6,
                          height: 6,
                          borderRadius: 3,
                          backgroundColor: tokens.accent,
                          marginTop: 7,
                        }}
                      />
                      <Text
                        style={{
                          flex: 1,
                          fontFamily: fonts.bodyMedium,
                          fontSize: 13,
                          lineHeight: 22,
                          color: tokens.inkPrimary,
                        }}
                      >
                        {bullet}
                      </Text>
                    </View>
                  ))}
                </View>

                {/* Optional Code / Formula Callout */}
                {currentPage.codeBlock && (
                  <View
                    style={{
                      marginTop: 14,
                      backgroundColor: tokens.heroBg,
                      borderRadius: 12,
                      padding: 12,
                      borderWidth: 1,
                      borderColor: tokens.heroBorder,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.displayMedium,
                        fontSize: 11.5,
                        lineHeight: 21,
                        color: '#E5E7EB',
                      }}
                    >
                      {currentPage.codeBlock}
                    </Text>
                  </View>
                )}
              </View>

              {/* Simulated Watermark Footer */}
              <View
                style={{
                  marginTop: 20,
                  paddingTop: 10,
                  borderTopWidth: 1,
                  borderTopColor: tokens.divider,
                  flexDirection: 'row',
                  justifyContent: 'space-between',
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 10,
                    color: tokens.inkMuted,
                  }}
                >
                  Samay Reader • {previewAsset.subject}
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 10,
                    color: tokens.inkMuted,
                  }}
                >
                  Cloud Document Stream
                </Text>
              </View>
            </View>

            {/* Page Switcher Bar */}
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                backgroundColor: tokens.surface,
                borderRadius: 14,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                padding: 8,
              }}
            >
              <Pressable
                onPress={handlePrev}
                disabled={pageIndex === 0}
                style={({ pressed }) => ({
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 4,
                  paddingHorizontal: 12,
                  paddingVertical: 8,
                  borderRadius: 10,
                  backgroundColor: pageIndex === 0 ? 'transparent' : tokens.chipFill,
                  opacity: pageIndex === 0 ? 0.35 : pressed ? 0.75 : 1,
                })}
              >
                <ChevronLeft size={15} color={tokens.inkPrimary} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  Prev
                </Text>
              </Pressable>

              {/* Page Dots / Selector */}
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                {pages.map((p, idx) => {
                  const active = idx === pageIndex;
                  return (
                    <Pressable
                      key={p.pageNumber}
                      onPress={() => {
                        triggerSelectionHaptic();
                        setPageIndex(idx);
                      }}
                      style={{
                        paddingHorizontal: 10,
                        paddingVertical: 5,
                        borderRadius: 8,
                        backgroundColor: active ? tokens.accentSoft : 'transparent',
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.displaySemiBold,
                          fontSize: 12,
                          color: active ? tokens.accent : tokens.inkMuted,
                        }}
                      >
                        {p.pageNumber}
                      </Text>
                    </Pressable>
                  );
                })}
              </View>

              <Pressable
                onPress={handleNext}
                disabled={pageIndex === totalPages - 1}
                style={({ pressed }) => ({
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 4,
                  paddingHorizontal: 12,
                  paddingVertical: 8,
                  borderRadius: 10,
                  backgroundColor:
                    pageIndex === totalPages - 1 ? 'transparent' : tokens.chipFill,
                  opacity: pageIndex === totalPages - 1 ? 0.35 : pressed ? 0.75 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  Next
                </Text>
                <ChevronRight size={15} color={tokens.inkPrimary} />
              </Pressable>
            </View>
          </ScrollView>

          {/* Bottom Offline Cache Action Bar */}
          <View
            style={{
              padding: 16,
              paddingTop: 12,
              backgroundColor: tokens.surface,
              borderTopWidth: 1,
              borderTopColor: tokens.divider,
              flexDirection: 'row',
              gap: 10,
            }}
          >
            {(previewAsset.fileUrl || cachedRecord) ? (
              <Pressable
                onPress={handleOpenAttachedFile}
                disabled={openingFile}
                style={({ pressed }) => ({
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 6,
                  height: 48,
                  paddingHorizontal: 14,
                  borderRadius: 14,
                  backgroundColor: isOfflineReady
                    ? tokens.status.completed.bg
                    : tokens.chipFill,
                  borderWidth: 1,
                  borderColor: isOfflineReady
                    ? tokens.status.completed.border
                    : tokens.chipBorder,
                  opacity: openingFile || pressed ? 0.85 : 1,
                })}
              >
                {openingFile || autoCaching ? (
                  <ActivityIndicator size="small" color={tokens.accent} />
                ) : isOfflineReady ? (
                  <ExternalLink size={16} color={tokens.status.completed.text} />
                ) : (
                  <Download size={16} color={tokens.inkPrimary} />
                )}
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: isOfflineReady
                      ? tokens.status.completed.text
                      : tokens.inkPrimary,
                  }}
                >
                  {openingFile
                    ? 'Opening...'
                    : autoCaching
                      ? 'Saving...'
                      : isOfflineReady
                        ? 'Open Offline'
                        : 'Open File'}
                </Text>
              </Pressable>
            ) : null}

            <Pressable
              onPress={closePreviewAsset}
              style={({ pressed }) => ({
                flex: 1,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                height: 48,
                borderRadius: 14,
                backgroundColor: tokens.accent,
                opacity: pressed ? 0.88 : 1,
              })}
            >
              <CheckCircle2 size={18} color={tokens.accentInk} strokeWidth={2.3} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 14,
                  color: tokens.accentInk,
                }}
              >
                Close Reader
              </Text>
            </Pressable>
          </View>
        </View>
      </SafeAreaView>
    </Modal>
  );
}
