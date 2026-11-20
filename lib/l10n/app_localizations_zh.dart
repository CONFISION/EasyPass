// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'EasyPass';

  @override
  String get none => '无';

  @override
  String get masterPasswordLabel => '主密码';

  @override
  String get masterPasswordHint => '至少 8 个字符';

  @override
  String get confirmMasterPasswordLabel => '确认主密码';

  @override
  String get unlock => '解锁';

  @override
  String get unlockScreenSubtitle => '输入主密码以解锁';

  @override
  String get welcomeTitle => '欢迎使用 EasyPass';

  @override
  String get setPasswordSubtitle => '设置主密码以开始使用。\n此密码将加密您的所有数据。';

  @override
  String get setMasterPassword => '设置主密码';

  @override
  String get securityNote => '重要提示：主密码无法找回，请妥善保管！';

  @override
  String get errorPasswordsDoNotMatch => '两次输入的密码不一致';

  @override
  String get errorPasswordTooShort => '主密码至少需要 8 个字符';

  @override
  String get errorNoMasterPassword => '未配置主密码';

  @override
  String get errorIncorrectMasterPassword => '主密码错误';

  @override
  String get errorVaultLocked => '保险库已锁定';

  @override
  String get errorFailedToSave => '保存主密码失败';

  @override
  String get errorFailedToChange => '修改主密码失败';

  @override
  String get errorCurrentPasswordIncorrect => '当前主密码错误';

  @override
  String get errorUnlockFailed => '解锁保险库时出错';

  @override
  String get errorStorageUnavailable => '无法访问安全存储，保险库状态不可用';

  @override
  String get errorFailedToSaveSettings => '保存设置失败';

  @override
  String get errorUseNewMasterPassword => '主密码已经修改过了，请用**新**主密码解锁。';

  @override
  String get masterPasswordChangedStorageWarning =>
      '主密码已修改。系统钥匙串写入失败，EasyPass 会改用保险库内的轮换记录来校验 —— 请用**新**主密码解锁。';

  @override
  String get fontSettingsFailed => '无法加载或保存字体设置';

  @override
  String get storageUnavailableTitle => '安全存储不可用';

  @override
  String get storageUnavailableBody =>
      'EasyPass 无法访问系统密钥服务（Linux Secret Service / GNOME Keyring / KDE Wallet）。在恢复之前，既无法创建主密码，也无法解锁已存在的保险库。\n\n请确认系统已安装并解锁了一个密钥服务，然后重试。';

  @override
  String get exit => '退出';

  @override
  String get favoritesTitle => '收藏';

  @override
  String get folderTitle => '文件夹';

  @override
  String get searchTooltip => '搜索';

  @override
  String get generatorTooltip => '密码生成器';

  @override
  String get navGenerator => '生成器';

  @override
  String get passwordGenerator => '密码生成器';

  @override
  String get lockTooltip => '锁定保险库';

  @override
  String get settings => '设置';

  @override
  String failedToLoadVault(String error) {
    return '加载保险库失败：$error';
  }

  @override
  String get retry => '重试';

  @override
  String get emptyVaultTitle => '保险库为空';

  @override
  String get emptyVaultHint => '点击 + 添加您的第一个密码';

  @override
  String get add => '添加';

  @override
  String get passwordCopied => '密码已复制到剪贴板';

  @override
  String get allItems => '全部条目';

  @override
  String get navItems => '条目';

  @override
  String get favorites => '收藏';

  @override
  String get foldersSection => '文件夹';

  @override
  String get newFolder => '新建文件夹';

  @override
  String get folderNameLabel => '文件夹名称';

  @override
  String get folderNameHint => '例如：工作、个人';

  @override
  String get cancel => '取消';

  @override
  String get create => '创建';

  @override
  String get deleteFolderTitle => '删除文件夹';

  @override
  String deleteFolderMessage(String name) {
    return '删除“$name”？其中的条目将移至“无文件夹”。此操作无法撤销。';
  }

  @override
  String folderDeleted(String name) {
    return '文件夹“$name”已删除';
  }

  @override
  String get folderActions => '文件夹操作';

  @override
  String get entryActions => '条目操作';

  @override
  String get entryActionEdit => '编辑';

  @override
  String deleteFolderNotEmptyMessage(String name, int count) {
    return '删除“$name”？里面还有 $count 个条目。**这些条目不会被删除**，它们会被移到“无文件夹”。此操作无法撤销。';
  }

  @override
  String get deleteFolderKeepEntries => '删除文件夹（保留条目）';

  @override
  String get delete => '删除';

  @override
  String get searchFailed => '搜索失败';

  @override
  String get noResultsFound => '未找到结果';

  @override
  String get editEntryTitle => '编辑条目';

  @override
  String get addEntryTitle => '添加条目';

  @override
  String get nameLabel => '名称 *';

  @override
  String get nameHint => '例如：Google、GitHub';

  @override
  String get nameRequired => '名称必填';

  @override
  String get urlLabel => '网址';

  @override
  String get urlHint => '例如：https://example.com';

  @override
  String get usernameLabel => '用户名 / 邮箱';

  @override
  String get usernameHint => '例如：user@example.com';

  @override
  String get passwordLabel => '密码 *';

  @override
  String get generatePasswordTooltip => '生成密码';

  @override
  String get totpSecretLabel => 'TOTP 密钥（两步验证）';

  @override
  String get totpSecretHint => '身份验证器的 Base32 密钥';

  @override
  String get noFolder => '无文件夹';

  @override
  String get notesLabel => '备注';

  @override
  String get notesHint => '附加备注...';

  @override
  String get favorite => '收藏';

  @override
  String get favoriteSubtitle => '将此条目标记为收藏';

  @override
  String get unfavorite => '取消收藏';

  @override
  String get saveChanges => '保存更改';

  @override
  String get passwordRequired => '密码必填';

  @override
  String get entryUpdated => '条目已更新';

  @override
  String get entrySaved => '条目已保存';

  @override
  String failedToSaveEntry(String error) {
    return '保存失败：$error';
  }

  @override
  String get deleteEntryTitle => '移到回收站？';

  @override
  String get trashMoveAction => '移到回收站';

  @override
  String get deleteEntryMessage => '确定要把这个条目移到回收站吗？之后可以在回收站里恢复。';

  @override
  String get deleteEntryDetailMessage => '确定要把这个条目移到回收站吗？之后可以在回收站里恢复，也可以彻底删除。';

  @override
  String get trashTitle => '回收站';

  @override
  String get trashSubtitle => '删除的条目会先放在这里：可以恢复，也可以彻底删除。';

  @override
  String get trashEmptyTitle => '回收站是空的';

  @override
  String get trashEmptyMessage => '删除的条目会先出现在这里，随时可以恢复。';

  @override
  String trashDeletedAt(String time) {
    return '删除于 $time';
  }

  @override
  String get trashRestore => '恢复';

  @override
  String trashRestored(String name) {
    return '已恢复「$name」';
  }

  @override
  String get trashDeletePermanently => '彻底删除';

  @override
  String get trashDeletePermanentlyTitle => '彻底删除条目';

  @override
  String trashDeletePermanentlyMessage(String name) {
    return '「$name」将被永久删除，无法恢复。';
  }

  @override
  String trashDeletedPermanently(String name) {
    return '已彻底删除「$name」';
  }

  @override
  String get trashEmptyAction => '清空回收站';

  @override
  String get trashEmptyConfirmTitle => '清空回收站？';

  @override
  String trashEmptyConfirmMessage(String count) {
    return '$count 个条目将被永久删除，无法恢复。';
  }

  @override
  String trashEmptied(String count) {
    return '已清空回收站（$count 个条目）';
  }

  @override
  String get trashMoved => '已移到回收站';

  @override
  String get undo => '撤销';

  @override
  String get entryDetailsTitle => '条目详情';

  @override
  String get failedToLoadEntry => '加载条目失败';

  @override
  String get entryNotFound => '未找到条目';

  @override
  String get username => '用户名';

  @override
  String get usernameCopied => '用户名已复制';

  @override
  String get passwordField => '密码';

  @override
  String get visibleAutoHide => '可见 • 1 分钟后自动隐藏';

  @override
  String get passwordCopiedShort => '密码已复制';

  @override
  String get revealPasswordTooltip => '显示密码';

  @override
  String get hidePasswordTooltip => '隐藏密码';

  @override
  String get copyPasswordTooltip => '复制密码';

  @override
  String get urlCopied => '网址已复制';

  @override
  String copyFieldTooltip(String label) {
    return '复制$label';
  }

  @override
  String get verifyMasterPasswordTitle => '验证主密码';

  @override
  String get verify => '验证';

  @override
  String get noMasterPasswordConfigured => '未配置主密码';

  @override
  String get selectOptionsBelow => '请在下方选择选项';

  @override
  String charactersCount(int count) {
    return '$count 个字符';
  }

  @override
  String get copy => '复制';

  @override
  String get regenerate => '重新生成';

  @override
  String get passwordCopiedExcl => '密码已复制！';

  @override
  String get useThisPassword => '使用此密码';

  @override
  String lengthLabel(int length) {
    return '长度：$length';
  }

  @override
  String get uppercase => '大写字母（A-Z）';

  @override
  String get uppercaseSubtitle => '包含大写字母';

  @override
  String get lowercase => '小写字母（a-z）';

  @override
  String get lowercaseSubtitle => '包含小写字母';

  @override
  String get numbers => '数字（0-9）';

  @override
  String get numbersSubtitle => '包含数字';

  @override
  String get symbols => '符号（!@#\$...）';

  @override
  String get symbolsSubtitle => '包含特殊字符';

  @override
  String get settingsTitle => '设置';

  @override
  String get securitySection => '安全';

  @override
  String get changeMasterPassword => '修改主密码';

  @override
  String get changeMasterPasswordSubtitle => '使用新密钥重新加密所有条目';

  @override
  String get autoLockTimeout => '自动锁定超时';

  @override
  String autoLockMinutesValue(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get biometricUnlock => '生物识别解锁';

  @override
  String get biometricUnlockButton => '使用指纹解锁';

  @override
  String get biometricUnlockPrompt => '轻触指纹传感器解锁';

  @override
  String get useMasterPassword => '使用主密码';

  @override
  String get biometricUnlockTitle => '生物识别解锁';

  @override
  String get biometricUnlockSubtitle => '用指纹或面容快速解锁保险库（凭据保存在系统安全存储）';

  @override
  String get biometricUnlockFailed => '生物识别未通过，请改用主密码';

  @override
  String get biometricEnableFailed => '无法启用生物识别，请稍后再试';

  @override
  String get biometricUnavailable => '此设备不支持或未录入生物识别';

  @override
  String get biometricComingSoon => '生物识别解锁将在未来更新中提供';

  @override
  String get dataSection => '数据';

  @override
  String get exportVault => '导出保险库';

  @override
  String get exportVaultSubtitle => '加密备份或纯 JSON';

  @override
  String get importVault => '导入保险库';

  @override
  String get importVaultSubtitle => '从备份或 JSON 文件恢复';

  @override
  String get dangerZoneSection => '危险区域';

  @override
  String get deleteAllData => '删除所有数据';

  @override
  String get deleteAllDataSubtitle => '此操作无法撤销';

  @override
  String get aboutSection => '关于';

  @override
  String get version => '版本';

  @override
  String get appInfo => '安全的密码管理器';

  @override
  String get languageSection => '语言';

  @override
  String get language => '语言';

  @override
  String get followSystem => '跟随系统';

  @override
  String get languageChinese => '中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get appearanceSection => '外观';

  @override
  String get theme => '主题';

  @override
  String get themeComingSoon => '主题自定义将在未来更新中提供';

  @override
  String get font => '字体';

  @override
  String get fontDefault => '默认（Maple Mono NF CN）';

  @override
  String get fontSystem => '系统默认';

  @override
  String get fontMonospace => '等宽';

  @override
  String get fontAssetSection => '软件字体';

  @override
  String get fontSystemSection => '系统字体';

  @override
  String get fontSearchHint => '搜索字体...';

  @override
  String get fontNoResults => '未找到字体';

  @override
  String get fontApplied => '字体已更新';

  @override
  String get ok => '确定';

  @override
  String get exportDialogTitle => '导出保险库';

  @override
  String get encryptedBackup => '加密备份（推荐）';

  @override
  String get encryptedBackupDesc => '由主密钥加密保护';

  @override
  String get plainJson => '纯 JSON';

  @override
  String get plainJsonDesc => '解密文本 — 请妥善保管';

  @override
  String get bitwardenJson => 'Bitwarden 兼容 JSON';

  @override
  String get bitwardenJsonDesc => '用于迁移到 Bitwarden / Vaultwarden（明文）';

  @override
  String get saveBitwardenExportDialog => '保存 Bitwarden 兼容导出';

  @override
  String get saveEncryptedBackupDialog => '保存加密备份';

  @override
  String get savePlainExportDialog => '保存明文导出';

  @override
  String vaultExportedTo(String path) {
    return '保险库已导出至 $path';
  }

  @override
  String exportFailed(String error) {
    return '导出失败：$error';
  }

  @override
  String get importDialogTitle => '导入保险库';

  @override
  String get importDialogMessage => '导入会将备份文件中的所有条目添加到当前保险库。现有条目不会被覆盖。是否继续？';

  @override
  String get import => '导入';

  @override
  String get importSourceTitle => '导入来源';

  @override
  String get importFromBitwardenJson => 'Bitwarden / Vaultwarden（.json）';

  @override
  String get importFromBitwardenJsonDesc => '请用 Bitwarden 导出的**未加密** .json 文件';

  @override
  String get importFromBitwardenCsv => 'Bitwarden / Vaultwarden（.csv）';

  @override
  String get importFromBitwardenCsvDesc => '银行卡会变成安全笔记；Bitwarden 不导出 SSH 密钥';

  @override
  String get pickImportFileTitle => '选择要导入的文件';

  @override
  String get bitwardenEncryptedHint =>
      '这是 Bitwarden 的**加密**导出，无法解开。请重新导出并选择「.json」（未加密）。';

  @override
  String importedSummary(int entries, int folders) {
    return '已导入 $entries 个条目，新建 $folders 个文件夹';
  }

  @override
  String importedSkipped(int count) {
    return '有 $count 个条目被跳过（详情见下）';
  }

  @override
  String importedSkippedDetails(String details) {
    return '跳过：$details';
  }

  @override
  String importedLossyNotes(int cards, int uris) {
    return '$cards 张银行卡已导入为安全笔记；$uris 个额外网址已存为自定义字段';
  }

  @override
  String importedCounts(int entries, int folders) {
    return '已导入 $entries 个条目和 $folders 个文件夹';
  }

  @override
  String importFailed(String error) {
    return '导入失败：$error';
  }

  @override
  String get currentMasterPasswordLabel => '当前主密码';

  @override
  String get newMasterPasswordLabel => '新主密码';

  @override
  String get confirmNewPasswordLabel => '确认新主密码';

  @override
  String get change => '修改';

  @override
  String get masterPasswordChanged => '主密码已修改';

  @override
  String failedWithError(String error) {
    return '失败：$error';
  }

  @override
  String autoLockSet(String value) {
    return '自动锁定已设为 $value';
  }

  @override
  String get deleteAllDataTitle => '删除所有数据？';

  @override
  String get deleteAllDataMessage => '这将永久删除所有已保存的密码和数据。此操作无法撤销。';

  @override
  String get deleteAll => '全部删除';

  @override
  String get allDataDeleted => '所有数据已删除';

  @override
  String get healthReport => '密码健康报告';

  @override
  String get navHealth => '健康';

  @override
  String get healthScore => '健康评分';

  @override
  String get healthGood => '良好';

  @override
  String get healthFair => '一般';

  @override
  String get healthPoor => '危险';

  @override
  String get healthWeakPasswords => '弱密码';

  @override
  String get healthReusedPasswords => '重复使用的密码';

  @override
  String get healthNoTotp => '缺少两步验证';

  @override
  String get healthNoUrl => '缺少网址';

  @override
  String get healthAllHealthy => '一切正常！未发现健康问题。';

  @override
  String get healthTotalEntries => '个条目';

  @override
  String get healthTapToView => '点击条目查看详情';

  @override
  String get healthWeakTooShort => '密码过短（少于 12 个字符）';

  @override
  String get healthWeakSingleType => '密码仅使用单一字符类型';

  @override
  String get healthWeakCommonPassword => '密码属于常见弱密码';

  @override
  String healthReusedShared(int count) {
    return '被 $count 个条目共用';
  }

  @override
  String get healthNoTotpReason => '未启用两步验证';

  @override
  String get healthNoUrlReason => '未填写网站网址';

  @override
  String healthLoadFailed(String error) {
    return '加载健康报告失败：$error';
  }

  @override
  String get entryTypeLabel => '类型';

  @override
  String get entryTypeLogin => '登录';

  @override
  String get entryTypeSecureNote => '安全笔记';

  @override
  String get entryTypeIdentity => '身份信息';

  @override
  String get entryTypeSshKey => 'SSH 密钥';

  @override
  String get entryTypeAll => '全部类型';

  @override
  String get entryTypeLoginDesc => '用户名、密码、网址与两步验证';

  @override
  String get entryTypeSecureNoteDesc => '自由文本，加密保存';

  @override
  String get entryTypeIdentityDesc => '姓名、证件号、联系方式与地址';

  @override
  String get entryTypeSshKeyDesc => '公钥、私钥与指纹';

  @override
  String get entryTypeFilterTooltip => '按类型筛选';

  @override
  String get entryTypeSwitchTitle => '切换条目类型？';

  @override
  String entryTypeSwitchMessage(String from) {
    return '「$from」类型的字段会被丢弃，名称、备注与自定义字段会保留。';
  }

  @override
  String get entryTypeSwitchConfirm => '切换';

  @override
  String entryTypeEmptyForType(String type) {
    return '还没有$type条目';
  }

  @override
  String get customFieldsSection => '自定义字段';

  @override
  String get customFieldAdd => '添加字段';

  @override
  String get customFieldLabelHint => '字段名';

  @override
  String get customFieldValueHint => '字段值';

  @override
  String get customFieldTypeText => '文本';

  @override
  String get customFieldTypeHidden => '隐藏';

  @override
  String get customFieldTypeBoolean => '勾选';

  @override
  String get customFieldRemove => '删除字段';

  @override
  String get customFieldNoFields => '没有自定义字段';

  @override
  String get secureNoteBodyLabel => '笔记内容';

  @override
  String get secureNoteBodyHint => '任何需要加密保存的内容';

  @override
  String get identityPersonalSection => '个人信息';

  @override
  String get identityContactSection => '联系方式';

  @override
  String get identityDocumentSection => '证件';

  @override
  String get identityAddressSection => '地址';

  @override
  String get identityTitleLabel => '称谓';

  @override
  String get identityTitleHint => '先生 / 女士 / 博士';

  @override
  String get identityFirstNameLabel => '名';

  @override
  String get identityMiddleNameLabel => '中间名';

  @override
  String get identityLastNameLabel => '姓';

  @override
  String get identityCompanyLabel => '公司';

  @override
  String get identityEmailLabel => '邮箱';

  @override
  String get identityPhoneLabel => '电话';

  @override
  String get identityIdNumberLabel => '证件号';

  @override
  String get identityPassportLabel => '护照号';

  @override
  String get identityLicenseLabel => '驾照号';

  @override
  String get identityAddress1Label => '地址';

  @override
  String get identityAddress2Label => '地址（第二行）';

  @override
  String get identityCityLabel => '城市';

  @override
  String get identityStateLabel => '省 / 州';

  @override
  String get identityPostalCodeLabel => '邮政编码';

  @override
  String get identityCountryLabel => '国家 / 地区';

  @override
  String get identityBirthdayLabel => '生日';

  @override
  String get identityBirthdayHint => 'YYYY-MM-DD';

  @override
  String get identitySexLabel => '性别';

  @override
  String get sshKeySection => '密钥内容';

  @override
  String get sshPublicKeyLabel => '公钥';

  @override
  String get sshPublicKeyHint => 'ssh-ed25519 AAAA… 用户@主机';

  @override
  String get sshPrivateKeyLabel => '私钥';

  @override
  String get sshPrivateKeyHint => '-----BEGIN OPENSSH PRIVATE KEY-----';

  @override
  String get sshPassphraseLabel => '私钥口令';

  @override
  String get sshFingerprintLabel => '指纹';

  @override
  String get sshFingerprintAuto => '由公钥自动计算';

  @override
  String get sshKeyTypeLabel => '密钥类型';

  @override
  String get sshBitsLabel => '密钥长度';

  @override
  String sshBitsValue(int bits) {
    return '$bits 位';
  }

  @override
  String get sshCommentLabel => '注释';

  @override
  String get sshPrivateKeyFormatLabel => '识别到的格式';

  @override
  String get sshPublicKeyInvalid => '无法解析这个公钥';

  @override
  String get sshKeyRequired => '请填写公钥或私钥（至少一项）';

  @override
  String sshPrivateKeyFormatValue(String format) {
    return '识别到的格式：$format';
  }

  @override
  String get sshNoPrivateKey => '未保存私钥';

  @override
  String get sshRevealPrivateKey => '显示私钥';

  @override
  String get totpCodeLabel => '动态验证码';

  @override
  String get totpCopyTooltip => '复制验证码';

  @override
  String totpRefreshesIn(int seconds) {
    return '$seconds 秒后刷新';
  }

  @override
  String get totpNotSet => '未配置';

  @override
  String get searchHint => '搜索保险库';

  @override
  String get searchPrefixesHint =>
      '支持前缀：type: login · folder: 工作 · url: example.com';

  @override
  String get folderIconLabel => '图标';

  @override
  String get folderEditTitle => '编辑文件夹';

  @override
  String get folderRenamed => '文件夹已更新';

  @override
  String get renameFolder => '重命名';

  @override
  String get healthOnlyLogins => '健康分只统计登录条目';

  @override
  String healthLoginCount(int count) {
    return '已分析 $count 条登录条目';
  }

  @override
  String get fieldCopied => '已复制到剪贴板';

  @override
  String get detailsSection => '详细信息';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String themeApplied(String value) {
    return '主题：$value';
  }

  @override
  String get browserBridgePromptTitle => '启用浏览器集成';

  @override
  String get browserBridgePromptBody =>
      '浏览器扩展需要通过系统里登记的一个小程序与 EasyPass 通信。请运行下面这条命令一次（不需要 root），然后在浏览器里重新加载扩展：';

  @override
  String get browserBridgePromptCopy => '复制命令';

  @override
  String get browserBridgePromptCopied => '命令已复制';

  @override
  String get browserBridgePromptOk => '知道了';

  @override
  String get trayUnavailableNotice =>
      '系统托盘不可用 —— 关闭窗口将直接退出应用。GNOME 通常需要安装 “AppIndicator and KStatusNotifierItem Support” 扩展；KDE Plasma 默认支持托盘。';

  @override
  String get systemSection => '系统';

  @override
  String get autostartTitle => '登录时自动启动 EasyPass';

  @override
  String get autostartSubtitleEnabled => '登录后会自动启动 EasyPass。';

  @override
  String get autostartSubtitleDisabled => '登录后不会自动启动 EasyPass。打开开关即可在登录时启动。';

  @override
  String get agentAccessSection => '智能体访问';

  @override
  String get agentEnableTitle => '智能体访问（MCP）';

  @override
  String get agentEnabledSubtitle => '已开启 —— 智能体可读取标记为「开放」的条目，无需每次解锁。';

  @override
  String get agentDisabledSubtitle => '已关闭 —— MCP 服务已停止，智能体没有任何访问权。';

  @override
  String get agentWarningBanner =>
      '智能体访问已开启：EasyPass 现在能自行解锁本保险库，凡以你的 Windows 账户运行的程序都可能读到。关掉开关即可立刻收回这个能力。';

  @override
  String get agentServiceOn => 'MCP 服务运行中';

  @override
  String get agentServiceOff => 'MCP 服务已停止';

  @override
  String get agentServiceUnavailable => 'MCP 服务未运行';

  @override
  String agentServiceRunning(String port) {
    return 'MCP 服务运行中 · 127.0.0.1:$port';
  }

  @override
  String agentServiceError(String detail) {
    return 'MCP 启动失败：$detail';
  }

  @override
  String get agentSessionLockSubtitle => '锁定后智能体立即失去访问权；每次询问模式下由你在批准时临时借钥匙。';

  @override
  String get agentSessionUnlockSubtitle => '用主密码解锁后，智能体才能继续访问。';

  @override
  String get agentStandingReadTitle => '本会话免询问读取';

  @override
  String get agentStandingReadActive => '本会话免询问读取中';

  @override
  String agentStandingReadBanner(String names) {
    return '以下配对普通读不再弹窗：$names。';
  }

  @override
  String get agentStandingReadHint =>
      '撤销前普通读不会再弹窗；切方式 / 关开总开关 / 重设主密码 / 锁定智能体会话也会清掉它。';

  @override
  String get agentStandingReadRevoke => '撤销';

  @override
  String get agentStandingReadRevokeAll => '全部撤销';

  @override
  String agentStandingReadRevoked(String nickname) {
    return '已撤销 $nickname 的本会话免询问读取。';
  }

  @override
  String get agentStandingReadRevokedAll => '已撤销全部本会话免询问读取。';

  @override
  String get agentEnableFirst => '请先打开上方的智能体访问，再配对智能体。';

  @override
  String get agentAdvancedSection => '高级';

  @override
  String get agentResetKey => '重置智能体密钥';

  @override
  String get agentResetKeySubtitle => '更换用于包裹保险库密钥的那把密钥。旧密钥立刻失效，条目数据不受影响。';

  @override
  String get agentResetKeyConfirm =>
      '重置智能体密钥？它会更换用于包裹保险库密钥的那把密钥并重新包裹。现有 MCP 配对**不会**失效；要收回某个智能体的访问权，请撤销该配对。';

  @override
  String agentCalls(String count) {
    return '调用 $count 次';
  }

  @override
  String get agentAccessTitle => '智能体访问（MCP）';

  @override
  String get agentAccessSubtitle => '配对 AI 智能体、选择它们能怎么动，并按条目决定它们能读到什么。';

  @override
  String get agentDomainLocked => '智能体会话已锁定';

  @override
  String get agentDomainUnlocked => '智能体会话已解锁';

  @override
  String get agentUnlock => '为智能体解锁';

  @override
  String get agentLock => '锁定智能体会话';

  @override
  String get agentPairings => '已配对智能体';

  @override
  String get agentNoPairings => '还没有配对任何智能体。';

  @override
  String get agentCreatePairing => '配对智能体';

  @override
  String get agentPairingNickname => '昵称（会出现在审计日志里）';

  @override
  String get agentModeApproval => '每次询问';

  @override
  String get agentModeTrusted => '可信（不逐次询问，全程审计）';

  @override
  String get agentModeSwitch => '切换方式';

  @override
  String get agentRevoke => '撤销';

  @override
  String get agentRevokeConfirm => '撤销这个配对？该智能体会立刻失去访问权。';

  @override
  String get agentKeyOnceTitle => '把下面这把密钥填进 MCP 客户端';

  @override
  String get agentKeyOnceMessage => '只显示这一次；EasyPass 只保存哈希。';

  @override
  String get agentKeyClipboardHint => '请尽快填入 MCP 客户端；剪贴板历史与其他程序可能看到这把密钥。';

  @override
  String get agentKeyCopiedHint => '已复制到剪贴板（剪贴板历史 / 其他程序可能可见）。';

  @override
  String get agentCopy => '复制';

  @override
  String get agentCopied => '密钥已复制到剪贴板';

  @override
  String get agentMasterPasswordPrompt => '用主密码确认';

  @override
  String get agentConfirm => '确认';

  @override
  String agentActionFailed(String detail) {
    return '操作失败：$detail';
  }

  @override
  String get agentAccessEntryTitle => '允许智能体访问';

  @override
  String get agentAccessEntryOpen =>
      '开放 —— 智能体可读取该条目的元数据。只有登录 / 安全笔记条目可以开放；可信直通模式下智能体还可修改或删除它。';

  @override
  String get agentAccessEntryDenied => '永久拒绝 —— 智能体永远读不到它。';

  @override
  String get agentApprovalTitle => '智能体请求访问';

  @override
  String get agentApprovalAgent => '智能体';

  @override
  String get agentApprovalOperation => '操作';

  @override
  String get agentApprovalEntry => '条目';

  @override
  String get agentApprovalTool => '工具';

  @override
  String get agentApprovalHint => '只会执行上面显示的内容。若你并没有预期这次请求，请拒绝。';

  @override
  String get agentApprovalAllow => '同意';

  @override
  String get agentApprovalDeny => '拒绝';

  @override
  String get agentApprovalAllowStanding => '本会话内允许读取';

  @override
  String agentApprovalQueuePosition(String current, String total) {
    return '第 $current / $total 条待审批';
  }

  @override
  String agentApprovalQueueFull(String count) {
    return '待审批请求过多：已自动拒绝 $count 条新请求。请检查智能体是否陷入循环。';
  }

  @override
  String get agentApprovalOpRead => '读取（元数据）';

  @override
  String get agentApprovalOpSensitiveRead => '读取机密';

  @override
  String get agentApprovalOpWrite => '写入';

  @override
  String get agentApprovalOpDelete => '删除';

  @override
  String get agentAuditTitle => '智能体活动';

  @override
  String get agentAuditSubtitle => '每一次智能体访问：操作了哪个条目、结果如何。';

  @override
  String get agentAuditEmpty => '还没有智能体活动记录。';

  @override
  String get agentAuditRefresh => '刷新';

  @override
  String agentAuditCount(String count) {
    return '共显示 $count 条记录';
  }

  @override
  String get agentAuditOpClipboard => '复制到剪贴板';

  @override
  String agentAuditOpClipboardField(String field) {
    return '复制到剪贴板（$field）';
  }

  @override
  String get agentAuditDecisionAllowed => '已允许';

  @override
  String get agentAuditDecisionDenied => '已拒绝';

  @override
  String get agentAuditDecisionTimeout => '已超时';

  @override
  String get agentAuditDecisionError => '失败';

  @override
  String get agentAuditDecisionAllowedStanding => '已允许（本会话免询问）';

  @override
  String get agentApprovalDetail => '详细';

  @override
  String get agentModeSwitchTitle => '访问方式';

  @override
  String get agentSwitchToApproval => '切换为「每次询问」';

  @override
  String get agentSwitchToTrusted => '切换为「可信直通」';

  @override
  String get autostartUnsupported => '本平台的自启由操作系统安装器管理。';

  @override
  String get autostartEnabled => 'EasyPass 将在下次登录时自动启动。';

  @override
  String get autostartDisabled => 'EasyPass 将不再随登录自动启动。';

  @override
  String autostartFailed(String detail) {
    return '修改开机自启失败：$detail';
  }
}
