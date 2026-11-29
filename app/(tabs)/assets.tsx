import React, { memo, useCallback, useMemo, useState } from 'react';
import {
  FlatList,
  Pressable,
  RefreshControl,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import {
  CheckCircle2,
  Cloud,
  File,
  FileArchive,
  FileSpreadsheet,
  FileText,
  Film,
  Folder,
  Image as ImageIcon,
  Presentation,
  Search,
  ShieldCheck,
  Trash2,
  User,
  X,
} from 'lucide-react-native';
import { AppHeader } from '@/components/AppHeader';
import { CartoonBooksBuddy } from '@/components/StudyIllustrations';
import {
  ASSET_CATEGORIES,
  AssetCategoryFilter,
  AssetItem,
  SubjectName,
} from '@/constants/mockData';
import { useApp, useThemeState } from '@/context/AppContext';
import { TABULAR_NUMS } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

const AssetCard = memo(function AssetCard({
  asset,
  canDelete,
  onOpen,
  onDelete,
}: {
  asset: AssetItem;
  canDelete: boolean;
  onOpen: (asset: AssetItem) => void;
  onDelete: (id: string) => void;
}) {
  const { fonts, tokens } = useThemeState();

  const FileIcon =
    asset.fileType === 'ZIP'
      ? FileArchive
      : asset.fileType === 'DOCX'
        ? FileSpreadsheet
        : asset.fileType === 'PPT'
          ? Presentation
          : asset.fileType === 'VIDEO'
            ? Film
            : asset.fileType === 'IMAGE'
              ? ImageIcon
              : asset.fileType === 'FILE'
                ? File
                : FileText;

  const badgePalette =
    asset.fileType === 'PDF'
      ? { bg: tokens.status.urgent.bg, text: tokens.status.urgent.text, border: tokens.status.urgent.border }
      : asset.fileType === 'ZIP' || asset.fileType === 'PPT'
        ? { bg: tokens.status.dueSoon.bg, text: tokens.status.dueSoon.text, border: tokens.status.dueSoon.border }
        : asset.fileType === 'VIDEO' || asset.fileType === 'IMAGE'
          ? { bg: tokens.status.completed.bg, text: tokens.status.completed.text, border: tokens.status.completed.border }
          : { bg: tokens.accentSoft, text: tokens.accentText, border: tokens.accentBorder };

  return (
    <Pressable
      onPress={() => onOpen(asset)}
      style={({ pressed }) => ({
        backgroundColor: tokens.surface,
        borderRadius: 12,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        padding: 14,
        gap: 10,
        opacity: pressed ? 0.92 : 1,
      })}
    >
      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12 }}>
        {/* File Type Badge */}
        <View
          style={{
            width: 40,
            height: 44,
            borderRadius: 9,
            backgroundColor: badgePalette.bg,
            borderWidth: 1,
            borderColor: badgePalette.border,
            alignItems: 'center',
            justifyContent: 'center',
            gap: 2,
          }}
        >
          <FileIcon size={16} color={badgePalette.text} strokeWidth={2} />
          <Text
            style={{
              fontFamily: fonts.monoMedium,
              fontSize: 9.5,
              color: badgePalette.text,
            }}
          >
            {asset.fileType}
          </Text>
        </View>

        {/* Details */}
        <View style={{ flex: 1, minWidth: 0, gap: 4 }}>
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 6,
            }}
          >
            <View style={{ flex: 1, flexShrink: 1, flexDirection: 'row', alignItems: 'center', gap: 6, minWidth: 0 }}>
              <Text
                numberOfLines={1}
                style={{
                  fontFamily: fonts.monoMedium,
                  fontSize: 11,
                  color: tokens.accentText,
                }}
              >
                {asset.courseCode}
              </Text>
              <Text
                numberOfLines={1}
                style={{
                  flexShrink: 1,
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11,
                  color: tokens.inkMuted,
                }}
              >
                • {asset.category}
              </Text>
            </View>

            {/* Uploader Role Badge */}
            <View
              style={{
                flexShrink: 0,
                flexDirection: 'row',
                alignItems: 'center',
                gap: 3,
                backgroundColor:
                  asset.uploaderRole === 'Faculty'
                    ? tokens.accentSoft
                    : tokens.chipFill,
                borderWidth: 1,
                borderColor:
                  asset.uploaderRole === 'Faculty'
                    ? tokens.accentBorder
                    : tokens.chipBorder,
                paddingHorizontal: 7,
                paddingVertical: 2.5,
                borderRadius: 999,
              }}
            >
              {asset.uploaderRole === 'Faculty' ? (
                <ShieldCheck size={10.5} color={tokens.accentText} />
              ) : (
                <User size={10.5} color={tokens.inkSecondary} />
              )}
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 10,
                  color:
                    asset.uploaderRole === 'Faculty'
                      ? tokens.accentText
                      : tokens.inkSecondary,
                }}
              >
                {asset.uploaderRole}
              </Text>
            </View>
          </View>

          <Text
            numberOfLines={2}
            style={{
              fontFamily: fonts.displaySemiBold,
              fontSize: 14.5,
              lineHeight: 20,
              letterSpacing: -0.2,
              color: tokens.inkPrimary,
            }}
          >
            {asset.title}
          </Text>
        </View>
      </View>

      {/* Bottom Metadata + Offline Cache Toggle */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 8,
          paddingTop: 8,
          borderTopWidth: 1,
          borderTopColor: tokens.divider,
        }}
      >
        <Text
          numberOfLines={1}
          style={{
            flex: 1,
            flexShrink: 1,
            fontFamily: fonts.monoRegular,
            fontSize: 11,
            color: tokens.inkMuted,
            ...TABULAR_NUMS,
          }}
        >
          {asset.sizeLabel} • {asset.uploadedAt}
        </Text>

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              gap: 5,
              paddingHorizontal: 9,
              paddingVertical: 4,
              borderRadius: 999,
              backgroundColor: asset.offlineCached
                ? tokens.status.completed.bg
                : tokens.chipFill,
              borderWidth: 1,
              borderColor: asset.offlineCached
                ? tokens.status.completed.border
                : tokens.chipBorder,
            }}
          >
            {asset.offlineCached ? (
              <CheckCircle2
                size={12.5}
                color={tokens.status.completed.text}
                strokeWidth={2.2}
              />
            ) : (
              <Cloud
                size={12.5}
                color={tokens.inkSecondary}
                strokeWidth={2}
              />
            )}
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 10.5,
                color: asset.offlineCached
                  ? tokens.status.completed.text
                  : tokens.inkSecondary,
              }}
            >
              {asset.offlineCached ? 'Saved Offline' : 'Cloud'}
            </Text>
          </View>

          {canDelete && (
            <Pressable
              onPress={(e) => {
                e.stopPropagation?.();
                onDelete(asset.id);
              }}
              accessibilityLabel={`Delete ${asset.title}`}
              hitSlop={8}
              style={({ pressed }) => ({
                width: 28,
                height: 28,
                borderRadius: 8,
                backgroundColor: tokens.status.urgent.bg,
                borderWidth: 1,
                borderColor: tokens.status.urgent.border,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.75 : 1,
              })}
            >
              <Trash2 size={13} color={tokens.status.urgent.text} />
            </Pressable>
          )}
        </View>
      </View>
    </Pressable>
  );
});

export default function AssetsScreen() {
  const {
    fonts,
    tokens,
    role,
    profile,
    searchQuery,
    assets,
    classSubjects: subjects,
    deleteAsset,
    openPreviewAsset,
    refreshRemoteData,
  } = useApp();
  const isAdmin = role === 'admin';

  const [localSearch, setLocalSearch] = useState('');
  const [searchFocused, setSearchFocused] = useState(false);
  const [selectedCategory, setSelectedCategory] =
    useState<AssetCategoryFilter>('All');
  const [selectedSubject, setSelectedSubject] = useState<SubjectName | null>(
    null
  );
  const [refreshing, setRefreshing] = useState(false);

  const handleRefresh = useCallback(async () => {
    setRefreshing(true);
    try {
      await refreshRemoteData();
    } finally {
      setRefreshing(false);
    }
  }, [refreshRemoteData]);

  const combinedSearch = (localSearch || searchQuery).trim().toLowerCase();

  // Compute live folder counts & sizes in O(N) using a single Map pass
  const folderStats = useMemo(() => {
    const statsBySubject = new Map<string, { count: number; totalSize: number }>();
    for (const asset of assets) {
      const prev = statsBySubject.get(asset.subject);
      if (prev) {
        prev.count += 1;
        prev.totalSize += asset.sizeMb;
      } else {
        statsBySubject.set(asset.subject, { count: 1, totalSize: asset.sizeMb });
      }
    }

    const baseCourses = [...subjects];
    if (
      statsBySubject.has('General') &&
      !baseCourses.some((c) => c.subject === 'General')
    ) {
      baseCourses.push({
        id: 'folder-general',
        code: 'GEN',
        subject: 'General',
        shortLabel: 'General',
        instructor: 'Class / Faculty',
      });
    }
    return baseCourses.map((course) => {
      const entry = statsBySubject.get(course.subject);
      const fileCount = entry?.count ?? 0;
      const totalSize = entry?.totalSize ?? 0;
      return {
        ...course,
        fileCount,
        totalSizeLabel: `${totalSize.toFixed(1)} MB`,
      };
    });
  }, [assets, subjects]);

  const filteredAssets = useMemo(() => {
    return assets.filter((asset) => {
      const matchCategory =
        selectedCategory === 'All' || asset.category === selectedCategory;
      const matchSubject =
        !selectedSubject || asset.subject === selectedSubject;
      const matchQuery =
        !combinedSearch ||
        asset.title.toLowerCase().includes(combinedSearch) ||
        asset.subject.toLowerCase().includes(combinedSearch) ||
        asset.courseCode.toLowerCase().includes(combinedSearch) ||
        asset.uploaderName.toLowerCase().includes(combinedSearch);
      return matchCategory && matchSubject && matchQuery;
    });
  }, [assets, selectedCategory, selectedSubject, combinedSearch]);

  const hasActiveFilter =
    localSearch.trim().length > 0 ||
    selectedCategory !== 'All' ||
    selectedSubject !== null;

  const listHeader = useMemo(
    () => (
    <View>
        {/* Dedicated Search Input */}
        <View style={{ paddingHorizontal: 16, paddingTop: 12 }}>
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              backgroundColor: tokens.surface,
              borderRadius: 10,
              borderWidth: 1,
              borderColor: searchFocused ? tokens.inkPrimary : tokens.surfaceBorder,
              paddingHorizontal: 12,
              height: 40,
              gap: 8,
            }}
          >
            <Search size={14} color={tokens.inkMuted} />
            <TextInput
              value={localSearch}
              onChangeText={setLocalSearch}
              onFocus={() => setSearchFocused(true)}
              onBlur={() => setSearchFocused(false)}
              placeholder="Search notes, PYQs, lab manuals..."
              placeholderTextColor={tokens.inkMuted}
              style={{
                flex: 1,
                fontFamily: fonts.bodyRegular,
                fontSize: 13.5,
                color: tokens.inkPrimary,
                paddingVertical: 0,
              }}
            />
            {localSearch.length > 0 && (
              <Pressable
                onPress={() => setLocalSearch('')}
                hitSlop={8}
                accessibilityRole="button"
                accessibilityLabel="Clear search"
              >
                <X size={14} color={tokens.inkMuted} />
              </Pressable>
            )}
          </View>
        </View>

        {/* Category Filter Pills */}
        <ScrollView
          horizontal
          showsHorizontalScrollIndicator={false}
          contentContainerStyle={{
            paddingHorizontal: 16,
            paddingTop: 10,
            paddingBottom: 6,
            gap: 8,
          }}
        >
          {ASSET_CATEGORIES.map((category) => {
            const active = selectedCategory === category;
            return (
              <Pressable
                key={category}
                onPress={() => {
                  triggerSelectionHaptic();
                  setSelectedCategory(category);
                }}
                style={({ pressed }) => ({
                  height: 30,
                  paddingHorizontal: 12,
                  alignItems: 'center',
                  justifyContent: 'center',
                  borderRadius: 999,
                  backgroundColor: active ? tokens.inkPrimary : tokens.surface,
                  borderWidth: 1,
                  borderColor: active ? tokens.inkPrimary : tokens.surfaceBorder,
                  opacity: pressed ? 0.85 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                    fontSize: 12,
                    color: active ? tokens.canvas : tokens.inkSecondary,
                  }}
                >
                  {category}
                </Text>
              </Pressable>
            );
          })}
        </ScrollView>

        {/* Horizontal Subject Folders Row */}
        <View style={{ marginTop: 8 }}>
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              paddingHorizontal: 16,
              marginBottom: 8,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.displaySemiBold,
                fontSize: 14.5,
                letterSpacing: -0.2,
                color: tokens.inkPrimary,
              }}
            >
              Folders
            </Text>
            {selectedSubject && (
              <Pressable
                onPress={() => {
                  triggerSelectionHaptic();
                  setSelectedSubject(null);
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.accentText,
                  }}
                >
                  Show all folders
                </Text>
              </Pressable>
            )}
          </View>

          <ScrollView
            horizontal
            showsHorizontalScrollIndicator={false}
            contentContainerStyle={{
              paddingHorizontal: 16,
              gap: 10,
            }}
          >
            {folderStats.map((folder) => {
              const active = selectedSubject === folder.subject;
              return (
                <Pressable
                  key={folder.code}
                  onPress={() => {
                    triggerSelectionHaptic();
                    setSelectedSubject((prev) =>
                      prev === folder.subject ? null : folder.subject
                    );
                  }}
                  style={({ pressed }) => ({
                    width: 156,
                    backgroundColor: active ? tokens.surfaceElevated : tokens.surface,
                    borderRadius: 12,
                    borderWidth: 1,
                    borderColor: active
                      ? tokens.inkPrimary
                      : tokens.surfaceBorder,
                    padding: 12,
                    gap: 8,
                    opacity: pressed ? 0.88 : 1,
                  })}
                >
                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                    }}
                  >
                    <View
                      style={{
                        width: 28,
                        height: 28,
                        borderRadius: 7,
                        backgroundColor: active
                          ? tokens.inkPrimary
                          : tokens.chipFill,
                        borderWidth: 1,
                        borderColor: active
                          ? tokens.inkPrimary
                          : tokens.chipBorder,
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <Folder
                        size={14}
                        color={active ? tokens.canvas : tokens.inkSecondary}
                        strokeWidth={2}
                      />
                    </View>
                    <Text
                      style={{
                        fontFamily: fonts.monoMedium,
                        fontSize: 10.5,
                        color: active ? tokens.inkPrimary : tokens.inkMuted,
                      }}
                    >
                      {folder.code}
                    </Text>
                  </View>

                  <View>
                    <Text
                      numberOfLines={1}
                      style={{
                        fontFamily: fonts.displaySemiBold,
                        fontSize: 13,
                        color: tokens.inkPrimary,
                      }}
                    >
                      {folder.shortLabel}
                    </Text>
                    <Text
                      style={{
                        fontFamily: fonts.monoRegular,
                        fontSize: 10.5,
                        color: tokens.inkMuted,
                        marginTop: 2,
                        ...TABULAR_NUMS,
                      }}
                    >
                      {folder.fileCount} files • {folder.totalSizeLabel}
                    </Text>
                  </View>
                </Pressable>
              );
            })}
          </ScrollView>
        </View>

        {/* Asset Cards Feed Header */}
        <View style={{ paddingHorizontal: 16, marginTop: 16, marginBottom: 10 }}>
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
            }}
          >
            <Text
              style={{
                fontFamily: fonts.displaySemiBold,
                fontSize: 15,
                letterSpacing: -0.2,
                color: tokens.inkPrimary,
              }}
            >
              {selectedSubject ? `${selectedSubject} Files` : 'Recent Uploads'}
            </Text>
            <Text
              style={{
                fontFamily: fonts.monoRegular,
                fontSize: 11.5,
                color: tokens.inkMuted,
                ...TABULAR_NUMS,
              }}
            >
              {filteredAssets.length} items
            </Text>
          </View>
        </View>
    </View>
    ),
    [
      filteredAssets.length,
      folderStats,
      fonts,
      localSearch,
      searchFocused,
      selectedCategory,
      selectedSubject,
      tokens,
    ]
  );

  const keyExtractor = useCallback((item: AssetItem) => item.id, []);

  const renderAssetItem = useCallback(
    ({ item }: { item: AssetItem }) => {
      const canDeleteItem =
        isAdmin ||
        (role === 'cr_faculty' &&
          Boolean(item.roomId && item.roomId === profile.roomId));
      return (
        <View style={{ paddingHorizontal: 16, marginBottom: 10 }}>
          <AssetCard
            asset={item}
            canDelete={canDeleteItem}
            onOpen={openPreviewAsset}
            onDelete={deleteAsset}
          />
        </View>
      );
    },
    [deleteAsset, isAdmin, openPreviewAsset, profile.roomId, role]
  );

  return (
    <SafeAreaView
      edges={['top']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      <AppHeader title="Assets" />

      <FlatList
        data={filteredAssets}
        keyExtractor={keyExtractor}
        ListHeaderComponent={listHeader}
        showsVerticalScrollIndicator={false}
        initialNumToRender={8}
        maxToRenderPerBatch={8}
        windowSize={7}
        removeClippedSubviews
        contentContainerStyle={{
          paddingBottom: 112,
        }}
        refreshControl={
          <RefreshControl
            refreshing={refreshing}
            onRefresh={handleRefresh}
            tintColor={tokens.accentText}
          />
        }
        renderItem={renderAssetItem}
        ListEmptyComponent={
          <View style={{ paddingHorizontal: 16 }}>
            <View
              style={{
                backgroundColor: tokens.surface,
                borderRadius: 18,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                padding: 24,
                alignItems: 'center',
                gap: 8,
              }}
            >
              <CartoonBooksBuddy size={84} />
              <Text
                style={{
                  fontFamily: fonts.displaySemiBold,
                  fontSize: 14.5,
                  color: tokens.inkPrimary,
                }}
              >
                {hasActiveFilter ? 'No matching assets' : 'No assets'}
              </Text>
              {hasActiveFilter && (
                <Pressable
                  onPress={() => {
                    triggerSelectionHaptic();
                    setLocalSearch('');
                    setSelectedCategory('All');
                    setSelectedSubject(null);
                  }}
                  accessibilityRole="button"
                  style={{
                    marginTop: 4,
                    paddingHorizontal: 14,
                    paddingVertical: 7,
                    borderRadius: 999,
                    backgroundColor: tokens.accentSoft,
                    borderWidth: 1,
                    borderColor: tokens.accentBorder,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 12,
                      color: tokens.accentText,
                    }}
                  >
                    Reset filters
                  </Text>
                </Pressable>
              )}
            </View>
          </View>
        }
      />
    </SafeAreaView>
  );
}
