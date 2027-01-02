// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'Privi';

  @override
  String get visible => '可见';

  @override
  String get invisible => '私密';

  @override
  String get settings => '设置';

  @override
  String get more => '更多';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get create => '创建';

  @override
  String get continueAction => '继续';

  @override
  String get enable => '启用';

  @override
  String get notNow => '暂不';

  @override
  String get close => '关闭';

  @override
  String get retry => '重试';

  @override
  String get done => '完成';

  @override
  String get next => '下一步';

  @override
  String get clear => '清除';

  @override
  String get select => '选择';

  @override
  String get selectAll => '全选';

  @override
  String get search => '搜索';

  @override
  String get searchNameHint => '搜索名称…';

  @override
  String get closeSearch => '关闭搜索';

  @override
  String get sort => '排序';

  @override
  String get multiSort => '多重排序';

  @override
  String get style => '样式';

  @override
  String get layoutStyle => '布局样式';

  @override
  String columnsCount(int count) {
    return '$count 列';
  }

  @override
  String get multiSelectItems => '多选项目';

  @override
  String get photosOnly => '仅照片';

  @override
  String get videosOnly => '仅视频';

  @override
  String get photosOnlyTapVideos => '仅照片 · 点按切换视频';

  @override
  String get videosOnlyTapPhotos => '仅视频 · 点按切换照片';

  @override
  String get newAlbum => '新建相册';

  @override
  String get newVaultAlbum => '新建私密相册';

  @override
  String get albumNameHint => '相册名称';

  @override
  String get rename => '重命名';

  @override
  String get renameAlbum => '重命名相册';

  @override
  String get deleteAlbum => '删除相册';

  @override
  String get deleteAlbumSubtitle => '媒体仍保留在“全部媒体”中';

  @override
  String get shuffle => '随机播放';

  @override
  String get restore => '还原';

  @override
  String get restoreAlbumTitle => '还原相册？';

  @override
  String restoreAlbumBody(int count, String name) {
    return '将“$name”中的 $count 项取消隐藏并还原到系统图库。';
  }

  @override
  String get unhideAllInAlbum => '还原此相册中的全部项目';

  @override
  String get pinToTop => '置顶';

  @override
  String get unpin => '取消置顶';

  @override
  String get pinnedToTop => '已置顶';

  @override
  String get unpinned => '已取消置顶';

  @override
  String get noMediaToPlay => '没有可播放的媒体';

  @override
  String get nothingToRestore => '没有可还原的内容';

  @override
  String restoredItems(int count) {
    return '已还原 $count 项';
  }

  @override
  String itemsCount(int count) {
    return '$count 项';
  }

  @override
  String errorWithDetails(String error) {
    return '错误：$error';
  }

  @override
  String get hide => '隐藏';

  @override
  String get hiding => '正在隐藏…';

  @override
  String get resolvingMedia => '正在准备媒体…';

  @override
  String get unhiding => '正在取消隐藏…';

  @override
  String hidingParallel(int workers) {
    return '正在隐藏（×$workers）…';
  }

  @override
  String get hideFolderTitle => '隐藏文件夹？';

  @override
  String hideFolderBody(String name, int count) {
    return '将“$name”中的媒体从系统图库隐藏（共 $count 项）。';
  }

  @override
  String get moveFolderToVault => '将此文件夹移入私密保险库';

  @override
  String get permissionNeeded => '需要权限';

  @override
  String get permissionNeededBody => 'Privi 需要权限才能从系统图库隐藏照片和视频。请在设置中允许后重试。';

  @override
  String get openSettings => '打开设置';

  @override
  String get openSystemSettings => '打开系统设置';

  @override
  String get grantPermission => '授予权限';

  @override
  String get allowGalleryAccess => '允许访问图库';

  @override
  String get allowGalleryAccessBody => '“可见”会列出你的照片或视频文件夹。请授予权限以便浏览和隐藏。';

  @override
  String get limitedPhotosAccess => '仅可访问已选择的照片';

  @override
  String get mediaNotAvailableOffline => '原始媒体尚未下载到本机';

  @override
  String get sourceStillPresent => '私密副本已保存，原件仍在照片中';

  @override
  String get privateCopyVerificationFailed => '无法验证私密副本';

  @override
  String get operationUnavailableOnPlatform => '当前平台不支持此操作';

  @override
  String get noPhotoFolders => '未找到照片文件夹';

  @override
  String get noVideoFolders => '未找到视频文件夹';

  @override
  String couldNotLoadGallery(String error) {
    return '无法加载图库：$error';
  }

  @override
  String get noMediaToHide => '没有可隐藏的媒体';

  @override
  String get couldNotOpenFilesToHide => '无法打开要隐藏的文件';

  @override
  String get couldNotOpenPathsToRename => '无法打开要重命名的文件路径。';

  @override
  String get couldNotHideMedia => '无法隐藏媒体，请重试。';

  @override
  String get nothingHidden => '未隐藏任何内容';

  @override
  String hiddenToAlbum(String name) {
    return '已隐藏 → 私密 / $name';
  }

  @override
  String hiddenCountToAlbum(int count, String name) {
    return '已隐藏 $count 项 → 私密 / $name';
  }

  @override
  String hiddenSharedItems(int count) {
    return '已隐藏 $count 个分享项';
  }

  @override
  String get unlockToHideShared => '解锁后即可隐藏分享的媒体';

  @override
  String get unhide => '取消隐藏';

  @override
  String unhiddenItems(int count) {
    return '已取消隐藏 $count 项';
  }

  @override
  String get share => '分享';

  @override
  String get delete => '删除';

  @override
  String get deleteFromDeviceTitle => '从设备删除？';

  @override
  String deleteFromDeviceBody(int count) {
    return '将从系统图库永久删除 $count 项。此操作无法撤销。';
  }

  @override
  String deleteFailed(String error) {
    return '删除失败：$error';
  }

  @override
  String get noItemsDeleted => '未删除任何项目';

  @override
  String deletedItems(int count) {
    return '已删除 $count 项';
  }

  @override
  String selectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get noMatches => '无匹配结果';

  @override
  String get noPhotosInFolder => '此文件夹中没有照片';

  @override
  String get noVideosInFolder => '此文件夹中没有视频';

  @override
  String get playPlaylist => '播放列表';

  @override
  String get playPlaylistShuffleOn => '以随机播放开始？';

  @override
  String get playPlaylistShuffleOff => '以顺序播放开始？可在播放器中切换。';

  @override
  String get inOrder => '顺序';

  @override
  String get noExternalPlayer => '未找到外部播放器 — 改用应用内播放';

  @override
  String get openedExternalPlayer => '已在外部打开';

  @override
  String get rate => '评分';

  @override
  String get details => '详情';

  @override
  String get moveToAlbum => '移到相册';

  @override
  String get moveToRecycleBin => '移到回收站';

  @override
  String get deleteForever => '永久删除';

  @override
  String get setAsCover => '设为封面';

  @override
  String get coverUpdated => '封面已更新';

  @override
  String get unhideRestoreOriginal => '取消隐藏（还原原始名称）';

  @override
  String restoredCount(int count) {
    return '已还原 $count';
  }

  @override
  String movedToRecycleBinCount(int count) {
    return '已将 $count 项移到回收站';
  }

  @override
  String deletedForeverCount(int count) {
    return '已永久删除 $count 项';
  }

  @override
  String movedToAlbumCount(int count) {
    return '已将 $count 项移到相册';
  }

  @override
  String get createUserAlbumFirst => '请先创建用户相册';

  @override
  String get createAnotherAlbumFirst => '请先创建另一个相册';

  @override
  String get noMediaYet => '暂无媒体';

  @override
  String get noFavoritesYet => '暂无收藏';

  @override
  String get recycleBinEmpty => '回收站为空';

  @override
  String get noFavoritesHint => '长按媒体并用爱心评分。';

  @override
  String get recycleEmptyHint => '软删除的项目会出现在这里。';

  @override
  String get noMediaHint => '从“可见”标签隐藏媒体。';

  @override
  String get favorites => '收藏';

  @override
  String get allMedia => '全部媒体';

  @override
  String get recycleBin => '回收站';

  @override
  String get hearts => '爱心';

  @override
  String get unrated => '未评分';

  @override
  String get all => '全部';

  @override
  String get emptyRecycleBin => '清空回收站';

  @override
  String get emptyRecycleBinTitle => '清空回收站？';

  @override
  String get emptyRecycleBinBody => '永久删除所有软删除项目。';

  @override
  String purgedItems(int count) {
    return '已清理 $count 项';
  }

  @override
  String get sortNewestFirst => '最新优先';

  @override
  String get sortOldestFirst => '最早优先';

  @override
  String get sortNameAsc => '名称 A–Z';

  @override
  String get sortNameDesc => '名称 Z–A';

  @override
  String get sortHighestRating => '评分从高到低';

  @override
  String get sortLowestRating => '评分从低到高';

  @override
  String get albumSortNewest => '相册从新到旧';

  @override
  String get albumSortOldest => '相册从旧到新';

  @override
  String get albumSortCustom => '自定义顺序';

  @override
  String get arrangeOrder => '整理顺序';

  @override
  String get listView => '列表';

  @override
  String get mosaicView => '马赛克';

  @override
  String get unsavedChanges => '尚未保存';

  @override
  String get discardChanges => '放弃';

  @override
  String get unsavedChangesBody => '放弃新的顺序？';

  @override
  String get orderSaved => '顺序已保存';

  @override
  String get addToGroup => '加入合集';

  @override
  String get newGroup => '新建合集';

  @override
  String get manageGroup => '管理合集';

  @override
  String get addAlbums => '添加相册';

  @override
  String get noAlbumsToAdd => '没有可添加的相册';

  @override
  String addedAlbums(int count) {
    return '已添加 $count 个相册';
  }

  @override
  String get removedFromGroup => '已移出合集';

  @override
  String get newGroupCreated => '合集已创建';

  @override
  String get groupNameHint => '合集名称';

  @override
  String get renameGroup => '重命名合集';

  @override
  String get dissolveGroup => '解散合集';

  @override
  String get dissolveGroupBody => '相册将回到主页，不会删除任何内容。';

  @override
  String get removeFromGroup => '移出合集';

  @override
  String get emptyGroup => '暂无相册';

  @override
  String albumsCount(int count) {
    return '$count 个相册';
  }

  @override
  String sortsCount(int count) {
    return '$count 项排序';
  }

  @override
  String progressOkSkipFail(int imported, int skipped, int failed) {
    return '成功 $imported · 跳过 $skipped · 失败 $failed';
  }

  @override
  String failedItems(int count) {
    return '失败 $count 项';
  }

  @override
  String get drawPattern => '绘制图案';

  @override
  String get confirmPattern => '确认图案';

  @override
  String get redrawPattern => '重新绘制图案';

  @override
  String get drawYourPattern => '绘制你的图案';

  @override
  String get enterYourPin => '输入 PIN';

  @override
  String get connectAtLeast4Dots => '至少连接 4 个点';

  @override
  String get unlockWithBiometric => '使用生物识别解锁';

  @override
  String get forgotPattern => '忘记图案？';

  @override
  String get forgotPatternTitle => '忘记图案？';

  @override
  String get forgotPatternBody =>
      '请使用手机的指纹、面容或屏幕锁验证身份，然后可绘制新的保险库图案。\n\n媒体仍保留在设备上；仅重置保险库解锁图案。';

  @override
  String get enableBiometricTitle => '启用生物识别解锁？';

  @override
  String get enableBiometricBody => '使用指纹或面容更快解锁。图案仍可作为备用解锁方式。';

  @override
  String get biometricNotEnabled => '未启用生物识别 — 可在设置中重试';

  @override
  String get patternsDidNotMatch => '图案不匹配 — 请重试';

  @override
  String get drawNewPatternProtect => '绘制新图案以保护保险库';

  @override
  String get sectionSecurity => '安全';

  @override
  String get sectionDisplay => '显示';

  @override
  String get sectionPlayback => '播放';

  @override
  String get sectionStorage => '存储';

  @override
  String get sectionAbout => '关于';

  @override
  String get lockNow => '立即锁定';

  @override
  String get changePattern => '更改图案';

  @override
  String get rootUnlockCredential => '主解锁凭据';

  @override
  String get biometricUnlock => '生物识别解锁';

  @override
  String get autoLock => '自动锁定';

  @override
  String get autoLockImmediately => '立即';

  @override
  String autoLockSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String autoLockMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String autoLockMinutesPlural(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get blockScreenshots => '阻止截屏';

  @override
  String get blockScreenshotsSubtitle => 'FLAG_SECURE — 在最近任务中隐藏内容';

  @override
  String get protectAppPreview => '保护后台预览';

  @override
  String get protectAppPreviewSubtitle => '隐藏后台预览，不阻止截屏';

  @override
  String get mediaGridColumns => '默认网格列数';

  @override
  String get albumColumns => '相册列数';

  @override
  String get preferExternalPlayer => '优先使用外部播放器';

  @override
  String get inAppPlayback => '应用内播放';

  @override
  String get externalPlaybackUnsupported => '外部播放不可用';

  @override
  String get shuffleByDefault => '默认随机播放';

  @override
  String get slideshowDelay => '幻灯片间隔';

  @override
  String get recycleRetention => '回收站保留时间';

  @override
  String get vaultSize => '保险库大小';

  @override
  String get exportVault => '导出保险库…';

  @override
  String get exportVaultSubtitle => '将媒体与元数据导出到文件夹';

  @override
  String get importVault => '导入保险库…';

  @override
  String get importVaultSubtitle => '从先前的导出文件夹导入';

  @override
  String get backupExportPickerTitle => '选择备份文件夹';

  @override
  String get backupRestorePickerTitle => '选择备份文件夹';

  @override
  String get backupExportProgressTitle => '导出保险库';

  @override
  String get backupRestoreProgressTitle => '恢复保险库';

  @override
  String get backupExportCompleteTitle => '备份已验证';

  @override
  String get backupRestoreCompleteTitle => '恢复完成';

  @override
  String get backupExportErrorTitle => '导出失败';

  @override
  String get backupRestoreErrorTitle => '恢复失败';

  @override
  String get backupCancelledTitle => '已取消';

  @override
  String get backupCancelledBody => '未保存任何更改。';

  @override
  String get backupCancelling => '正在完成当前文件…';

  @override
  String get backupStagePreparing => '正在准备';

  @override
  String get backupStageCheckingSource => '正在检查源文件';

  @override
  String get backupStageCopying => '正在复制媒体';

  @override
  String get backupStageWritingManifest => '正在写入清单';

  @override
  String get backupStageCheckingBackup => '正在检查备份';

  @override
  String get backupStageRestoring => '正在恢复媒体';

  @override
  String get backupStageComplete => '已完成';

  @override
  String get backupProgressLabel => '备份进度';

  @override
  String backupProgressCount(int completed, int total) {
    return '$completed / $total';
  }

  @override
  String backupItemCount(int count) {
    return '$count 项';
  }

  @override
  String get backupChecksumVerified => '已检查 SHA-256';

  @override
  String get backupCheckedWithoutChecksum => '文件已检查 · 无校验值';

  @override
  String get backupUnknownItem => '未知项目';

  @override
  String get backupFolderSelectionFailed => '无法打开文件夹，请重试';

  @override
  String get backupManifestMissing => '未找到 Privi 备份清单。';

  @override
  String get backupManifestMalformed => '备份清单无效。';

  @override
  String backupManifestMalformedItem(String name) {
    return '清单项目无效：$name';
  }

  @override
  String get backupVersionUnsupported => '不支持此备份版本。';

  @override
  String backupSourceMissing(String name) {
    return '源文件缺失：$name';
  }

  @override
  String backupSourceUnreadable(String name) {
    return '无法读取源文件：$name';
  }

  @override
  String backupSourceEmpty(String name) {
    return '源文件为空：$name';
  }

  @override
  String backupSourceChanged(String name) {
    return '导出期间源文件发生变化：$name';
  }

  @override
  String backupPayloadMissing(String name) {
    return '备份文件缺失：$name';
  }

  @override
  String backupPayloadUnreadable(String name) {
    return '无法读取备份文件：$name';
  }

  @override
  String backupPayloadEmpty(String name) {
    return '备份文件为空：$name';
  }

  @override
  String backupPayloadLengthMismatch(String name) {
    return '备份文件大小不符：$name';
  }

  @override
  String backupPayloadDigestMismatch(String name) {
    return '备份文件校验值不符：$name';
  }

  @override
  String backupUnsafePath(String name) {
    return '备份路径不安全：$name';
  }

  @override
  String backupDestinationConflict(String name) {
    return '请选择空文件夹。已有项目：$name';
  }

  @override
  String get backupExportWriteFailed => '无法写入备份，请检查文件夹权限和剩余空间。';

  @override
  String get backupRestoreWriteFailed => '无法恢复备份，请检查存储权限和剩余空间。';

  @override
  String get backupExportFailedGeneric => '导出失败，请检查源文件后重试。';

  @override
  String get backupRestoreFailedGeneric => '恢复失败，请检查备份后重试。';

  @override
  String get backupPermissionNeededBody =>
      'Privi 需要所有文件访问权限才能导出或恢复备份文件夹。请在设置中允许后重试。';

  @override
  String get scanOrphans => '扫描孤立隐藏文件';

  @override
  String get scanningOrphans => '正在扫描孤立隐藏文件…';

  @override
  String get recoverVault => '重装后恢复保险库';

  @override
  String get recoverVaultSubtitle => '重新索引仍在 .privateheart_vault 中的媒体';

  @override
  String get recoverVaultBody =>
      '扫描磁盘上的保险库文件夹，把缺失项带回 Invisible。卸载重装后文件仍在手机上时使用。';

  @override
  String get recoverAndUnhide => '恢复并还原到图库';

  @override
  String get recoverAndUnhideSubtitle => '重新索引保险库文件并取消隐藏';

  @override
  String get recoverAndUnhideBody =>
      '重新索引保险库文件夹中的文件，再移回公共目录（下载/已知原路径）。重装后若希望图库再次可见时使用。';

  @override
  String get recoveringVault => '正在恢复保险库文件…';

  @override
  String get repairCaptureDates => '修复拍摄日期';

  @override
  String get repairCaptureDatesSubtitle => '按原始拍摄时间修正保险库排序（非隐藏时间）';

  @override
  String get repairingCaptureDates => '正在修复拍摄日期…';

  @override
  String get author => '作者';

  @override
  String get license => '许可证';

  @override
  String get couldNotOpenBrowser => '无法打开浏览器';

  @override
  String versionLabel(String version) {
    return '版本 $version';
  }

  @override
  String patchLabel(int number) {
    return '补丁 $number';
  }

  @override
  String get checkUpdates => '检查更新';

  @override
  String get updateAvailableTitle => '有可用更新';

  @override
  String get updateDownloadPrompt => '立即下载并重启？';

  @override
  String get updateDownloadRelaunchPrompt => '立即下载？重新打开后生效。';

  @override
  String appReleasePrompt(String version) {
    return 'GitHub 已发布 Privi $version';
  }

  @override
  String get later => '稍后';

  @override
  String get updateAction => '更新';

  @override
  String get viewRelease => '查看';

  @override
  String get upToDate => '已是最新版本';

  @override
  String get updateRestartFailed => '重启失败，请重新打开';

  @override
  String get updateRelaunchRequired => '更新已下载，请重新打开应用';

  @override
  String get updatesUnavailable => '此版本不支持更新';

  @override
  String get updateCheckFailed => '检查失败';

  @override
  String get updateDownloadFailed => '更新失败';

  @override
  String authorLabel(String author) {
    return '作者：$author';
  }

  @override
  String scanFailed(String error) {
    return '扫描失败：$error';
  }

  @override
  String get playing => '正在播放';

  @override
  String get emptyPlaylist => '播放列表为空';

  @override
  String get openExternal => '外部打开';

  @override
  String get previousMedia => '上一项';

  @override
  String get nextMedia => '下一项';

  @override
  String get play => '播放';

  @override
  String get pause => '暂停';

  @override
  String get portrait => '竖屏';

  @override
  String get landscape => '横屏';

  @override
  String get videoDisplayMode => '画面比例';

  @override
  String get videoFit => '最佳适配';

  @override
  String get videoFill => '填满（拉伸）';

  @override
  String get videoOriginal => '原始大小';

  @override
  String get videoRatioFourThree => '4:3';

  @override
  String get videoRatioSixteenNine => '16:9';

  @override
  String get playerSettings => '播放设置';

  @override
  String get doubleTapSeek => '双击跳转';

  @override
  String get dragSeek => '拖动跳转';

  @override
  String get playbackSpeed => '播放速度';

  @override
  String get mute => '静音';

  @override
  String get loopVideo => '循环播放';

  @override
  String get typeLabel => '类型';

  @override
  String get typeVideo => '视频';

  @override
  String get typeImage => '图片';

  @override
  String get nameLabel => '名称';

  @override
  String get sizeLabel => '大小';

  @override
  String get pathLabel => '路径';

  @override
  String get ratingLabel => '评分';

  @override
  String get currentPattern => '当前图案';

  @override
  String get newPattern => '新图案';

  @override
  String get confirmNewPattern => '确认新图案';

  @override
  String get patternUpdated => '图案已更新';

  @override
  String get newPatternsDidNotMatch => '新图案不匹配';

  @override
  String get drawCurrentPattern => '绘制当前图案以继续';

  @override
  String get drawSamePatternAgain => '请再次绘制相同图案';

  @override
  String get currentPin => '当前 PIN';

  @override
  String get enterPinThenPattern => '输入 PIN，然后设置新图案';

  @override
  String get pin => 'PIN';

  @override
  String get retention => '保留时间';

  @override
  String get language => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageZhCn => '简体中文';

  @override
  String get languageZhHk => '繁體中文（香港）';

  @override
  String get verifyIdentity => '验证身份';

  @override
  String get unlockPrivi => '解锁 Privi';

  @override
  String get biometricAvailable => '可用时使用指纹 / 面容';

  @override
  String get biometricUnavailable => '此设备不可用';

  @override
  String get biometricCancelled => '未启用生物识别（已取消或失败）';

  @override
  String get biometricUpdateFailed => '无法更新生物识别设置';

  @override
  String get externalPlayerSubtitle => '将视频交给 VLC / 系统播放器';

  @override
  String get scanOrphansSubtitle => '查找库中缺失的保险库文件';

  @override
  String retentionDays(int days) {
    return '$days 天';
  }

  @override
  String get retention1Day => '1 天';

  @override
  String secondsCount(int n) {
    return '$n 秒';
  }

  @override
  String secondCount(int n) {
    return '$n 秒';
  }

  @override
  String get empty => '清空';

  @override
  String get couldNotOpenExternally => '无法用外部应用打开 — 改用应用内预览';

  @override
  String get openWith => '打开方式';

  @override
  String get playVideoWith => '播放视频';

  @override
  String get calculating => '计算中…';

  @override
  String get cancelled => '已取消';

  @override
  String get restoredToGallery => '已还原到图库';

  @override
  String get couldNotUnhideFile => '无法取消隐藏文件';

  @override
  String get favoriteToggle => '收藏';

  @override
  String ratedHearts(int rating) {
    return '已评 $rating / 3 心';
  }

  @override
  String get confirmBiometricEnable => '确认以启用生物识别解锁';

  @override
  String get confirmResetPattern => '确认身份以重置 Privi 图案';

  @override
  String get wrongPattern => '图案错误';

  @override
  String get wrongPin => 'PIN 错误';

  @override
  String get noSystemLock => '请先在 Android 设置中启用屏幕锁定';

  @override
  String get systemAuthCancelled => '系统验证已取消';

  @override
  String get scanFailedShort => '扫描失败';

  @override
  String get screenshotSettingFailed => '无法更新截屏保护';

  @override
  String get privacySettingFailed => '无法更新后台预览保护';

  @override
  String get noOrphanVaultFiles => '未找到保险库文件';

  @override
  String recoveryResult(int recovered, int skipped, int failed) {
    return '已恢复 $recovered · 跳过 $skipped · 失败 $failed';
  }

  @override
  String galleryRecoveryResult(int restored, int skipped, int failed) {
    return '已还原 $restored · 跳过 $skipped · 失败 $failed';
  }

  @override
  String get noVaultMediaToRepair => '没有需要修复的媒体';

  @override
  String captureDateRepairResult(int fixed, int skipped, int failed) {
    return '已修复 $fixed · 跳过 $skipped · 失败 $failed';
  }

  @override
  String unlockLockout(int seconds) {
    return '请在 $seconds 秒后重试';
  }

  @override
  String get videoFitScreen => '适应屏幕（裁切）';

  @override
  String get videoTracks => '音轨与字幕';

  @override
  String get videoOrientation => '播放方向';

  @override
  String get videoDefaultOrientation => '默认播放方向';

  @override
  String get videoAutoOrientation => '自动（传感器）';

  @override
  String get videoReversePortrait => '反向竖屏';

  @override
  String get videoReverseLandscape => '反向横屏';

  @override
  String get videoSensorLandscape => '传感器横屏';

  @override
  String get videoSensorPortrait => '传感器竖屏';

  @override
  String get videoLastLocked => '上次锁定方向';

  @override
  String get videoLockOrientation => '锁定当前横竖方向';

  @override
  String get videoUnlockOrientation => '解除方向锁定';

  @override
  String get videoLockTouch => '锁定触控';

  @override
  String get videoUnlockTouch => '解锁触控';

  @override
  String get videoPictureInPicture => '画中画';

  @override
  String get videoAdvanced => '轨道与高级播放';

  @override
  String get videoAudioTracks => '音轨';

  @override
  String get videoSubtitles => '字幕';

  @override
  String get videoSubtitleOff => '关闭字幕';

  @override
  String get videoImportSubtitle => '打开外挂字幕';

  @override
  String get videoAudioDelay => '音频延迟';

  @override
  String get videoSubtitleDelay => '字幕延迟';

  @override
  String get videoDelayHelp => '正值延后，负值提前。';

  @override
  String get videoInvalidDelay => '请输入整数毫秒。';

  @override
  String get videoAbLoop => 'A–B 区间循环';

  @override
  String get videoSetA => '当前位置设为 A';

  @override
  String get videoSetB => '当前位置设为 B';

  @override
  String get videoClearAb => '清除 A–B';

  @override
  String get videoAdvancedUnavailable => '当前播放器不支持高级播放功能。';

  @override
  String get videoCopyPlaybackDiagnostics => '复制播放诊断信息';

  @override
  String get videoPlaybackDiagnosticsCopied => '播放诊断信息已复制';

  @override
  String get videoHardwareDecoding => '硬件加速';

  @override
  String get videoHardwareDecodingCompatible => '兼容模式';

  @override
  String get videoHardwareDecodingDirect => '直接硬解（实验）';

  @override
  String get videoHardwareDecodingRequested => '请求的解码器';

  @override
  String get videoHardwareDecodingActual => '实际解码器';

  @override
  String get videoHardwareDecodingUnknown => '未知';

  @override
  String get videoHardwareDecodingRefresh => '刷新解码器状态';

  @override
  String get videoHardwareDecodingSessionHelp =>
      '仅本次播放有效。切换会暂停，请手动播放。实验模式可能改变色彩或动态范围，且不保证改善流畅度。';

  @override
  String get videoHardwareDecodingUnspecifiedColor =>
      '此视频的源色彩信息未标记，无法保证直接硬解后的颜色和亮度一致。';

  @override
  String get videoHardwareDecodingDirectUnavailable =>
      '当前报告的解码格式不支持此实验（如 HDR、广色域、高位深或未启用硬解）。';

  @override
  String get videoHardwareDecodingModeUnavailable => '当前解码器请求不支持在此切换。';

  @override
  String get trim => '剪辑';

  @override
  String get trimExport => '导出';

  @override
  String get trimUndo => '撤销';

  @override
  String get trimRedo => '重做';

  @override
  String get trimSetStart => '设为起点';

  @override
  String get trimSetEnd => '设为终点';

  @override
  String get trimAddSegment => '新增片段';

  @override
  String get trimSplit => '分割';

  @override
  String get trimDeleteSegment => '删除片段';

  @override
  String get trimModeKeep => '保留标记部分';

  @override
  String get trimModeRemove => '移除标记部分';

  @override
  String get trimPreviousKeyframe => '上一个关键帧';

  @override
  String get trimNextKeyframe => '下一个关键帧';

  @override
  String get trimStepBack => '后退 0.1 秒';

  @override
  String get trimStepForward => '前进 0.1 秒';

  @override
  String get trimPlaySegment => '播放片段';

  @override
  String trimResultLength(String length) {
    return '结果 $length';
  }

  @override
  String get trimDoesNotFit => '这里无法这样剪。片段从关键帧开始，且至少 0.1 秒。';

  @override
  String get trimUnsupportedVideo => '此视频格式无法无损剪辑。';

  @override
  String get trimUnsupportedAudio => '此视频的音频格式无法无损剪辑。';

  @override
  String get trimUnreadable => '无法读取此视频。';

  @override
  String get trimDiscardTitle => '放弃剪辑？';

  @override
  String get trimDiscardBody => '剪辑内容还没有导出。';

  @override
  String get trimKeepEditing => '继续编辑';

  @override
  String get trimOutputMerge => '合并成一个视频';

  @override
  String trimOutputSeparate(int count) {
    return '分开保存为 $count 个视频';
  }

  @override
  String get trimSaveAsNew => '另存新视频';

  @override
  String get trimSaveAsNewBody => '原视频保持不变。';

  @override
  String get trimReplaceOriginal => '替换原视频';

  @override
  String trimReplaceVaultBody(int days) {
    return '原视频移到回收站，保留 $days 天。';
  }

  @override
  String get trimReplaceVisibleBody => '原视频会从手机删除，Privi 无法还原。';

  @override
  String trimEstimate(String length, String size) {
    return '约 $length · $size';
  }

  @override
  String get trimSubtitlesDropped => '字幕不会保留。';

  @override
  String get trimExporting => '正在导出…';

  @override
  String get trimSaving => '正在保存…';

  @override
  String trimSaved(int count) {
    return '已保存 $count 个剪辑视频';
  }

  @override
  String get trimReplacedVault => '已替换原视频，可在回收站还原。';

  @override
  String get trimReplacedVisible => '已替换原视频。';

  @override
  String get trimOriginalNotRemoved => '剪辑视频已保存，原视频没有删除。';

  @override
  String get trimNoSpace => '存储空间不足，原视频没有改动。';

  @override
  String get trimTooLarge => '结果会超过 4 GB，请导出较短的片段。';

  @override
  String get trimFailed => '剪辑失败，原视频没有改动。';

  @override
  String get trimPermissionBody => 'Privi 需要所有文件访问权限才能保存剪辑视频。请在设置中允许后重试。';
}

/// The translations for Chinese, as used in China (`zh_CN`).
class AppLocalizationsZhCn extends AppLocalizationsZh {
  AppLocalizationsZhCn() : super('zh_CN');

  @override
  String get appName => 'Privi';

  @override
  String get visible => '可见';

  @override
  String get invisible => '私密';

  @override
  String get settings => '设置';

  @override
  String get more => '更多';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get create => '创建';

  @override
  String get continueAction => '继续';

  @override
  String get enable => '启用';

  @override
  String get notNow => '暂不';

  @override
  String get close => '关闭';

  @override
  String get retry => '重试';

  @override
  String get done => '完成';

  @override
  String get next => '下一步';

  @override
  String get clear => '清除';

  @override
  String get select => '选择';

  @override
  String get selectAll => '全选';

  @override
  String get search => '搜索';

  @override
  String get searchNameHint => '搜索名称…';

  @override
  String get closeSearch => '关闭搜索';

  @override
  String get sort => '排序';

  @override
  String get multiSort => '多重排序';

  @override
  String get style => '样式';

  @override
  String get layoutStyle => '布局样式';

  @override
  String columnsCount(int count) {
    return '$count 列';
  }

  @override
  String get multiSelectItems => '多选项目';

  @override
  String get photosOnly => '仅照片';

  @override
  String get videosOnly => '仅视频';

  @override
  String get photosOnlyTapVideos => '仅照片 · 点按切换视频';

  @override
  String get videosOnlyTapPhotos => '仅视频 · 点按切换照片';

  @override
  String get newAlbum => '新建相册';

  @override
  String get newVaultAlbum => '新建私密相册';

  @override
  String get albumNameHint => '相册名称';

  @override
  String get rename => '重命名';

  @override
  String get renameAlbum => '重命名相册';

  @override
  String get deleteAlbum => '删除相册';

  @override
  String get deleteAlbumSubtitle => '媒体仍保留在“全部媒体”中';

  @override
  String get shuffle => '随机播放';

  @override
  String get restore => '还原';

  @override
  String get restoreAlbumTitle => '还原相册？';

  @override
  String restoreAlbumBody(int count, String name) {
    return '将“$name”中的 $count 项取消隐藏并还原到系统图库。';
  }

  @override
  String get unhideAllInAlbum => '还原此相册中的全部项目';

  @override
  String get pinToTop => '置顶';

  @override
  String get unpin => '取消置顶';

  @override
  String get pinnedToTop => '已置顶';

  @override
  String get unpinned => '已取消置顶';

  @override
  String get noMediaToPlay => '没有可播放的媒体';

  @override
  String get nothingToRestore => '没有可还原的内容';

  @override
  String restoredItems(int count) {
    return '已还原 $count 项';
  }

  @override
  String itemsCount(int count) {
    return '$count 项';
  }

  @override
  String errorWithDetails(String error) {
    return '错误：$error';
  }

  @override
  String get hide => '隐藏';

  @override
  String get hiding => '正在隐藏…';

  @override
  String get resolvingMedia => '正在准备媒体…';

  @override
  String get unhiding => '正在取消隐藏…';

  @override
  String hidingParallel(int workers) {
    return '正在隐藏（×$workers）…';
  }

  @override
  String get hideFolderTitle => '隐藏文件夹？';

  @override
  String hideFolderBody(String name, int count) {
    return '将“$name”中的媒体从系统图库隐藏（共 $count 项）。';
  }

  @override
  String get moveFolderToVault => '将此文件夹移入私密保险库';

  @override
  String get permissionNeeded => '需要权限';

  @override
  String get permissionNeededBody => 'Privi 需要权限才能从系统图库隐藏照片和视频。请在设置中允许后重试。';

  @override
  String get openSettings => '打开设置';

  @override
  String get openSystemSettings => '打开系统设置';

  @override
  String get grantPermission => '授予权限';

  @override
  String get allowGalleryAccess => '允许访问图库';

  @override
  String get allowGalleryAccessBody => '“可见”会列出你的照片或视频文件夹。请授予权限以便浏览和隐藏。';

  @override
  String get limitedPhotosAccess => '仅可访问已选择的照片';

  @override
  String get mediaNotAvailableOffline => '原始媒体尚未下载到本机';

  @override
  String get sourceStillPresent => '私密副本已保存，原件仍在照片中';

  @override
  String get privateCopyVerificationFailed => '无法验证私密副本';

  @override
  String get operationUnavailableOnPlatform => '当前平台不支持此操作';

  @override
  String get noPhotoFolders => '未找到照片文件夹';

  @override
  String get noVideoFolders => '未找到视频文件夹';

  @override
  String couldNotLoadGallery(String error) {
    return '无法加载图库：$error';
  }

  @override
  String get noMediaToHide => '没有可隐藏的媒体';

  @override
  String get couldNotOpenFilesToHide => '无法打开要隐藏的文件';

  @override
  String get couldNotOpenPathsToRename => '无法打开要重命名的文件路径。';

  @override
  String get couldNotHideMedia => '无法隐藏媒体，请重试。';

  @override
  String get nothingHidden => '未隐藏任何内容';

  @override
  String hiddenToAlbum(String name) {
    return '已隐藏 → 私密 / $name';
  }

  @override
  String hiddenCountToAlbum(int count, String name) {
    return '已隐藏 $count 项 → 私密 / $name';
  }

  @override
  String hiddenSharedItems(int count) {
    return '已隐藏 $count 个分享项';
  }

  @override
  String get unlockToHideShared => '解锁后即可隐藏分享的媒体';

  @override
  String get unhide => '取消隐藏';

  @override
  String unhiddenItems(int count) {
    return '已取消隐藏 $count 项';
  }

  @override
  String get share => '分享';

  @override
  String get delete => '删除';

  @override
  String get deleteFromDeviceTitle => '从设备删除？';

  @override
  String deleteFromDeviceBody(int count) {
    return '将从系统图库永久删除 $count 项。此操作无法撤销。';
  }

  @override
  String deleteFailed(String error) {
    return '删除失败：$error';
  }

  @override
  String get noItemsDeleted => '未删除任何项目';

  @override
  String deletedItems(int count) {
    return '已删除 $count 项';
  }

  @override
  String selectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get noMatches => '无匹配结果';

  @override
  String get noPhotosInFolder => '此文件夹中没有照片';

  @override
  String get noVideosInFolder => '此文件夹中没有视频';

  @override
  String get playPlaylist => '播放列表';

  @override
  String get playPlaylistShuffleOn => '以随机播放开始？';

  @override
  String get playPlaylistShuffleOff => '以顺序播放开始？可在播放器中切换。';

  @override
  String get inOrder => '顺序';

  @override
  String get noExternalPlayer => '未找到外部播放器 — 改用应用内播放';

  @override
  String get openedExternalPlayer => '已在外部打开';

  @override
  String get rate => '评分';

  @override
  String get details => '详情';

  @override
  String get moveToAlbum => '移到相册';

  @override
  String get moveToRecycleBin => '移到回收站';

  @override
  String get deleteForever => '永久删除';

  @override
  String get setAsCover => '设为封面';

  @override
  String get coverUpdated => '封面已更新';

  @override
  String get unhideRestoreOriginal => '取消隐藏（还原原始名称）';

  @override
  String restoredCount(int count) {
    return '已还原 $count';
  }

  @override
  String movedToRecycleBinCount(int count) {
    return '已将 $count 项移到回收站';
  }

  @override
  String deletedForeverCount(int count) {
    return '已永久删除 $count 项';
  }

  @override
  String movedToAlbumCount(int count) {
    return '已将 $count 项移到相册';
  }

  @override
  String get createUserAlbumFirst => '请先创建用户相册';

  @override
  String get createAnotherAlbumFirst => '请先创建另一个相册';

  @override
  String get noMediaYet => '暂无媒体';

  @override
  String get noFavoritesYet => '暂无收藏';

  @override
  String get recycleBinEmpty => '回收站为空';

  @override
  String get noFavoritesHint => '长按媒体并用爱心评分。';

  @override
  String get recycleEmptyHint => '软删除的项目会出现在这里。';

  @override
  String get noMediaHint => '从“可见”标签隐藏媒体。';

  @override
  String get favorites => '收藏';

  @override
  String get allMedia => '全部媒体';

  @override
  String get recycleBin => '回收站';

  @override
  String get hearts => '爱心';

  @override
  String get unrated => '未评分';

  @override
  String get all => '全部';

  @override
  String get emptyRecycleBin => '清空回收站';

  @override
  String get emptyRecycleBinTitle => '清空回收站？';

  @override
  String get emptyRecycleBinBody => '永久删除所有软删除项目。';

  @override
  String purgedItems(int count) {
    return '已清理 $count 项';
  }

  @override
  String get sortNewestFirst => '最新优先';

  @override
  String get sortOldestFirst => '最早优先';

  @override
  String get sortNameAsc => '名称 A–Z';

  @override
  String get sortNameDesc => '名称 Z–A';

  @override
  String get sortHighestRating => '评分从高到低';

  @override
  String get sortLowestRating => '评分从低到高';

  @override
  String get albumSortNewest => '相册从新到旧';

  @override
  String get albumSortOldest => '相册从旧到新';

  @override
  String get albumSortCustom => '自定义顺序';

  @override
  String get arrangeOrder => '整理顺序';

  @override
  String get listView => '列表';

  @override
  String get mosaicView => '马赛克';

  @override
  String get unsavedChanges => '尚未保存';

  @override
  String get discardChanges => '放弃';

  @override
  String get unsavedChangesBody => '放弃新的顺序？';

  @override
  String get orderSaved => '顺序已保存';

  @override
  String get addToGroup => '加入合集';

  @override
  String get newGroup => '新建合集';

  @override
  String get manageGroup => '管理合集';

  @override
  String get addAlbums => '添加相册';

  @override
  String get noAlbumsToAdd => '没有可添加的相册';

  @override
  String addedAlbums(int count) {
    return '已添加 $count 个相册';
  }

  @override
  String get removedFromGroup => '已移出合集';

  @override
  String get newGroupCreated => '合集已创建';

  @override
  String get groupNameHint => '合集名称';

  @override
  String get renameGroup => '重命名合集';

  @override
  String get dissolveGroup => '解散合集';

  @override
  String get dissolveGroupBody => '相册将回到主页，不会删除任何内容。';

  @override
  String get removeFromGroup => '移出合集';

  @override
  String get emptyGroup => '暂无相册';

  @override
  String albumsCount(int count) {
    return '$count 个相册';
  }

  @override
  String sortsCount(int count) {
    return '$count 项排序';
  }

  @override
  String progressOkSkipFail(int imported, int skipped, int failed) {
    return '成功 $imported · 跳过 $skipped · 失败 $failed';
  }

  @override
  String failedItems(int count) {
    return '失败 $count 项';
  }

  @override
  String get drawPattern => '绘制图案';

  @override
  String get confirmPattern => '确认图案';

  @override
  String get redrawPattern => '重新绘制图案';

  @override
  String get drawYourPattern => '绘制你的图案';

  @override
  String get enterYourPin => '输入 PIN';

  @override
  String get connectAtLeast4Dots => '至少连接 4 个点';

  @override
  String get unlockWithBiometric => '使用生物识别解锁';

  @override
  String get forgotPattern => '忘记图案？';

  @override
  String get forgotPatternTitle => '忘记图案？';

  @override
  String get forgotPatternBody =>
      '请使用手机的指纹、面容或屏幕锁验证身份，然后可绘制新的保险库图案。\n\n媒体仍保留在设备上；仅重置保险库解锁图案。';

  @override
  String get enableBiometricTitle => '启用生物识别解锁？';

  @override
  String get enableBiometricBody => '使用指纹或面容更快解锁。图案仍可作为备用解锁方式。';

  @override
  String get biometricNotEnabled => '未启用生物识别 — 可在设置中重试';

  @override
  String get patternsDidNotMatch => '图案不匹配 — 请重试';

  @override
  String get drawNewPatternProtect => '绘制新图案以保护保险库';

  @override
  String get sectionSecurity => '安全';

  @override
  String get sectionDisplay => '显示';

  @override
  String get sectionPlayback => '播放';

  @override
  String get sectionStorage => '存储';

  @override
  String get sectionAbout => '关于';

  @override
  String get lockNow => '立即锁定';

  @override
  String get changePattern => '更改图案';

  @override
  String get rootUnlockCredential => '主解锁凭据';

  @override
  String get biometricUnlock => '生物识别解锁';

  @override
  String get autoLock => '自动锁定';

  @override
  String get autoLockImmediately => '立即';

  @override
  String autoLockSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String autoLockMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String autoLockMinutesPlural(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get blockScreenshots => '阻止截屏';

  @override
  String get blockScreenshotsSubtitle => 'FLAG_SECURE — 在最近任务中隐藏内容';

  @override
  String get protectAppPreview => '保护后台预览';

  @override
  String get protectAppPreviewSubtitle => '隐藏后台预览，不阻止截屏';

  @override
  String get mediaGridColumns => '默认网格列数';

  @override
  String get albumColumns => '相册列数';

  @override
  String get preferExternalPlayer => '优先使用外部播放器';

  @override
  String get inAppPlayback => '应用内播放';

  @override
  String get externalPlaybackUnsupported => '外部播放不可用';

  @override
  String get shuffleByDefault => '默认随机播放';

  @override
  String get slideshowDelay => '幻灯片间隔';

  @override
  String get recycleRetention => '回收站保留时间';

  @override
  String get vaultSize => '保险库大小';

  @override
  String get exportVault => '导出保险库…';

  @override
  String get exportVaultSubtitle => '将媒体与元数据导出到文件夹';

  @override
  String get importVault => '导入保险库…';

  @override
  String get importVaultSubtitle => '从先前的导出文件夹导入';

  @override
  String get backupExportPickerTitle => '选择备份文件夹';

  @override
  String get backupRestorePickerTitle => '选择备份文件夹';

  @override
  String get backupExportProgressTitle => '导出保险库';

  @override
  String get backupRestoreProgressTitle => '恢复保险库';

  @override
  String get backupExportCompleteTitle => '备份已验证';

  @override
  String get backupRestoreCompleteTitle => '恢复完成';

  @override
  String get backupExportErrorTitle => '导出失败';

  @override
  String get backupRestoreErrorTitle => '恢复失败';

  @override
  String get backupCancelledTitle => '已取消';

  @override
  String get backupCancelledBody => '未保存任何更改。';

  @override
  String get backupCancelling => '正在完成当前文件…';

  @override
  String get backupStagePreparing => '正在准备';

  @override
  String get backupStageCheckingSource => '正在检查源文件';

  @override
  String get backupStageCopying => '正在复制媒体';

  @override
  String get backupStageWritingManifest => '正在写入清单';

  @override
  String get backupStageCheckingBackup => '正在检查备份';

  @override
  String get backupStageRestoring => '正在恢复媒体';

  @override
  String get backupStageComplete => '已完成';

  @override
  String get backupProgressLabel => '备份进度';

  @override
  String backupProgressCount(int completed, int total) {
    return '$completed / $total';
  }

  @override
  String backupItemCount(int count) {
    return '$count 项';
  }

  @override
  String get backupChecksumVerified => '已检查 SHA-256';

  @override
  String get backupCheckedWithoutChecksum => '文件已检查 · 无校验值';

  @override
  String get backupUnknownItem => '未知项目';

  @override
  String get backupFolderSelectionFailed => '无法打开文件夹，请重试';

  @override
  String get backupManifestMissing => '未找到 Privi 备份清单。';

  @override
  String get backupManifestMalformed => '备份清单无效。';

  @override
  String backupManifestMalformedItem(String name) {
    return '清单项目无效：$name';
  }

  @override
  String get backupVersionUnsupported => '不支持此备份版本。';

  @override
  String backupSourceMissing(String name) {
    return '源文件缺失：$name';
  }

  @override
  String backupSourceUnreadable(String name) {
    return '无法读取源文件：$name';
  }

  @override
  String backupSourceEmpty(String name) {
    return '源文件为空：$name';
  }

  @override
  String backupSourceChanged(String name) {
    return '导出期间源文件发生变化：$name';
  }

  @override
  String backupPayloadMissing(String name) {
    return '备份文件缺失：$name';
  }

  @override
  String backupPayloadUnreadable(String name) {
    return '无法读取备份文件：$name';
  }

  @override
  String backupPayloadEmpty(String name) {
    return '备份文件为空：$name';
  }

  @override
  String backupPayloadLengthMismatch(String name) {
    return '备份文件大小不符：$name';
  }

  @override
  String backupPayloadDigestMismatch(String name) {
    return '备份文件校验值不符：$name';
  }

  @override
  String backupUnsafePath(String name) {
    return '备份路径不安全：$name';
  }

  @override
  String backupDestinationConflict(String name) {
    return '请选择空文件夹。已有项目：$name';
  }

  @override
  String get backupExportWriteFailed => '无法写入备份，请检查文件夹权限和剩余空间。';

  @override
  String get backupRestoreWriteFailed => '无法恢复备份，请检查存储权限和剩余空间。';

  @override
  String get backupExportFailedGeneric => '导出失败，请检查源文件后重试。';

  @override
  String get backupRestoreFailedGeneric => '恢复失败，请检查备份后重试。';

  @override
  String get backupPermissionNeededBody =>
      'Privi 需要所有文件访问权限才能导出或恢复备份文件夹。请在设置中允许后重试。';

  @override
  String get scanOrphans => '扫描孤立隐藏文件';

  @override
  String get scanningOrphans => '正在扫描孤立隐藏文件…';

  @override
  String get recoverVault => '重装后恢复保险库';

  @override
  String get recoverVaultSubtitle => '重新索引仍在 .privateheart_vault 中的媒体';

  @override
  String get recoverVaultBody =>
      '扫描磁盘上的保险库文件夹，把缺失项带回 Invisible。卸载重装后文件仍在手机上时使用。';

  @override
  String get recoverAndUnhide => '恢复并还原到图库';

  @override
  String get recoverAndUnhideSubtitle => '重新索引保险库文件并取消隐藏';

  @override
  String get recoverAndUnhideBody =>
      '重新索引保险库文件夹中的文件，再移回公共目录（下载/已知原路径）。重装后若希望图库再次可见时使用。';

  @override
  String get recoveringVault => '正在恢复保险库文件…';

  @override
  String get repairCaptureDates => '修复拍摄日期';

  @override
  String get repairCaptureDatesSubtitle => '按原始拍摄时间修正保险库排序（非隐藏时间）';

  @override
  String get repairingCaptureDates => '正在修复拍摄日期…';

  @override
  String get author => '作者';

  @override
  String get license => '许可证';

  @override
  String get couldNotOpenBrowser => '无法打开浏览器';

  @override
  String versionLabel(String version) {
    return '版本 $version';
  }

  @override
  String patchLabel(int number) {
    return '补丁 $number';
  }

  @override
  String get checkUpdates => '检查更新';

  @override
  String get updateAvailableTitle => '有可用更新';

  @override
  String get updateDownloadPrompt => '立即下载并重启？';

  @override
  String get updateDownloadRelaunchPrompt => '立即下载？重新打开后生效。';

  @override
  String appReleasePrompt(String version) {
    return 'GitHub 已发布 Privi $version';
  }

  @override
  String get later => '稍后';

  @override
  String get updateAction => '更新';

  @override
  String get viewRelease => '查看';

  @override
  String get upToDate => '已是最新版本';

  @override
  String get updateRestartFailed => '重启失败，请重新打开';

  @override
  String get updateRelaunchRequired => '更新已下载，请重新打开应用';

  @override
  String get updatesUnavailable => '此版本不支持更新';

  @override
  String get updateCheckFailed => '检查失败';

  @override
  String get updateDownloadFailed => '更新失败';

  @override
  String authorLabel(String author) {
    return '作者：$author';
  }

  @override
  String scanFailed(String error) {
    return '扫描失败：$error';
  }

  @override
  String get playing => '正在播放';

  @override
  String get emptyPlaylist => '播放列表为空';

  @override
  String get openExternal => '外部打开';

  @override
  String get previousMedia => '上一项';

  @override
  String get nextMedia => '下一项';

  @override
  String get play => '播放';

  @override
  String get pause => '暂停';

  @override
  String get portrait => '竖屏';

  @override
  String get landscape => '横屏';

  @override
  String get videoDisplayMode => '画面比例';

  @override
  String get videoFit => '最佳适配';

  @override
  String get videoFill => '填满（拉伸）';

  @override
  String get videoOriginal => '原始大小';

  @override
  String get videoRatioFourThree => '4:3';

  @override
  String get videoRatioSixteenNine => '16:9';

  @override
  String get playerSettings => '播放设置';

  @override
  String get doubleTapSeek => '双击跳转';

  @override
  String get dragSeek => '拖动跳转';

  @override
  String get playbackSpeed => '播放速度';

  @override
  String get mute => '静音';

  @override
  String get loopVideo => '循环播放';

  @override
  String get typeLabel => '类型';

  @override
  String get typeVideo => '视频';

  @override
  String get typeImage => '图片';

  @override
  String get nameLabel => '名称';

  @override
  String get sizeLabel => '大小';

  @override
  String get pathLabel => '路径';

  @override
  String get ratingLabel => '评分';

  @override
  String get currentPattern => '当前图案';

  @override
  String get newPattern => '新图案';

  @override
  String get confirmNewPattern => '确认新图案';

  @override
  String get patternUpdated => '图案已更新';

  @override
  String get newPatternsDidNotMatch => '新图案不匹配';

  @override
  String get drawCurrentPattern => '绘制当前图案以继续';

  @override
  String get drawSamePatternAgain => '请再次绘制相同图案';

  @override
  String get currentPin => '当前 PIN';

  @override
  String get enterPinThenPattern => '输入 PIN，然后设置新图案';

  @override
  String get pin => 'PIN';

  @override
  String get retention => '保留时间';

  @override
  String get language => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageZhCn => '简体中文';

  @override
  String get languageZhHk => '繁體中文（香港）';

  @override
  String get verifyIdentity => '验证身份';

  @override
  String get unlockPrivi => '解锁 Privi';

  @override
  String get biometricAvailable => '可用时使用指纹 / 面容';

  @override
  String get biometricUnavailable => '此设备不可用';

  @override
  String get biometricCancelled => '未启用生物识别（已取消或失败）';

  @override
  String get biometricUpdateFailed => '无法更新生物识别设置';

  @override
  String get externalPlayerSubtitle => '将视频交给 VLC / 系统播放器';

  @override
  String get scanOrphansSubtitle => '查找库中缺失的保险库文件';

  @override
  String retentionDays(int days) {
    return '$days 天';
  }

  @override
  String get retention1Day => '1 天';

  @override
  String secondsCount(int n) {
    return '$n 秒';
  }

  @override
  String secondCount(int n) {
    return '$n 秒';
  }

  @override
  String get empty => '清空';

  @override
  String get couldNotOpenExternally => '无法用外部应用打开 — 改用应用内预览';

  @override
  String get openWith => '打开方式';

  @override
  String get playVideoWith => '播放视频';

  @override
  String get calculating => '计算中…';

  @override
  String get cancelled => '已取消';

  @override
  String get restoredToGallery => '已还原到图库';

  @override
  String get couldNotUnhideFile => '无法取消隐藏文件';

  @override
  String get favoriteToggle => '收藏';

  @override
  String ratedHearts(int rating) {
    return '已评 $rating / 3 心';
  }

  @override
  String get confirmBiometricEnable => '确认以启用生物识别解锁';

  @override
  String get confirmResetPattern => '确认身份以重置 Privi 图案';

  @override
  String get wrongPattern => '图案错误';

  @override
  String get wrongPin => 'PIN 错误';

  @override
  String get noSystemLock => '请先在 Android 设置中启用屏幕锁定';

  @override
  String get systemAuthCancelled => '系统验证已取消';

  @override
  String get scanFailedShort => '扫描失败';

  @override
  String get screenshotSettingFailed => '无法更新截屏保护';

  @override
  String get privacySettingFailed => '无法更新后台预览保护';

  @override
  String get noOrphanVaultFiles => '未找到保险库文件';

  @override
  String recoveryResult(int recovered, int skipped, int failed) {
    return '已恢复 $recovered · 跳过 $skipped · 失败 $failed';
  }

  @override
  String galleryRecoveryResult(int restored, int skipped, int failed) {
    return '已还原 $restored · 跳过 $skipped · 失败 $failed';
  }

  @override
  String get noVaultMediaToRepair => '没有需要修复的媒体';

  @override
  String captureDateRepairResult(int fixed, int skipped, int failed) {
    return '已修复 $fixed · 跳过 $skipped · 失败 $failed';
  }

  @override
  String unlockLockout(int seconds) {
    return '请在 $seconds 秒后重试';
  }

  @override
  String get videoFitScreen => '适应屏幕（裁切）';

  @override
  String get videoTracks => '音轨与字幕';

  @override
  String get videoOrientation => '播放方向';

  @override
  String get videoDefaultOrientation => '默认播放方向';

  @override
  String get videoAutoOrientation => '自动（传感器）';

  @override
  String get videoReversePortrait => '反向竖屏';

  @override
  String get videoReverseLandscape => '反向横屏';

  @override
  String get videoSensorLandscape => '传感器横屏';

  @override
  String get videoSensorPortrait => '传感器竖屏';

  @override
  String get videoLastLocked => '上次锁定方向';

  @override
  String get videoLockOrientation => '锁定当前横竖方向';

  @override
  String get videoUnlockOrientation => '解除方向锁定';

  @override
  String get videoLockTouch => '锁定触控';

  @override
  String get videoUnlockTouch => '解锁触控';

  @override
  String get videoPictureInPicture => '画中画';

  @override
  String get videoAdvanced => '轨道与高级播放';

  @override
  String get videoAudioTracks => '音轨';

  @override
  String get videoSubtitles => '字幕';

  @override
  String get videoSubtitleOff => '关闭字幕';

  @override
  String get videoImportSubtitle => '打开外挂字幕';

  @override
  String get videoAudioDelay => '音频延迟';

  @override
  String get videoSubtitleDelay => '字幕延迟';

  @override
  String get videoDelayHelp => '正值延后，负值提前。';

  @override
  String get videoInvalidDelay => '请输入整数毫秒。';

  @override
  String get videoAbLoop => 'A–B 区间循环';

  @override
  String get videoSetA => '当前位置设为 A';

  @override
  String get videoSetB => '当前位置设为 B';

  @override
  String get videoClearAb => '清除 A–B';

  @override
  String get videoAdvancedUnavailable => '当前播放器不支持高级播放功能。';

  @override
  String get videoCopyPlaybackDiagnostics => '复制播放诊断信息';

  @override
  String get videoPlaybackDiagnosticsCopied => '播放诊断信息已复制';

  @override
  String get videoHardwareDecoding => '硬件加速';

  @override
  String get videoHardwareDecodingCompatible => '兼容模式';

  @override
  String get videoHardwareDecodingDirect => '直接硬解（实验）';

  @override
  String get videoHardwareDecodingRequested => '请求的解码器';

  @override
  String get videoHardwareDecodingActual => '实际解码器';

  @override
  String get videoHardwareDecodingUnknown => '未知';

  @override
  String get videoHardwareDecodingRefresh => '刷新解码器状态';

  @override
  String get videoHardwareDecodingSessionHelp =>
      '仅本次播放有效。切换会暂停，请手动播放。实验模式可能改变色彩或动态范围，且不保证改善流畅度。';

  @override
  String get videoHardwareDecodingUnspecifiedColor =>
      '此视频的源色彩信息未标记，无法保证直接硬解后的颜色和亮度一致。';

  @override
  String get videoHardwareDecodingDirectUnavailable =>
      '当前报告的解码格式不支持此实验（如 HDR、广色域、高位深或未启用硬解）。';

  @override
  String get videoHardwareDecodingModeUnavailable => '当前解码器请求不支持在此切换。';

  @override
  String get trim => '剪辑';

  @override
  String get trimExport => '导出';

  @override
  String get trimUndo => '撤销';

  @override
  String get trimRedo => '重做';

  @override
  String get trimSetStart => '设为起点';

  @override
  String get trimSetEnd => '设为终点';

  @override
  String get trimAddSegment => '新增片段';

  @override
  String get trimSplit => '分割';

  @override
  String get trimDeleteSegment => '删除片段';

  @override
  String get trimModeKeep => '保留标记部分';

  @override
  String get trimModeRemove => '移除标记部分';

  @override
  String get trimPreviousKeyframe => '上一个关键帧';

  @override
  String get trimNextKeyframe => '下一个关键帧';

  @override
  String get trimStepBack => '后退 0.1 秒';

  @override
  String get trimStepForward => '前进 0.1 秒';

  @override
  String get trimPlaySegment => '播放片段';

  @override
  String trimResultLength(String length) {
    return '结果 $length';
  }

  @override
  String get trimDoesNotFit => '这里无法这样剪。片段从关键帧开始，且至少 0.1 秒。';

  @override
  String get trimUnsupportedVideo => '此视频格式无法无损剪辑。';

  @override
  String get trimUnsupportedAudio => '此视频的音频格式无法无损剪辑。';

  @override
  String get trimUnreadable => '无法读取此视频。';

  @override
  String get trimDiscardTitle => '放弃剪辑？';

  @override
  String get trimDiscardBody => '剪辑内容还没有导出。';

  @override
  String get trimKeepEditing => '继续编辑';

  @override
  String get trimOutputMerge => '合并成一个视频';

  @override
  String trimOutputSeparate(int count) {
    return '分开保存为 $count 个视频';
  }

  @override
  String get trimSaveAsNew => '另存新视频';

  @override
  String get trimSaveAsNewBody => '原视频保持不变。';

  @override
  String get trimReplaceOriginal => '替换原视频';

  @override
  String trimReplaceVaultBody(int days) {
    return '原视频移到回收站，保留 $days 天。';
  }

  @override
  String get trimReplaceVisibleBody => '原视频会从手机删除，Privi 无法还原。';

  @override
  String trimEstimate(String length, String size) {
    return '约 $length · $size';
  }

  @override
  String get trimSubtitlesDropped => '字幕不会保留。';

  @override
  String get trimExporting => '正在导出…';

  @override
  String get trimSaving => '正在保存…';

  @override
  String trimSaved(int count) {
    return '已保存 $count 个剪辑视频';
  }

  @override
  String get trimReplacedVault => '已替换原视频，可在回收站还原。';

  @override
  String get trimReplacedVisible => '已替换原视频。';

  @override
  String get trimOriginalNotRemoved => '剪辑视频已保存，原视频没有删除。';

  @override
  String get trimNoSpace => '存储空间不足，原视频没有改动。';

  @override
  String get trimTooLarge => '结果会超过 4 GB，请导出较短的片段。';

  @override
  String get trimFailed => '剪辑失败，原视频没有改动。';

  @override
  String get trimPermissionBody => 'Privi 需要所有文件访问权限才能保存剪辑视频。请在设置中允许后重试。';
}

/// The translations for Chinese, as used in Hong Kong (`zh_HK`).
class AppLocalizationsZhHk extends AppLocalizationsZh {
  AppLocalizationsZhHk() : super('zh_HK');

  @override
  String get appName => 'Privi';

  @override
  String get visible => '可見';

  @override
  String get invisible => '私密';

  @override
  String get settings => '設定';

  @override
  String get more => '更多';

  @override
  String get cancel => '取消';

  @override
  String get save => '儲存';

  @override
  String get create => '建立';

  @override
  String get continueAction => '繼續';

  @override
  String get enable => '啟用';

  @override
  String get notNow => '暫時不要';

  @override
  String get close => '關閉';

  @override
  String get retry => '重試';

  @override
  String get done => '完成';

  @override
  String get next => '下一步';

  @override
  String get clear => '清除';

  @override
  String get select => '選擇';

  @override
  String get selectAll => '全選';

  @override
  String get search => '搜尋';

  @override
  String get searchNameHint => '搜尋名稱…';

  @override
  String get closeSearch => '關閉搜尋';

  @override
  String get sort => '排序';

  @override
  String get multiSort => '多重排序';

  @override
  String get style => '樣式';

  @override
  String get layoutStyle => '版面樣式';

  @override
  String columnsCount(int count) {
    return '$count 欄';
  }

  @override
  String get multiSelectItems => '多選項目';

  @override
  String get photosOnly => '只限相片';

  @override
  String get videosOnly => '只限影片';

  @override
  String get photosOnlyTapVideos => '只限相片 · 點按切換影片';

  @override
  String get videosOnlyTapPhotos => '只限影片 · 點按切換相片';

  @override
  String get newAlbum => '新增相簿';

  @override
  String get newVaultAlbum => '新增私密相簿';

  @override
  String get albumNameHint => '相簿名稱';

  @override
  String get rename => '重新命名';

  @override
  String get renameAlbum => '重新命名相簿';

  @override
  String get deleteAlbum => '刪除相簿';

  @override
  String get deleteAlbumSubtitle => '媒體仍保留在「全部媒體」中';

  @override
  String get shuffle => '隨機播放';

  @override
  String get restore => '還原';

  @override
  String get restoreAlbumTitle => '還原相簿？';

  @override
  String restoreAlbumBody(int count, String name) {
    return '將「$name」中的 $count 項取消隱藏並還原到系統圖庫。';
  }

  @override
  String get unhideAllInAlbum => '還原此相簿中的全部項目';

  @override
  String get pinToTop => '置頂';

  @override
  String get unpin => '取消置頂';

  @override
  String get pinnedToTop => '已置頂';

  @override
  String get unpinned => '已取消置頂';

  @override
  String get noMediaToPlay => '沒有可播放的媒體';

  @override
  String get nothingToRestore => '沒有可還原的內容';

  @override
  String restoredItems(int count) {
    return '已還原 $count 項';
  }

  @override
  String itemsCount(int count) {
    return '$count 項';
  }

  @override
  String errorWithDetails(String error) {
    return '錯誤：$error';
  }

  @override
  String get hide => '隱藏';

  @override
  String get hiding => '正在隱藏…';

  @override
  String get resolvingMedia => '正在準備媒體…';

  @override
  String get unhiding => '正在取消隱藏…';

  @override
  String hidingParallel(int workers) {
    return '正在隱藏（×$workers）…';
  }

  @override
  String get hideFolderTitle => '隱藏資料夾？';

  @override
  String hideFolderBody(String name, int count) {
    return '將「$name」中的媒體從系統圖庫隱藏（共 $count 項）。';
  }

  @override
  String get moveFolderToVault => '將此資料夾移入私密保險庫';

  @override
  String get permissionNeeded => '需要權限';

  @override
  String get permissionNeededBody => 'Privi 需要權限才能從系統圖庫隱藏相片和影片。請在設定中允許後再試。';

  @override
  String get openSettings => '開啟設定';

  @override
  String get openSystemSettings => '開啟系統設定';

  @override
  String get grantPermission => '授予權限';

  @override
  String get allowGalleryAccess => '允許存取圖庫';

  @override
  String get allowGalleryAccessBody => '「可見」會列出你的相片或影片資料夾。請授予權限以便瀏覽和隱藏。';

  @override
  String get limitedPhotosAccess => '只可存取已選擇的相片';

  @override
  String get mediaNotAvailableOffline => '原始媒體尚未下載至裝置';

  @override
  String get sourceStillPresent => '私人副本已儲存，原檔仍在相片中';

  @override
  String get privateCopyVerificationFailed => '無法驗證私人副本';

  @override
  String get operationUnavailableOnPlatform => '目前平台不支援此操作';

  @override
  String get noPhotoFolders => '找不到相片資料夾';

  @override
  String get noVideoFolders => '找不到影片資料夾';

  @override
  String couldNotLoadGallery(String error) {
    return '無法載入圖庫：$error';
  }

  @override
  String get noMediaToHide => '沒有可隱藏的媒體';

  @override
  String get couldNotOpenFilesToHide => '無法開啟要隱藏的檔案';

  @override
  String get couldNotOpenPathsToRename => '無法開啟要重新命名的檔案路徑。';

  @override
  String get couldNotHideMedia => '無法隱藏媒體，請再試一次。';

  @override
  String get nothingHidden => '未隱藏任何內容';

  @override
  String hiddenToAlbum(String name) {
    return '已隱藏 → 私密 / $name';
  }

  @override
  String hiddenCountToAlbum(int count, String name) {
    return '已隱藏 $count 項 → 私密 / $name';
  }

  @override
  String hiddenSharedItems(int count) {
    return '已隱藏 $count 個分享項目';
  }

  @override
  String get unlockToHideShared => '解鎖後即可隱藏分享的媒體';

  @override
  String get unhide => '取消隱藏';

  @override
  String unhiddenItems(int count) {
    return '已取消隱藏 $count 項';
  }

  @override
  String get share => '分享';

  @override
  String get delete => '刪除';

  @override
  String get deleteFromDeviceTitle => '從裝置刪除？';

  @override
  String deleteFromDeviceBody(int count) {
    return '將從系統圖庫永久刪除 $count 項。此操作無法復原。';
  }

  @override
  String deleteFailed(String error) {
    return '刪除失敗：$error';
  }

  @override
  String get noItemsDeleted => '未刪除任何項目';

  @override
  String deletedItems(int count) {
    return '已刪除 $count 項';
  }

  @override
  String selectedCount(int count) {
    return '已選 $count 項';
  }

  @override
  String get noMatches => '沒有相符結果';

  @override
  String get noPhotosInFolder => '此資料夾沒有相片';

  @override
  String get noVideosInFolder => '此資料夾沒有影片';

  @override
  String get playPlaylist => '播放清單';

  @override
  String get playPlaylistShuffleOn => '以隨機播放開始？';

  @override
  String get playPlaylistShuffleOff => '以順序播放開始？可在播放器中切換。';

  @override
  String get inOrder => '順序';

  @override
  String get noExternalPlayer => '找不到外部播放器 — 改用應用程式內播放';

  @override
  String get openedExternalPlayer => '已在外部開啟';

  @override
  String get rate => '評分';

  @override
  String get details => '詳細資料';

  @override
  String get moveToAlbum => '移至相簿';

  @override
  String get moveToRecycleBin => '移至回收站';

  @override
  String get deleteForever => '永久刪除';

  @override
  String get setAsCover => '設為封面';

  @override
  String get coverUpdated => '封面已更新';

  @override
  String get unhideRestoreOriginal => '取消隱藏（還原原始名稱）';

  @override
  String restoredCount(int count) {
    return '已還原 $count';
  }

  @override
  String movedToRecycleBinCount(int count) {
    return '已將 $count 項移至回收站';
  }

  @override
  String deletedForeverCount(int count) {
    return '已永久刪除 $count 項';
  }

  @override
  String movedToAlbumCount(int count) {
    return '已將 $count 項移至相簿';
  }

  @override
  String get createUserAlbumFirst => '請先建立使用者相簿';

  @override
  String get createAnotherAlbumFirst => '請先建立另一個相簿';

  @override
  String get noMediaYet => '暫無媒體';

  @override
  String get noFavoritesYet => '暫無收藏';

  @override
  String get recycleBinEmpty => '回收站是空的';

  @override
  String get noFavoritesHint => '長按媒體並以愛心評分。';

  @override
  String get recycleEmptyHint => '已軟刪除的項目會出現在這裡。';

  @override
  String get noMediaHint => '從「可見」分頁隱藏媒體。';

  @override
  String get favorites => '收藏';

  @override
  String get allMedia => '全部媒體';

  @override
  String get recycleBin => '回收站';

  @override
  String get hearts => '愛心';

  @override
  String get unrated => '未評分';

  @override
  String get all => '全部';

  @override
  String get emptyRecycleBin => '清空回收站';

  @override
  String get emptyRecycleBinTitle => '清空回收站？';

  @override
  String get emptyRecycleBinBody => '永久刪除所有已軟刪除的項目。';

  @override
  String purgedItems(int count) {
    return '已清理 $count 項';
  }

  @override
  String get sortNewestFirst => '最新優先';

  @override
  String get sortOldestFirst => '最舊優先';

  @override
  String get sortNameAsc => '名稱 A–Z';

  @override
  String get sortNameDesc => '名稱 Z–A';

  @override
  String get sortHighestRating => '評分由高至低';

  @override
  String get sortLowestRating => '評分由低至高';

  @override
  String get albumSortNewest => '相簿從新到舊';

  @override
  String get albumSortOldest => '相簿從舊到新';

  @override
  String get albumSortCustom => '自訂順序';

  @override
  String get arrangeOrder => '整理順序';

  @override
  String get listView => '列表';

  @override
  String get mosaicView => '馬賽克';

  @override
  String get unsavedChanges => '尚未儲存';

  @override
  String get discardChanges => '放棄';

  @override
  String get unsavedChangesBody => '放棄新的順序？';

  @override
  String get orderSaved => '順序已儲存';

  @override
  String get addToGroup => '加入合集';

  @override
  String get newGroup => '新增合集';

  @override
  String get manageGroup => '管理合集';

  @override
  String get addAlbums => '加入相簿';

  @override
  String get noAlbumsToAdd => '沒有可加入的相簿';

  @override
  String addedAlbums(int count) {
    return '已加入 $count 個相簿';
  }

  @override
  String get removedFromGroup => '已移出合集';

  @override
  String get newGroupCreated => '合集已建立';

  @override
  String get groupNameHint => '合集名稱';

  @override
  String get renameGroup => '重新命名合集';

  @override
  String get dissolveGroup => '解散合集';

  @override
  String get dissolveGroupBody => '相簿將回到主頁，不會刪除任何內容。';

  @override
  String get removeFromGroup => '移出合集';

  @override
  String get emptyGroup => '暫無相簿';

  @override
  String albumsCount(int count) {
    return '$count 個相簿';
  }

  @override
  String sortsCount(int count) {
    return '$count 項排序';
  }

  @override
  String progressOkSkipFail(int imported, int skipped, int failed) {
    return '成功 $imported · 略過 $skipped · 失敗 $failed';
  }

  @override
  String failedItems(int count) {
    return '失敗 $count 項';
  }

  @override
  String get drawPattern => '繪製圖案';

  @override
  String get confirmPattern => '確認圖案';

  @override
  String get redrawPattern => '重新繪製圖案';

  @override
  String get drawYourPattern => '繪製你的圖案';

  @override
  String get enterYourPin => '輸入 PIN';

  @override
  String get connectAtLeast4Dots => '至少連接 4 個點';

  @override
  String get unlockWithBiometric => '使用生物認證解鎖';

  @override
  String get forgotPattern => '忘記圖案？';

  @override
  String get forgotPatternTitle => '忘記圖案？';

  @override
  String get forgotPatternBody =>
      '請使用手機的指紋、面容或螢幕鎖驗證身分，然後可繪製新的保險庫圖案。\n\n媒體仍保留在裝置上；只會重設保險庫解鎖圖案。';

  @override
  String get enableBiometricTitle => '啟用生物認證解鎖？';

  @override
  String get enableBiometricBody => '使用指紋或面容更快解鎖。圖案仍可作為後備解鎖方式。';

  @override
  String get biometricNotEnabled => '未啟用生物認證 — 可在設定中再試';

  @override
  String get patternsDidNotMatch => '圖案不相符 — 請再試';

  @override
  String get drawNewPatternProtect => '繪製新圖案以保護保險庫';

  @override
  String get sectionSecurity => '保安';

  @override
  String get sectionDisplay => '顯示';

  @override
  String get sectionPlayback => '播放';

  @override
  String get sectionStorage => '儲存空間';

  @override
  String get sectionAbout => '關於';

  @override
  String get lockNow => '立即鎖定';

  @override
  String get changePattern => '更改圖案';

  @override
  String get rootUnlockCredential => '主解鎖憑證';

  @override
  String get biometricUnlock => '生物認證解鎖';

  @override
  String get autoLock => '自動鎖定';

  @override
  String get autoLockImmediately => '立即';

  @override
  String autoLockSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String autoLockMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String autoLockMinutesPlural(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get blockScreenshots => '阻止截圖';

  @override
  String get blockScreenshotsSubtitle => 'FLAG_SECURE — 在最近工作中隱藏內容';

  @override
  String get protectAppPreview => '保護背景預覽';

  @override
  String get protectAppPreviewSubtitle => '隱藏背景預覽，不阻止截圖';

  @override
  String get mediaGridColumns => '預設網格欄數';

  @override
  String get albumColumns => '相簿欄數';

  @override
  String get preferExternalPlayer => '優先使用外部播放器';

  @override
  String get inAppPlayback => '應用程式內播放';

  @override
  String get externalPlaybackUnsupported => '外部播放不可用';

  @override
  String get shuffleByDefault => '預設隨機播放';

  @override
  String get slideshowDelay => '投影片間隔';

  @override
  String get recycleRetention => '回收站保留時間';

  @override
  String get vaultSize => '保險庫大小';

  @override
  String get exportVault => '匯出保險庫…';

  @override
  String get exportVaultSubtitle => '將媒體與中繼資料匯出至資料夾';

  @override
  String get importVault => '匯入保險庫…';

  @override
  String get importVaultSubtitle => '從先前的匯出資料夾匯入';

  @override
  String get backupExportPickerTitle => '選擇備份資料夾';

  @override
  String get backupRestorePickerTitle => '選擇備份資料夾';

  @override
  String get backupExportProgressTitle => '匯出保險庫';

  @override
  String get backupRestoreProgressTitle => '還原保險庫';

  @override
  String get backupExportCompleteTitle => '備份已驗證';

  @override
  String get backupRestoreCompleteTitle => '還原完成';

  @override
  String get backupExportErrorTitle => '匯出失敗';

  @override
  String get backupRestoreErrorTitle => '還原失敗';

  @override
  String get backupCancelledTitle => '已取消';

  @override
  String get backupCancelledBody => '未儲存任何變更。';

  @override
  String get backupCancelling => '正在完成目前檔案…';

  @override
  String get backupStagePreparing => '正在準備';

  @override
  String get backupStageCheckingSource => '正在檢查來源檔案';

  @override
  String get backupStageCopying => '正在複製媒體';

  @override
  String get backupStageWritingManifest => '正在寫入清單';

  @override
  String get backupStageCheckingBackup => '正在檢查備份';

  @override
  String get backupStageRestoring => '正在還原媒體';

  @override
  String get backupStageComplete => '已完成';

  @override
  String get backupProgressLabel => '備份進度';

  @override
  String backupProgressCount(int completed, int total) {
    return '$completed / $total';
  }

  @override
  String backupItemCount(int count) {
    return '$count 項';
  }

  @override
  String get backupChecksumVerified => '已檢查 SHA-256';

  @override
  String get backupCheckedWithoutChecksum => '檔案已檢查 · 無校驗值';

  @override
  String get backupUnknownItem => '未知項目';

  @override
  String get backupFolderSelectionFailed => '無法開啟資料夾，請重試';

  @override
  String get backupManifestMissing => '找不到 Privi 備份清單。';

  @override
  String get backupManifestMalformed => '備份清單無效。';

  @override
  String backupManifestMalformedItem(String name) {
    return '清單項目無效：$name';
  }

  @override
  String get backupVersionUnsupported => '不支援此備份版本。';

  @override
  String backupSourceMissing(String name) {
    return '來源檔案遺失：$name';
  }

  @override
  String backupSourceUnreadable(String name) {
    return '無法讀取來源檔案：$name';
  }

  @override
  String backupSourceEmpty(String name) {
    return '來源檔案是空的：$name';
  }

  @override
  String backupSourceChanged(String name) {
    return '匯出期間來源檔案發生變化：$name';
  }

  @override
  String backupPayloadMissing(String name) {
    return '備份檔案遺失：$name';
  }

  @override
  String backupPayloadUnreadable(String name) {
    return '無法讀取備份檔案：$name';
  }

  @override
  String backupPayloadEmpty(String name) {
    return '備份檔案是空的：$name';
  }

  @override
  String backupPayloadLengthMismatch(String name) {
    return '備份檔案大小不符：$name';
  }

  @override
  String backupPayloadDigestMismatch(String name) {
    return '備份檔案校驗值不符：$name';
  }

  @override
  String backupUnsafePath(String name) {
    return '備份路徑不安全：$name';
  }

  @override
  String backupDestinationConflict(String name) {
    return '請選擇空資料夾。已有項目：$name';
  }

  @override
  String get backupExportWriteFailed => '無法寫入備份，請檢查資料夾權限和剩餘空間。';

  @override
  String get backupRestoreWriteFailed => '無法還原備份，請檢查儲存權限和剩餘空間。';

  @override
  String get backupExportFailedGeneric => '匯出失敗，請檢查來源檔案後重試。';

  @override
  String get backupRestoreFailedGeneric => '還原失敗，請檢查備份後重試。';

  @override
  String get backupPermissionNeededBody =>
      'Privi 需要所有檔案存取權限才能匯出或還原備份資料夾。請在設定中允許後再試。';

  @override
  String get scanOrphans => '掃描孤立隱藏檔案';

  @override
  String get scanningOrphans => '正在掃描孤立隱藏檔案…';

  @override
  String get recoverVault => '重裝後復原保險庫';

  @override
  String get recoverVaultSubtitle => '重新索引仍在 .privateheart_vault 中的媒體';

  @override
  String get recoverVaultBody =>
      '掃描磁碟上的保險庫資料夾，把缺失項目帶回 Invisible。解除安裝重裝後檔案仍在手機上時使用。';

  @override
  String get recoverAndUnhide => '復原並還原到相簿';

  @override
  String get recoverAndUnhideSubtitle => '重新索引保險庫檔案並取消隱藏';

  @override
  String get recoverAndUnhideBody =>
      '重新索引保險庫資料夾中的檔案，再移回公共目錄（下載/已知原路徑）。重裝後若希望相簿再次可見時使用。';

  @override
  String get recoveringVault => '正在復原保險庫檔案…';

  @override
  String get repairCaptureDates => '修復拍攝日期';

  @override
  String get repairCaptureDatesSubtitle => '按原始拍攝時間修正保險庫排序（非隱藏時間）';

  @override
  String get repairingCaptureDates => '正在修復拍攝日期…';

  @override
  String get author => '作者';

  @override
  String get license => '授權條款';

  @override
  String get couldNotOpenBrowser => '無法開啟瀏覽器';

  @override
  String versionLabel(String version) {
    return '版本 $version';
  }

  @override
  String patchLabel(int number) {
    return '修補 $number';
  }

  @override
  String get checkUpdates => '檢查更新';

  @override
  String get updateAvailableTitle => '有可用更新';

  @override
  String get updateDownloadPrompt => '立即下載並重新啟動？';

  @override
  String get updateDownloadRelaunchPrompt => '立即下載？重新開啟後生效。';

  @override
  String appReleasePrompt(String version) {
    return 'GitHub 已發布 Privi $version';
  }

  @override
  String get later => '稍後';

  @override
  String get updateAction => '更新';

  @override
  String get viewRelease => '查看';

  @override
  String get upToDate => '已是最新版本';

  @override
  String get updateRestartFailed => '重新啟動失敗，請重新開啟';

  @override
  String get updateRelaunchRequired => '更新已下載，請重新開啟應用程式';

  @override
  String get updatesUnavailable => '此版本不支援更新';

  @override
  String get updateCheckFailed => '檢查失敗';

  @override
  String get updateDownloadFailed => '更新失敗';

  @override
  String authorLabel(String author) {
    return '作者：$author';
  }

  @override
  String scanFailed(String error) {
    return '掃描失敗：$error';
  }

  @override
  String get playing => '正在播放';

  @override
  String get emptyPlaylist => '播放清單是空的';

  @override
  String get openExternal => '以外部開啟';

  @override
  String get previousMedia => '上一項';

  @override
  String get nextMedia => '下一項';

  @override
  String get play => '播放';

  @override
  String get pause => '暫停';

  @override
  String get portrait => '直向';

  @override
  String get landscape => '橫向';

  @override
  String get videoDisplayMode => '畫面比例';

  @override
  String get videoFit => '最佳適應';

  @override
  String get videoFill => '填滿（拉伸）';

  @override
  String get videoOriginal => '原始大小';

  @override
  String get videoRatioFourThree => '4:3';

  @override
  String get videoRatioSixteenNine => '16:9';

  @override
  String get playerSettings => '播放設定';

  @override
  String get doubleTapSeek => '雙擊跳轉';

  @override
  String get dragSeek => '拖動跳轉';

  @override
  String get playbackSpeed => '播放速度';

  @override
  String get mute => '靜音';

  @override
  String get loopVideo => '循環播放';

  @override
  String get typeLabel => '類型';

  @override
  String get typeVideo => '影片';

  @override
  String get typeImage => '圖片';

  @override
  String get nameLabel => '名稱';

  @override
  String get sizeLabel => '大小';

  @override
  String get pathLabel => '路徑';

  @override
  String get ratingLabel => '評分';

  @override
  String get currentPattern => '目前圖案';

  @override
  String get newPattern => '新圖案';

  @override
  String get confirmNewPattern => '確認新圖案';

  @override
  String get patternUpdated => '圖案已更新';

  @override
  String get newPatternsDidNotMatch => '新圖案不相符';

  @override
  String get drawCurrentPattern => '繪製目前圖案以繼續';

  @override
  String get drawSamePatternAgain => '請再次繪製相同圖案';

  @override
  String get currentPin => '目前 PIN';

  @override
  String get enterPinThenPattern => '輸入 PIN，然後設定新圖案';

  @override
  String get pin => 'PIN';

  @override
  String get retention => '保留時間';

  @override
  String get language => '語言';

  @override
  String get languageSystem => '跟隨系統';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageZhCn => '简体中文';

  @override
  String get languageZhHk => '繁體中文（香港）';

  @override
  String get verifyIdentity => '驗證身分';

  @override
  String get unlockPrivi => '解鎖 Privi';

  @override
  String get biometricAvailable => '可用時使用指紋 / 面容';

  @override
  String get biometricUnavailable => '此裝置不可用';

  @override
  String get biometricCancelled => '未啟用生物認證（已取消或失敗）';

  @override
  String get biometricUpdateFailed => '無法更新生物認證設定';

  @override
  String get externalPlayerSubtitle => '將影片交予 VLC / 系統播放器';

  @override
  String get scanOrphansSubtitle => '查找資料庫中缺失的保險庫檔案';

  @override
  String retentionDays(int days) {
    return '$days 日';
  }

  @override
  String get retention1Day => '1 日';

  @override
  String secondsCount(int n) {
    return '$n 秒';
  }

  @override
  String secondCount(int n) {
    return '$n 秒';
  }

  @override
  String get empty => '清空';

  @override
  String get couldNotOpenExternally => '無法以外部應用程式開啟 — 改用應用程式內預覽';

  @override
  String get openWith => '開啟方式';

  @override
  String get playVideoWith => '播放影片';

  @override
  String get calculating => '計算中…';

  @override
  String get cancelled => '已取消';

  @override
  String get restoredToGallery => '已還原到圖庫';

  @override
  String get couldNotUnhideFile => '無法取消隱藏檔案';

  @override
  String get favoriteToggle => '收藏';

  @override
  String ratedHearts(int rating) {
    return '已評 $rating / 3 心';
  }

  @override
  String get confirmBiometricEnable => '確認以啟用生物認證解鎖';

  @override
  String get confirmResetPattern => '確認身分以重設 Privi 圖案';

  @override
  String get wrongPattern => '圖案錯誤';

  @override
  String get wrongPin => 'PIN 錯誤';

  @override
  String get noSystemLock => '請先在 Android 設定中啟用螢幕鎖定';

  @override
  String get systemAuthCancelled => '系統驗證已取消';

  @override
  String get scanFailedShort => '掃描失敗';

  @override
  String get screenshotSettingFailed => '無法更新截圖保護';

  @override
  String get privacySettingFailed => '無法更新背景預覽保護';

  @override
  String get noOrphanVaultFiles => '未找到保險庫檔案';

  @override
  String recoveryResult(int recovered, int skipped, int failed) {
    return '已恢復 $recovered · 略過 $skipped · 失敗 $failed';
  }

  @override
  String galleryRecoveryResult(int restored, int skipped, int failed) {
    return '已還原 $restored · 略過 $skipped · 失敗 $failed';
  }

  @override
  String get noVaultMediaToRepair => '沒有需要修復的媒體';

  @override
  String captureDateRepairResult(int fixed, int skipped, int failed) {
    return '已修復 $fixed · 略過 $skipped · 失敗 $failed';
  }

  @override
  String unlockLockout(int seconds) {
    return '請在 $seconds 秒後重試';
  }

  @override
  String get videoFitScreen => '適應螢幕（裁切）';

  @override
  String get videoTracks => '音軌與字幕';

  @override
  String get videoOrientation => '播放方向';

  @override
  String get videoDefaultOrientation => '預設播放方向';

  @override
  String get videoAutoOrientation => '自動（感應器）';

  @override
  String get videoReversePortrait => '反向直向';

  @override
  String get videoReverseLandscape => '反向橫向';

  @override
  String get videoSensorLandscape => '感應器橫向';

  @override
  String get videoSensorPortrait => '感應器直向';

  @override
  String get videoLastLocked => '上次鎖定方向';

  @override
  String get videoLockOrientation => '鎖定目前橫直方向';

  @override
  String get videoUnlockOrientation => '解除方向鎖定';

  @override
  String get videoLockTouch => '鎖定觸控';

  @override
  String get videoUnlockTouch => '解鎖觸控';

  @override
  String get videoPictureInPicture => '子母畫面';

  @override
  String get videoAdvanced => '軌道與進階播放';

  @override
  String get videoAudioTracks => '音軌';

  @override
  String get videoSubtitles => '字幕';

  @override
  String get videoSubtitleOff => '關閉字幕';

  @override
  String get videoImportSubtitle => '開啟外掛字幕';

  @override
  String get videoAudioDelay => '音訊延遲';

  @override
  String get videoSubtitleDelay => '字幕延遲';

  @override
  String get videoDelayHelp => '正值延後，負值提前。';

  @override
  String get videoInvalidDelay => '請輸入整數毫秒。';

  @override
  String get videoAbLoop => 'A–B 區間循環';

  @override
  String get videoSetA => '目前位置設為 A';

  @override
  String get videoSetB => '目前位置設為 B';

  @override
  String get videoClearAb => '清除 A–B';

  @override
  String get videoAdvancedUnavailable => '目前播放器不支援進階播放功能。';

  @override
  String get videoCopyPlaybackDiagnostics => '複製播放診斷資訊';

  @override
  String get videoPlaybackDiagnosticsCopied => '播放診斷資訊已複製';

  @override
  String get videoHardwareDecoding => '硬件加速';

  @override
  String get videoHardwareDecodingCompatible => '相容模式';

  @override
  String get videoHardwareDecodingDirect => '直接硬件解碼（實驗）';

  @override
  String get videoHardwareDecodingRequested => '要求的解碼器';

  @override
  String get videoHardwareDecodingActual => '實際解碼器';

  @override
  String get videoHardwareDecodingUnknown => '未知';

  @override
  String get videoHardwareDecodingRefresh => '重新整理解碼器狀態';

  @override
  String get videoHardwareDecodingSessionHelp =>
      '只對本次播放有效。切換會暫停，請手動播放。實驗模式可能改變色彩或動態範圍，且不保證改善流暢度。';

  @override
  String get videoHardwareDecodingUnspecifiedColor =>
      '此影片的來源色彩資訊未標記，無法保證直接硬件解碼後的顏色和亮度一致。';

  @override
  String get videoHardwareDecodingDirectUnavailable =>
      '目前報告的解碼格式不支援此實驗（例如 HDR、廣色域、高位元深度或未啟用硬件解碼）。';

  @override
  String get videoHardwareDecodingModeUnavailable => '目前解碼器要求不支援在此切換。';

  @override
  String get trim => '剪輯';

  @override
  String get trimExport => '匯出';

  @override
  String get trimUndo => '復原';

  @override
  String get trimRedo => '重做';

  @override
  String get trimSetStart => '設為起點';

  @override
  String get trimSetEnd => '設為終點';

  @override
  String get trimAddSegment => '新增片段';

  @override
  String get trimSplit => '分割';

  @override
  String get trimDeleteSegment => '刪除片段';

  @override
  String get trimModeKeep => '保留標記部分';

  @override
  String get trimModeRemove => '移除標記部分';

  @override
  String get trimPreviousKeyframe => '上一個關鍵幀';

  @override
  String get trimNextKeyframe => '下一個關鍵幀';

  @override
  String get trimStepBack => '後退 0.1 秒';

  @override
  String get trimStepForward => '前進 0.1 秒';

  @override
  String get trimPlaySegment => '播放片段';

  @override
  String trimResultLength(String length) {
    return '結果 $length';
  }

  @override
  String get trimDoesNotFit => '這裡無法這樣剪。片段從關鍵幀開始，且至少 0.1 秒。';

  @override
  String get trimUnsupportedVideo => '此影片格式無法無損剪輯。';

  @override
  String get trimUnsupportedAudio => '此影片的音訊格式無法無損剪輯。';

  @override
  String get trimUnreadable => '無法讀取此影片。';

  @override
  String get trimDiscardTitle => '放棄剪輯？';

  @override
  String get trimDiscardBody => '剪輯內容尚未匯出。';

  @override
  String get trimKeepEditing => '繼續編輯';

  @override
  String get trimOutputMerge => '合併成一個影片';

  @override
  String trimOutputSeparate(int count) {
    return '分開儲存為 $count 個影片';
  }

  @override
  String get trimSaveAsNew => '另存新影片';

  @override
  String get trimSaveAsNewBody => '原影片保持不變。';

  @override
  String get trimReplaceOriginal => '取代原影片';

  @override
  String trimReplaceVaultBody(int days) {
    return '原影片移至回收站，保留 $days 天。';
  }

  @override
  String get trimReplaceVisibleBody => '原影片會從手機刪除，Privi 無法還原。';

  @override
  String trimEstimate(String length, String size) {
    return '約 $length · $size';
  }

  @override
  String get trimSubtitlesDropped => '字幕不會保留。';

  @override
  String get trimExporting => '正在匯出…';

  @override
  String get trimSaving => '正在儲存…';

  @override
  String trimSaved(int count) {
    return '已儲存 $count 個剪輯影片';
  }

  @override
  String get trimReplacedVault => '已取代原影片，可在回收站還原。';

  @override
  String get trimReplacedVisible => '已取代原影片。';

  @override
  String get trimOriginalNotRemoved => '剪輯影片已儲存，原影片沒有刪除。';

  @override
  String get trimNoSpace => '儲存空間不足，原影片沒有改動。';

  @override
  String get trimTooLarge => '結果會超過 4 GB，請匯出較短的片段。';

  @override
  String get trimFailed => '剪輯失敗，原影片沒有改動。';

  @override
  String get trimPermissionBody => 'Privi 需要所有檔案存取權限才能儲存剪輯影片。請在設定中允許後再試。';
}
