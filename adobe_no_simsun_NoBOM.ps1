param(
    [ValidateSet('Menu', 'Patch', 'DryRun', 'Status', 'List', 'Restore')]
    [string]$Action = 'Menu',

    [ValidateSet('All', 'Premiere', 'MediaEncoder', 'AfterEffects', 'Illustrator')]
    [string]$Product = 'All',

    [string]$Path,
    [string]$BackupPath,
    [string]$Font = 'Microsoft YaHei UI',

    [switch]$All,
    [switch]$Yes,
    [switch]$AllowRunning,

    [ValidateSet('zh-CN', 'en-US')]
    [string]$Language = 'zh-CN'
)

$ErrorActionPreference = 'Stop'

$Script:UiLanguage = $Language
$Script:DefaultFont = 'Microsoft YaHei UI'
$Script:TargetDllName = 'UIFramework.dll'
$Script:PremiereExeName = 'Adobe Premiere Pro.exe'
$Script:AfterEffectsDvauiName = 'dvaui.dll'
$Script:IllustratorExeName = 'Illustrator.exe'
$Script:IllustratorDvaaiName = 'dvaai.dll'
$Script:AfterEffectsDvauiRelPaths = @(
    'Support Files\dvaui.dll',
    'dvaui.dll'
)
$Script:IllustratorDvaaiRelPaths = @(
    'Support Files\Contents\Windows\dvaai.dll',
    'Contents\Windows\dvaai.dll',
    'dvaai.dll'
)
$Script:PatchMarkerText = 'adobe-no-simsun'
$Script:PatchMarker = [System.Text.Encoding]::ASCII.GetBytes("$Script:PatchMarkerText`0")
$Script:SupportedProducts = @(
    [pscustomobject]@{
        Key = 'Premiere'
        DisplayName = 'Adobe Premiere Pro'
        DisplayPattern = '*Adobe Premiere Pro*'
        FolderFilter = 'Adobe Premiere Pro*'
        ExeName = 'Adobe Premiere Pro.exe'
        ProcessName = 'Adobe Premiere Pro'
        TargetName = $Script:TargetDllName
        TargetRelPaths = @($Script:TargetDllName, $Script:PremiereExeName)
        TargetKind = 'PE'
    },
    [pscustomobject]@{
        Key = 'MediaEncoder'
        DisplayName = 'Adobe Media Encoder'
        DisplayPattern = '*Adobe Media Encoder*'
        FolderFilter = 'Adobe Media Encoder*'
        ExeName = 'Adobe Media Encoder.exe'
        ProcessName = 'Adobe Media Encoder'
        TargetName = $Script:TargetDllName
        TargetRelPaths = @($Script:TargetDllName)
        TargetKind = 'PE'
    },
    [pscustomobject]@{
        Key = 'AfterEffects'
        DisplayName = 'Adobe After Effects'
        DisplayPattern = '*Adobe After Effects*'
        FolderFilter = 'Adobe After Effects*'
        ExeName = 'AfterFX.exe'
        ProcessName = 'AfterFX'
        TargetName = $Script:AfterEffectsDvauiName
        TargetRelPaths = $Script:AfterEffectsDvauiRelPaths
        TargetKind = 'PE'
    },
    [pscustomobject]@{
        Key = 'Illustrator'
        DisplayName = 'Adobe Illustrator'
        DisplayPattern = '*Adobe Illustrator*'
        FolderFilter = 'Adobe Illustrator*'
        ExeName = $Script:IllustratorExeName
        ProcessName = 'Illustrator'
        TargetName = $Script:IllustratorDvaaiName
        TargetRelPaths = $Script:IllustratorDvaaiRelPaths
        TargetKind = 'PE'
    }
)

$Script:IMAGE_SCN_MEM_DISCARDABLE = 0x02000000
$Script:IMAGE_SCN_MEM_EXECUTE = 0x20000000
$Script:IMAGE_SCN_MEM_READ = 0x40000000
$Script:IMAGE_SCN_MEM_WRITE = 0x80000000

$Script:Messages = @{
    'zh-CN' = @{
        AppSubtitle = '修改 Adobe 应用原生中文 UI 硬编码字体'
        WarningPrefix = '警告'
        ErrorPrefix = '错误'
        ContinuePrompt = '按 Enter 返回主菜单'
        WindowsOnly = '此 patcher 仅支持 Windows。'
        MainTitle = '主菜单'
        MainPatch = 'Patch 应用'
        MainDryRun = '测试'
        MainStatus = '查看 Patch 状态'
        MainRestore = '还原 Patch（从备份恢复）'
        MainList = '列出已检测到的应用'
        MainLanguage = '切换语言 / Language'
        MainQuit = '退出'
        ChooseAction = '请选择操作'
        InvalidNumber = '请输入有效编号。'
        YesNo = '请输入 y 或 n。'
        ProductTitle = '选择产品范围'
        ProductAll = '全部支持的 Adobe 应用'
        Back = '返回'
        Detecting = '正在检测支持的 Adobe 应用'
        NoInstallations = '未检测到支持的 Adobe 应用。'
        DetectedInstallations = '已检测到的应用'
        TargetMenuTitle = '选择要 patch 的应用'
        RestoreTargetMenuTitle = '选择要还原的应用'
        PatchAllDetected = '一键 patch 所有已检测到的应用'
        DryRunAllDetected = '分析所有已检测到的应用'
        RestoreAllDetected = '一键还原所有有备份的应用'
        EnterPathManually = '手动输入路径'
        ManualPathPrompt = '输入安装目录、应用 exe 或目标 dll 路径'
        Target = '目标'
        TargetFile = '目标文件'
        FontTitle = '选择替换字体'
        Recommended = '推荐'
        CustomFont = '输入自定义 ASCII 字体名'
        CustomFontPrompt = '输入 ASCII 字体 family name'
        Font = '替换字体'
        ConfirmPatch = '开始 patch 吗？'
        ConfirmDryRun = '开始测试吗？'
        ConfirmRestore = '确定恢复这个备份吗？'
        ConfirmRestoreAll = '确定使用每个应用最新的备份进行一键还原吗？'
        Running = '{0} 似乎正在运行。'
        ProgramFilesWarning = '目标在 Program Files 下，但当前 PowerShell 未以管理员运行，写入可能失败。'
        ContinueAnyway = '仍然继续吗？'
        AnalyzePatch = '分析并生成 patch'
        Backup = '备份'
        BackupDeleted = '已删除备份：{0}'
        BackupSkippedAlreadyPatched = '检测到目标文件已经被 patch，跳过创建备份。'
        PatchApplied = 'Patch 完成。'
        RestoreDone = '恢复完成。'
        RestoreSkippedNoBackup = '跳过 {0}：没有可用备份。'
        StatusTitle = 'Patch 状态'
        StatusLabel = '状态'
        StatusPatched = '已 patch'
        StatusNotPatched = '未 patch'
        StatusPartial = '部分 patch / 映射不完整'
        StatusUnknown = '未知'
        StatusError = '读取失败'
        StatusCurrentFont = '当前字体：{0}'
        StatusOriginalFont = '原始字体：{0}'
        StatusDetails = '详情：{0}'
        StatusFoundBackups = '可用备份：{0} 个'
        StatusNoBackups = '未找到备份'
        NoBackupFiles = '目标文件旁边没有找到 no-simsun 备份。'
        DryRunNoWrite = '测试完成：未写入任何文件。'
        NoChange = '无需修改。'
        OperationFailed = '操作失败：{0}'
        OperationSkipped = '已跳过。'
        BackupMenuTitle = '选择备份文件'
        EnterBackupManually = '手动输入备份路径'
        BackupPathPrompt = '输入备份文件路径'
        BackupNotFound = '找不到备份文件。'
        NeedPath = '请提供 -Path。'
        NeedAllOrPath = '非交互 Patch/测试 请提供 -All 或 -Path。'
        LanguageTitle = '选择语言'
        LanguageChanged = '语言已切换。'
        AlreadyPatched = '已经 patch。'
        CurrentFont = '当前字体：{0}'
        InitializerLeaOffset = '初始化器 LEA 文件偏移：0x{0:x}'
        PatchPlan = 'Patch 计划：'
        PreviousSource = "  原始来源：'{0}'（{1}）"
        PatchNewFont = "  新字体：'{0}'"
        InitializerGlobalVa = '  初始化器 global VA：0x{0:x}'
        StringCave = '  字符串写入位置：{0}，文件偏移 0x{1:x}，VA 0x{2:x}'
        ExtendedVirtualSize = '  已扩展 {0} VirtualSize 到 0x{1:x}'
        IllustratorMapping = 'Illustrator dvaai.dll zh_CN 字体映射：'
        IllustratorMappingPatch = 'Illustrator dvaai.dll zh_CN 字体映射 patch：'
        PreviousSources = '  原始来源：{0}'
        MappingLeaOffset = '  {0} LEA 文件偏移：0x{1:x}'
        MissingIllustratorMapping = '找不到 Illustrator dvaai.dll 的 zh_CN 字体映射；此版本可能已 patch，或字体路径已经变化。'
        IncompleteIllustratorMapping = '找到的 Illustrator dvaai.dll 字体映射不完整（{0}）；拒绝只 patch 一部分 zh_CN 映射。'
        MissingInitializer = '找不到 SimSun 初始化器；此版本可能已 patch，或字体路径已经变化。'
        MultipleCandidates = '发现多个候选。'
        ChooseCandidate = '选择候选编号'
        InvalidCandidate = '候选编号无效。'
        CandidateOutOfRange = '候选编号超出范围。'
        FontNameEmpty = '字体名不能为空。'
        FontNameAsciiOnly = "字体名必须是 ASCII family name。例如：'Microsoft YaHei UI'。"
        FontNameTooLong = '字体名过长，已拒绝 patch。'
        UnterminatedCString = '文件偏移 0x{0:x} 处的字符串没有 NUL 结束符。'
        MissingMzHeader = '不是有效 PE 文件：缺少 MZ 头。'
        MissingPeSignature = '不是有效 PE 文件：缺少 PE 签名。'
        UnsupportedOptionalHeaderMagic = '不支持的 PE optional header magic：0x{0:x}'
        InstructionOutsideSection = '指令偏移 0x{0:x} 不在 PE section 内。'
        LeaOutsideSection = 'LEA 偏移 0x{0:x} 不在 PE section 内。'
        RipRelativeOutOfRange = 'RIP-relative 目标地址超出范围。'
        SafeCaveNotFound = '找不到可安全写入 {0} 字节的 section cave。请尝试更短的 ASCII 字体名。'
        InternalPatchVerificationFailed = 'Patch 后内部校验失败。'
        PatchedInitializerWrongFont = 'Patch 后初始化器没有指向请求的字体。'
        InternalIllustratorVerificationFailed = 'Illustrator dvaai.dll patch 后内部校验失败。'
        PatchedIllustratorWrongFont = 'Patch 后 Illustrator dvaai.dll 映射没有指向请求的字体。'
        TargetNotFound = '在此路径找不到支持的目标（{0}）：{1}'
        UnsupportedTargetFile = '不支持的目标文件：{0}'
        UnsupportedStatusTarget = '暂不支持查看此目标文件的 patch 状态：{0}'
        CompleteMapping = '完整映射：{0}'
        IncompleteMapping = '映射不完整：{0}'
        NoKnownPattern = '没有找到已知 patch marker 或原始 SimSun 初始化器。'
        ReuseExistingPatchArea = '复用现有 patch 区域'
        TailSlackInSection = '{0} section 尾部空隙'
        PaddingRunInSection = '{0} section padding 区域'
    }
    'en-US' = @{
        AppSubtitle = 'Patch Adobe native Chinese UI font away from SimSun.'
        WarningPrefix = 'Warning'
        ErrorPrefix = 'Error'
        ContinuePrompt = 'Press Enter to return to the main menu'
        WindowsOnly = 'This patcher only supports Windows.'
        MainTitle = 'Main menu'
        MainPatch = 'Patch applications'
        MainDryRun = 'Dry run only'
        MainStatus = 'View patch status'
        MainRestore = 'Restore patch from backup'
        MainList = 'List detected applications'
        MainLanguage = 'Switch language / 语言'
        MainQuit = 'Quit'
        ChooseAction = 'Choose an action'
        InvalidNumber = 'Please enter a valid number.'
        YesNo = 'Please answer y or n.'
        ProductTitle = 'Choose product scope'
        ProductAll = 'All supported Adobe apps'
        Back = 'Back'
        Detecting = 'Detecting supported Adobe applications'
        NoInstallations = 'No supported Adobe applications were detected.'
        DetectedInstallations = 'Detected applications'
        TargetMenuTitle = 'Choose applications to patch'
        RestoreTargetMenuTitle = 'Choose application to restore'
        PatchAllDetected = 'Patch all detected applications'
        DryRunAllDetected = 'Analyze all detected applications'
        RestoreAllDetected = 'Restore all applications with backups'
        EnterPathManually = 'Enter path manually'
        ManualPathPrompt = 'Enter install folder, app exe, or target dll path'
        Target = 'Target'
        TargetFile = 'Target file'
        FontTitle = 'Choose replacement font'
        Recommended = 'recommended'
        CustomFont = 'Enter custom ASCII font family'
        CustomFontPrompt = 'Enter ASCII font family name'
        Font = 'Replacement font'
        ConfirmPatch = 'Start patching?'
        ConfirmDryRun = 'Start dry run?'
        ConfirmRestore = 'Restore this backup?'
        ConfirmRestoreAll = 'Restore every application using its newest backup?'
        Running = '{0} appears to be running.'
        ProgramFilesWarning = 'Target is under Program Files, but this PowerShell is not elevated. Writing may fail.'
        ContinueAnyway = 'Continue anyway?'
        AnalyzePatch = 'Analyzing and building patch'
        Backup = 'Backup'
        BackupDeleted = 'Deleted backup: {0}'
        BackupSkippedAlreadyPatched = 'Target is already patched; skipped creating a backup.'
        PatchApplied = 'Patch applied.'
        RestoreDone = 'Restore completed.'
        RestoreSkippedNoBackup = 'Skipped {0}: no backup is available.'
        StatusTitle = 'Patch status'
        StatusLabel = 'Status'
        StatusPatched = 'patched'
        StatusNotPatched = 'not patched'
        StatusPartial = 'partially patched / incomplete mapping'
        StatusUnknown = 'unknown'
        StatusError = 'read failed'
        StatusCurrentFont = 'Current font: {0}'
        StatusOriginalFont = 'Original font: {0}'
        StatusDetails = 'Details: {0}'
        StatusFoundBackups = 'Available backups: {0}'
        StatusNoBackups = 'No backups found'
        NoBackupFiles = 'No no-simsun backup files were found next to the target file.'
        DryRunNoWrite = 'Dry run completed: no files were changed.'
        NoChange = 'No changes needed.'
        OperationFailed = 'Operation failed: {0}'
        OperationSkipped = 'Skipped.'
        BackupMenuTitle = 'Choose backup file'
        EnterBackupManually = 'Enter backup path manually'
        BackupPathPrompt = 'Enter backup file path'
        BackupNotFound = 'Backup file not found.'
        NeedPath = 'Please provide -Path.'
        NeedAllOrPath = 'For non-interactive Patch/DryRun, provide -All or -Path.'
        LanguageTitle = 'Choose language'
        LanguageChanged = 'Language changed.'
        AlreadyPatched = 'Already patched.'
        CurrentFont = 'Current font: {0}'
        InitializerLeaOffset = 'Initializer LEA file offset: 0x{0:x}'
        PatchPlan = 'Patch plan:'
        PreviousSource = "  previous source: '{0}' ({1})"
        PatchNewFont = "  new font: '{0}'"
        InitializerGlobalVa = '  initializer global VA: 0x{0:x}'
        StringCave = '  string cave: {0}, file offset 0x{1:x}, VA 0x{2:x}'
        ExtendedVirtualSize = '  extended {0} VirtualSize to 0x{1:x}'
        IllustratorMapping = 'Illustrator dvaai.dll zh_CN font mapping:'
        IllustratorMappingPatch = 'Illustrator dvaai.dll zh_CN font mapping patch:'
        PreviousSources = '  previous sources: {0}'
        MappingLeaOffset = '  {0} LEA file offset: 0x{1:x}'
        MissingIllustratorMapping = 'Could not find the Illustrator dvaai.dll zh_CN font mapping. This version may already be patched or uses a different font path.'
        IncompleteIllustratorMapping = 'Found incomplete Illustrator dvaai.dll font mapping ({0}); refusing to patch only part of the zh_CN mapping.'
        MissingInitializer = 'Could not find the SimSun initializer. This version may already be patched or uses a different font path.'
        MultipleCandidates = 'Multiple equally likely candidates were found.'
        ChooseCandidate = 'Choose candidate number'
        InvalidCandidate = 'Invalid candidate selection.'
        CandidateOutOfRange = 'Candidate selection out of range.'
        FontNameEmpty = 'Font name cannot be empty.'
        FontNameAsciiOnly = "Font name must be an ASCII family name because this Adobe path calls AsciiToUTF16. Use e.g. 'Microsoft YaHei UI'."
        FontNameTooLong = 'Font name is unusually long; refusing to patch.'
        UnterminatedCString = 'Unterminated string at file offset 0x{0:x}.'
        MissingMzHeader = 'Not a PE file: missing MZ header.'
        MissingPeSignature = 'Not a PE file: missing PE signature.'
        UnsupportedOptionalHeaderMagic = 'Unsupported PE optional header magic: 0x{0:x}'
        InstructionOutsideSection = 'Instruction offset 0x{0:x} is not in a PE section.'
        LeaOutsideSection = 'LEA offset 0x{0:x} is not in a PE section.'
        RipRelativeOutOfRange = 'RIP-relative target is out of range.'
        SafeCaveNotFound = 'Could not find a safe section cave for {0} bytes. Try a shorter ASCII font family name.'
        InternalPatchVerificationFailed = 'Internal verification failed after patch.'
        PatchedInitializerWrongFont = 'Patched initializer does not point to the requested font.'
        InternalIllustratorVerificationFailed = 'Internal verification failed after Illustrator dvaai.dll patch.'
        PatchedIllustratorWrongFont = 'Patched Illustrator dvaai.dll mapping does not point to the requested font.'
        TargetNotFound = 'Could not find supported target ({0}) at: {1}'
        UnsupportedTargetFile = 'Unsupported target file: {0}'
        UnsupportedStatusTarget = 'Patch status is not supported for this target file: {0}'
        CompleteMapping = 'complete mapping: {0}'
        IncompleteMapping = 'incomplete mapping: {0}'
        NoKnownPattern = 'No known patch marker or original SimSun initializer was found.'
        ReuseExistingPatchArea = 'reuse existing patch area'
        TailSlackInSection = 'tail slack in {0}'
        PaddingRunInSection = 'padding run in {0}'
    }
}

function Get-Text {
    param(
        [string]$Key,
        [object[]]$Values = @()
    )
    $catalog = $Script:Messages[$Script:UiLanguage]
    if ($null -eq $catalog -or -not $catalog.ContainsKey($Key)) {
        $catalog = $Script:Messages['en-US']
    }
    $text = $catalog[$Key]
    if ($Values.Count -gt 0) {
        return ($text -f $Values)
    }
    return $text
}

function Write-AppTitle {
    Write-Host ''
    Write-Host 'Adobe No Simsun' -ForegroundColor Cyan
    Write-Host (Get-Text 'AppSubtitle') -ForegroundColor DarkCyan
    Write-Host ''
}

function Write-Section {
    param([string]$Message)
    Write-Host ''
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-WarningMessage {
    param([string]$Message)
    Write-Host ("{0}: {1}" -f (Get-Text 'WarningPrefix'), $Message) -ForegroundColor Yellow
}

function Write-Warn {
    param([string]$Message)
    Write-WarningMessage $Message
}

function Write-ErrorMessage {
    param([string]$Message)
    Write-Host ("{0}: {1}" -f (Get-Text 'ErrorPrefix'), $Message) -ForegroundColor Red
}

function Write-SuccessMessage {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Green
}

function Assert-Windows {
    if (-not $IsWindows -and $PSVersionTable.PSEdition -eq 'Core') {
        throw (Get-Text 'WindowsOnly')
    }
}

function Read-U16 {
    param([byte[]]$Bytes, [int]$Offset)
    return [System.BitConverter]::ToUInt16($Bytes, $Offset)
}

function Read-U32 {
    param([byte[]]$Bytes, [int]$Offset)
    return [System.BitConverter]::ToUInt32($Bytes, $Offset)
}

function Read-I32 {
    param([byte[]]$Bytes, [int]$Offset)
    return [System.BitConverter]::ToInt32($Bytes, $Offset)
}

function Read-U64 {
    param([byte[]]$Bytes, [int]$Offset)
    return [System.BitConverter]::ToUInt64($Bytes, $Offset)
}

function Write-U32 {
    param([byte[]]$Bytes, [int]$Offset, [uint32]$Value)
    $src = [System.BitConverter]::GetBytes($Value)
    [System.Array]::Copy($src, 0, $Bytes, $Offset, 4)
}

function Write-I32 {
    param([byte[]]$Bytes, [int]$Offset, [int]$Value)
    $src = [System.BitConverter]::GetBytes($Value)
    [System.Array]::Copy($src, 0, $Bytes, $Offset, 4)
}

function Test-ByteSequenceAt {
    param([byte[]]$Bytes, [int]$Offset, [byte[]]$Pattern)
    if ($Offset -lt 0 -or ($Offset + $Pattern.Length) -gt $Bytes.Length) {
        return $false
    }
    for ($i = 0; $i -lt $Pattern.Length; $i++) {
        if ($Bytes[$Offset + $i] -ne $Pattern[$i]) {
            return $false
        }
    }
    return $true
}

function Write-ByteSequence {
    param([byte[]]$Bytes, [int]$Offset, [byte[]]$Value)
    [System.Array]::Copy($Value, 0, $Bytes, $Offset, $Value.Length)
}

function ConvertTo-AsciiFontBytes {
    param([string]$Text, [switch]$Nul)
    if ([string]::IsNullOrWhiteSpace($Text)) {
        throw (Get-Text 'FontNameEmpty')
    }
    foreach ($ch in $Text.ToCharArray()) {
        $code = [int][char]$ch
        if ($code -eq 0 -or $code -gt 0x7F) {
            throw (Get-Text 'FontNameAsciiOnly')
        }
    }
    $bytes = [System.Text.Encoding]::ASCII.GetBytes($Text)
    if ($bytes.Length -gt 240) {
        throw (Get-Text 'FontNameTooLong')
    }
    if (-not $Nul) {
        return $bytes
    }
    $out = New-Object byte[] ($bytes.Length + 1)
    [System.Array]::Copy($bytes, 0, $out, 0, $bytes.Length)
    return $out
}

function Read-AsciiCString {
    param([byte[]]$Bytes, [int]$Offset, [int]$MaxLength = 512)
    $end = $Offset
    $limit = [Math]::Min($Bytes.Length, $Offset + $MaxLength)
    while ($end -lt $limit -and $Bytes[$end] -ne 0) {
        $end++
    }
    if ($end -ge $limit) {
        throw (Get-Text -Key 'UnterminatedCString' -Values @($Offset))
    }
    return [System.Text.Encoding]::ASCII.GetString($Bytes, $Offset, $end - $Offset)
}

function Read-PortableExecutableImage {
    param([string]$Path)
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 0x100 -or $bytes[0] -ne 0x4D -or $bytes[1] -ne 0x5A) {
        throw (Get-Text 'MissingMzHeader')
    }
    $peOffset = [int](Read-U32 $bytes 0x3C)
    if (-not (Test-ByteSequenceAt $bytes $peOffset ([byte[]](0x50, 0x45, 0x00, 0x00)))) {
        throw (Get-Text 'MissingPeSignature')
    }

    $coffOffset = $peOffset + 4
    $sectionCount = [int](Read-U16 $bytes ($coffOffset + 2))
    $optionalSize = [int](Read-U16 $bytes ($coffOffset + 16))
    $optionalOffset = $coffOffset + 20
    $magic = Read-U16 $bytes $optionalOffset
    if ($magic -eq 0x20B) {
        $imageBase = [int64](Read-U64 $bytes ($optionalOffset + 24))
    } elseif ($magic -eq 0x10B) {
        $imageBase = [int64](Read-U32 $bytes ($optionalOffset + 28))
    } else {
        throw (Get-Text -Key 'UnsupportedOptionalHeaderMagic' -Values @($magic))
    }

    $sectionAlignment = [int](Read-U32 $bytes ($optionalOffset + 32))
    $sectionsOffset = $optionalOffset + $optionalSize
    $sections = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt $sectionCount; $i++) {
        $off = $sectionsOffset + (40 * $i)
        $rawName = New-Object byte[] 8
        [System.Array]::Copy($bytes, $off, $rawName, 0, 8)
        $name = [System.Text.Encoding]::ASCII.GetString($rawName).Trim([char]0)
        $section = [pscustomobject]@{
            Name = $name
            VirtualSize = [int](Read-U32 $bytes ($off + 8))
            VirtualAddress = [int](Read-U32 $bytes ($off + 12))
            RawSize = [int](Read-U32 $bytes ($off + 16))
            RawPtr = [int](Read-U32 $bytes ($off + 20))
            Characteristics = [uint32](Read-U32 $bytes ($off + 36))
            HeaderOffset = $off
        }
        $sections.Add($section) | Out-Null
    }

    return [pscustomobject]@{
        Path = $Path
        Bytes = $bytes
        ImageBase = $imageBase
        SectionAlignment = $sectionAlignment
        SizeOfImageOffset = $optionalOffset + 56
        Sections = $sections
    }
}

function Test-PESectionReadable {
    param($Section)
    return (($Section.Characteristics -band $Script:IMAGE_SCN_MEM_READ) -ne 0)
}

function Test-PESectionExecutable {
    param($Section)
    return (($Section.Characteristics -band $Script:IMAGE_SCN_MEM_EXECUTE) -ne 0)
}

function Test-PESectionWritable {
    param($Section)
    return (($Section.Characteristics -band $Script:IMAGE_SCN_MEM_WRITE) -ne 0)
}

function Test-PESectionDiscardable {
    param($Section)
    return (($Section.Characteristics -band $Script:IMAGE_SCN_MEM_DISCARDABLE) -ne 0)
}

function Get-ExecutablePESections {
    param($Pe)
    return @($Pe.Sections | Where-Object {
        $_.RawSize -gt 0 -and (Test-PESectionReadable $_) -and (Test-PESectionExecutable $_) -and -not (Test-PESectionDiscardable $_)
    })
}

function Get-ReadablePESections {
    param($Pe)
    return @($Pe.Sections | Where-Object {
        $_.RawSize -gt 0 -and (Test-PESectionReadable $_) -and -not (Test-PESectionDiscardable $_)
    })
}

function Convert-PEImageRvaToOffset {
    param($Pe, [int64]$Rva, [switch]$IncludeRawSlack)
    foreach ($section in $Pe.Sections) {
        $size = $section.VirtualSize
        if ($IncludeRawSlack) {
            $size = [Math]::Max($section.VirtualSize, $section.RawSize)
        }
        if ($Rva -ge $section.VirtualAddress -and $Rva -lt ($section.VirtualAddress + $size)) {
            $delta = [int64]$Rva - [int64]$section.VirtualAddress
            if ($delta -ge $section.RawSize) {
                return $null
            }
            return [int]($section.RawPtr + $delta)
        }
    }
    return $null
}

function Convert-PEImageVaToOffset {
    param($Pe, [int64]$Va, [switch]$IncludeRawSlack)
    return Convert-PEImageRvaToOffset $Pe ($Va - $Pe.ImageBase) -IncludeRawSlack:$IncludeRawSlack
}

function Convert-PEImageOffsetToVa {
    param($Pe, [int]$Offset)
    foreach ($section in $Pe.Sections) {
        if ($Offset -ge $section.RawPtr -and $Offset -lt ($section.RawPtr + $section.RawSize)) {
            return [int64]($Pe.ImageBase + $section.VirtualAddress + ($Offset - $section.RawPtr))
        }
    }
    return $null
}

function Get-PESectionForOffset {
    param($Pe, [int]$Offset)
    foreach ($section in $Pe.Sections) {
        if ($Offset -ge $section.RawPtr -and $Offset -lt ($section.RawPtr + $section.RawSize)) {
            return $section
        }
    }
    return $null
}

function Get-PESectionForVa {
    param($Pe, [int64]$Va, [switch]$IncludeRawSlack)
    $rva = $Va - $Pe.ImageBase
    foreach ($section in $Pe.Sections) {
        $size = $section.VirtualSize
        if ($IncludeRawSlack) {
            $size = [Math]::Max($section.VirtualSize, $section.RawSize)
        }
        if ($rva -ge $section.VirtualAddress -and $rva -lt ($section.VirtualAddress + $size)) {
            return $section
        }
    }
    return $null
}

function Find-ByteSequenceOffsets {
    param([byte[]]$Bytes, [byte[]]$Needle)
    $hits = New-Object System.Collections.Generic.List[int]
    if ($Needle.Length -eq 0 -or $Bytes.Length -lt $Needle.Length) {
        return @()
    }
    $first = $Needle[0]
    $limit = $Bytes.Length - $Needle.Length
    for ($i = 0; $i -le $limit; $i++) {
        if ($Bytes[$i] -ne $first) {
            continue
        }
        if (Test-ByteSequenceAt $Bytes $i $Needle) {
            $hits.Add($i) | Out-Null
        }
    }
    return $hits.ToArray()
}

function Resolve-Relative32TargetVa {
    param($Pe, [int]$InstructionOffset, [int]$OpcodeLength)
    $instrVa = Convert-PEImageOffsetToVa $Pe $InstructionOffset
    if ($null -eq $instrVa) {
        throw (Get-Text -Key 'InstructionOutsideSection' -Values @($InstructionOffset))
    }
    $rel = Read-I32 $Pe.Bytes ($InstructionOffset + $OpcodeLength)
    return [int64]($instrVa + $OpcodeLength + 4 + $rel)
}

function Set-LeaRdxTargetVa {
    param($Pe, [int]$LeaOffset, [int64]$TargetVa)
    $instrVa = Convert-PEImageOffsetToVa $Pe $LeaOffset
    if ($null -eq $instrVa) {
        throw (Get-Text -Key 'LeaOutsideSection' -Values @($LeaOffset))
    }
    Write-ByteSequence $Pe.Bytes $LeaOffset ([byte[]](0x48, 0x8D, 0x15))
    $rel = [int64]$TargetVa - [int64]($instrVa + 7)
    if ($rel -lt [int32]::MinValue -or $rel -gt [int32]::MaxValue) {
        throw (Get-Text 'RipRelativeOutOfRange')
    }
    Write-I32 $Pe.Bytes ($LeaOffset + 3) ([int]$rel)
}

function Find-LeaRdxInstructions {
    param($Pe)
    $refs = New-Object System.Collections.Generic.List[int]
    foreach ($section in (Get-ExecutablePESections $Pe)) {
        $begin = $section.RawPtr
        $end = $section.RawPtr + $section.RawSize - 7
        for ($i = $begin; $i -le $end; $i++) {
            if ($Pe.Bytes[$i] -eq 0x48 -and $Pe.Bytes[$i + 1] -eq 0x8D -and $Pe.Bytes[$i + 2] -eq 0x15) {
                $refs.Add($i) | Out-Null
            }
        }
    }
    return $refs.ToArray()
}

function Get-GlobalReferenceCount {
    param($Pe, [int64]$GlobalVa)
    $count = 0
    foreach ($section in (Get-ExecutablePESections $Pe)) {
        $begin = $section.RawPtr
        $end = $section.RawPtr + $section.RawSize - 7
        for ($i = $begin; $i -le $end; $i++) {
            if ($Pe.Bytes[$i] -ne 0x48 -or $Pe.Bytes[$i + 1] -ne 0x8D) {
                continue
            }
            if ($Pe.Bytes[$i + 2] -ne 0x15 -and $Pe.Bytes[$i + 2] -ne 0x0D) {
                continue
            }
            try {
                if ((Resolve-Relative32TargetVa $Pe $i 3) -eq $GlobalVa) {
                    $count++
                }
            } catch {
            }
        }
    }
    return $count
}

function New-FontInitializerCandidateFromLea {
    param($Pe, [int]$LeaOffset, [int64]$ExpectedSourceVa)
    if ($LeaOffset -lt 6) {
        return $null
    }
    if (-not (Test-ByteSequenceAt $Pe.Bytes ($LeaOffset - 6) ([byte[]](0x41, 0xB8)))) {
        return $null
    }
    if (-not (Test-ByteSequenceAt $Pe.Bytes $LeaOffset ([byte[]](0x48, 0x8D, 0x15)))) {
        return $null
    }
    if ((Resolve-Relative32TargetVa $Pe $LeaOffset 3) -ne $ExpectedSourceVa) {
        return $null
    }

    $leaRcxOffset = $LeaOffset + 7
    if (-not (Test-ByteSequenceAt $Pe.Bytes $leaRcxOffset ([byte[]](0x48, 0x8D, 0x0D)))) {
        return $null
    }
    $globalVa = Resolve-Relative32TargetVa $Pe $leaRcxOffset 3
    $globalSection = Get-PESectionForVa $Pe $globalVa -IncludeRawSlack
    if ($null -eq $globalSection -or -not (Test-PESectionWritable $globalSection)) {
        return $null
    }

    $sourceOff = Convert-PEImageVaToOffset $Pe $ExpectedSourceVa -IncludeRawSlack
    if ($null -eq $sourceOff) {
        return $null
    }

    $fontName = Read-AsciiCString $Pe.Bytes $sourceOff
    $score = 10
    if ((Get-GlobalReferenceCount $Pe $globalVa) -ge 2) {
        $score += 20
    }
    if (Test-ByteSequenceAt $Pe.Bytes ($LeaOffset - 10) ([byte[]](0x48, 0x83, 0xEC, 0x28))) {
        $score += 2
    }

    return [pscustomobject]@{
        Kind = 'source-string'
        LeaRdxOffset = $LeaOffset
        MovR8Offset = $LeaOffset - 6
        LeaRcxOffset = $leaRcxOffset
        SourceVa = $ExpectedSourceVa
        SourceOffset = $sourceOff
        GlobalVa = $globalVa
        FontName = $fontName
        Score = $score
    }
}

function Find-OriginalSimSunInitializerCandidates {
    param($Pe)
    $candidates = New-Object System.Collections.Generic.List[object]
    $simsunBytes = ConvertTo-AsciiFontBytes 'SimSun' -Nul
    $simsunOffsets = Find-ByteSequenceOffsets $Pe.Bytes $simsunBytes
    $leaRefs = Find-LeaRdxInstructions $Pe

    foreach ($simsunOff in $simsunOffsets) {
        $simsunVa = Convert-PEImageOffsetToVa $Pe $simsunOff
        if ($null -eq $simsunVa) {
            continue
        }
        foreach ($leaOff in $leaRefs) {
            try {
                $candidate = New-FontInitializerCandidateFromLea $Pe $leaOff $simsunVa
            } catch {
                $candidate = $null
            }
            if ($null -eq $candidate) {
                continue
            }
            $oldLen = Read-U32 $Pe.Bytes ($candidate.MovR8Offset + 2)
            if ($oldLen -eq 6) {
                $candidate.Kind = 'original-simsun'
                $candidate.Score += 50
            }
            $candidates.Add($candidate) | Out-Null
        }
    }
    return $candidates.ToArray()
}

function Find-ExistingPatchInitializerCandidates {
    param($Pe)
    $candidates = New-Object System.Collections.Generic.List[object]
    foreach ($leaOff in (Find-LeaRdxInstructions $Pe)) {
        if ($leaOff -lt 6 -or -not (Test-ByteSequenceAt $Pe.Bytes ($leaOff - 6) ([byte[]](0x41, 0xB8)))) {
            continue
        }
        try {
            $sourceVa = Resolve-Relative32TargetVa $Pe $leaOff 3
            $sourceOff = Convert-PEImageVaToOffset $Pe $sourceVa -IncludeRawSlack
            if ($null -eq $sourceOff) {
                continue
            }
            $current = Read-AsciiCString $Pe.Bytes $sourceOff
            $markerOff = $sourceOff + ([System.Text.Encoding]::ASCII.GetByteCount($current)) + 1
            if (-not (Test-ByteSequenceAt $Pe.Bytes $markerOff $Script:PatchMarker)) {
                continue
            }
            $candidate = New-FontInitializerCandidateFromLea $Pe $leaOff $sourceVa
            if ($null -eq $candidate) {
                continue
            }
            $candidate.Kind = 'existing-adobe-no-simsun'
            $candidate.Score += 80
            $candidates.Add($candidate) | Out-Null
        } catch {
        }
    }
    return $candidates.ToArray()
}

function New-IllustratorLocaleFontCandidate {
    param(
        $Pe,
        [int]$LeaOffset,
        [int64]$ExpectedSourceVa,
        [string]$Label,
        [int]$ExpectedLength = -1
    )
    if ($LeaOffset -lt 6 -or -not (Test-ByteSequenceAt $Pe.Bytes ($LeaOffset - 6) ([byte[]](0x41, 0xB8)))) {
        return $null
    }
    if (-not (Test-ByteSequenceAt $Pe.Bytes $LeaOffset ([byte[]](0x48, 0x8D, 0x15)))) {
        return $null
    }
    if ((Resolve-Relative32TargetVa $Pe $LeaOffset 3) -ne $ExpectedSourceVa) {
        return $null
    }
    $oldLen = [int](Read-U32 $Pe.Bytes ($LeaOffset - 4))
    if ($ExpectedLength -ge 0 -and $oldLen -ne $ExpectedLength) {
        return $null
    }
    $sourceOff = Convert-PEImageVaToOffset $Pe $ExpectedSourceVa -IncludeRawSlack
    if ($null -eq $sourceOff) {
        return $null
    }
    return [pscustomobject]@{
        Kind = 'source-string'
        Label = $Label
        LeaRdxOffset = $LeaOffset
        MovR8Offset = $LeaOffset - 6
        SourceVa = $ExpectedSourceVa
        SourceOffset = $sourceOff
        FontName = (Read-AsciiCString $Pe.Bytes $sourceOff)
        Score = 10
    }
}

function Test-NearbyIllustratorZhCnMapping {
    param($Pe, [int]$LeaOffset, [int64]$ZhCnVa)
    $end = [Math]::Min($Pe.Bytes.Length - 7, $LeaOffset + 0x140)
    for ($i = $LeaOffset; $i -le $end; $i++) {
        if (-not (Test-ByteSequenceAt $Pe.Bytes $i ([byte[]](0x48, 0x8D, 0x15)))) {
            continue
        }
        try {
            if ((Resolve-Relative32TargetVa $Pe $i 3) -eq $ZhCnVa) {
                return ($i -ge 6 -and
                    (Test-ByteSequenceAt $Pe.Bytes ($i - 6) ([byte[]](0x41, 0xB8))) -and
                    ((Read-U32 $Pe.Bytes ($i - 4)) -eq 5))
            }
        } catch {
        }
    }
    return $false
}

function Find-OriginalIllustratorLocaleCandidates {
    param($Pe)
    [byte[]]$zhNeedle = ConvertTo-AsciiFontBytes 'zh_CN' -Nul
    $zhOffsets = @(Find-ByteSequenceOffsets $Pe.Bytes $zhNeedle)
    if ($zhOffsets.Count -eq 0) {
        return @()
    }
    $zhVas = @($zhOffsets | ForEach-Object { Convert-PEImageOffsetToVa $Pe $_ } | Where-Object { $null -ne $_ })
    $leaRefs = @(Find-LeaRdxInstructions $Pe)
    $wanted = @(
        [pscustomobject]@{ Label = 'gb18030'; Needle = ([byte[]](ConvertTo-AsciiFontBytes 'SimSun-18030' -Nul)); ExpectedLength = 12 },
        [pscustomobject]@{ Label = 'default'; Needle = ([byte[]](ConvertTo-AsciiFontBytes 'SimSun' -Nul)); ExpectedLength = 6 }
    )
    $candidates = New-Object System.Collections.Generic.List[object]
    foreach ($w in $wanted) {
        foreach ($sourceOff in (Find-ByteSequenceOffsets $Pe.Bytes $w.Needle)) {
            $sourceVa = Convert-PEImageOffsetToVa $Pe $sourceOff
            if ($null -eq $sourceVa) {
                continue
            }
            foreach ($leaOff in $leaRefs) {
                try {
                    $candidate = New-IllustratorLocaleFontCandidate $Pe $leaOff $sourceVa $w.Label $w.ExpectedLength
                } catch {
                    $candidate = $null
                }
                if ($null -eq $candidate) {
                    continue
                }
                $near = $false
                foreach ($zhVa in $zhVas) {
                    if (Test-NearbyIllustratorZhCnMapping $Pe $leaOff $zhVa) {
                        $near = $true
                        break
                    }
                }
                if ($near) {
                    $candidate.Kind = 'illustrator-dvaai-original'
                    $candidate.Score += 80
                    $candidates.Add($candidate) | Out-Null
                }
            }
        }
    }
    return $candidates.ToArray()
}

function Find-ExistingIllustratorLocaleCandidates {
    param($Pe)
    [byte[]]$zhNeedle = ConvertTo-AsciiFontBytes 'zh_CN' -Nul
    $zhOffsets = @(Find-ByteSequenceOffsets $Pe.Bytes $zhNeedle)
    if ($zhOffsets.Count -eq 0) {
        return @()
    }
    $zhVas = @($zhOffsets | ForEach-Object { Convert-PEImageOffsetToVa $Pe $_ } | Where-Object { $null -ne $_ })
    $candidates = New-Object System.Collections.Generic.List[object]
    foreach ($leaOff in (Find-LeaRdxInstructions $Pe)) {
        if ($leaOff -lt 6 -or -not (Test-ByteSequenceAt $Pe.Bytes ($leaOff - 6) ([byte[]](0x41, 0xB8)))) {
            continue
        }
        try {
            $sourceVa = Resolve-Relative32TargetVa $Pe $leaOff 3
            $sourceOff = Convert-PEImageVaToOffset $Pe $sourceVa -IncludeRawSlack
            if ($null -eq $sourceOff) {
                continue
            }
            $current = Read-AsciiCString $Pe.Bytes $sourceOff
            $markerOff = $sourceOff + ([System.Text.Encoding]::ASCII.GetByteCount($current)) + 1
            if (-not (Test-ByteSequenceAt $Pe.Bytes $markerOff $Script:PatchMarker)) {
                continue
            }
            $near = $false
            foreach ($zhVa in $zhVas) {
                if (Test-NearbyIllustratorZhCnMapping $Pe $leaOff $zhVa) {
                    $near = $true
                    break
                }
            }
            if (-not $near) {
                continue
            }
            $candidates.Add([pscustomobject]@{
                Kind = 'illustrator-dvaai-existing'
                Label = ''
                LeaRdxOffset = $leaOff
                MovR8Offset = $leaOff - 6
                SourceVa = $sourceVa
                SourceOffset = $sourceOff
                FontName = $current
                Score = 90
            }) | Out-Null
        } catch {
        }
    }

    $ordered = @($candidates.ToArray() | Sort-Object -Property LeaRdxOffset)
    if ($ordered.Count -ge 2) {
        $ordered[0].Label = 'gb18030'
        $ordered[1].Label = 'default'
        return @($ordered[0], $ordered[1])
    }
    if ($ordered.Count -eq 1) {
        $length = Read-U32 $Pe.Bytes ($ordered[0].MovR8Offset + 2)
        $ordered[0].Label = if ($length -eq 6) { 'default' } else { 'gb18030' }
    }
    return $ordered
}

function Select-IllustratorLocaleCandidates {
    param([object[]]$Candidates)
    if (-not $Candidates -or $Candidates.Count -eq 0) {
        throw (Get-Text 'MissingIllustratorMapping')
    }
    $selected = @{}
    foreach ($candidate in @($Candidates | Sort-Object -Property Score -Descending)) {
        if (-not $selected.ContainsKey($candidate.Label)) {
            $selected[$candidate.Label] = $candidate
        }
    }
    if (-not $selected.ContainsKey('gb18030') -or -not $selected.ContainsKey('default')) {
        $labels = (($selected.Keys | Sort-Object) -join ', ')
        throw (Get-Text -Key 'IncompleteIllustratorMapping' -Values @($labels))
    }
    return @($selected['gb18030'], $selected['default'])
}

function Select-BestInitializerCandidate {
    param([object[]]$Candidates)
    if (-not $Candidates -or $Candidates.Count -eq 0) {
        throw (Get-Text 'MissingInitializer')
    }
    $sorted = @($Candidates | Sort-Object -Property Score -Descending)
    if ($sorted.Count -ge 2 -and $sorted[0].Score -eq $sorted[1].Score) {
        Write-Warn (Get-Text 'MultipleCandidates')
        for ($i = 0; $i -lt $sorted.Count; $i++) {
            $c = $sorted[$i]
            Write-Host ("  [{0}] kind={1} font='{2}' lea=0x{3:x} global=0x{4:x} score={5}" -f $i, $c.Kind, $c.FontName, $c.LeaRdxOffset, $c.GlobalVa, $c.Score)
        }
        $answer = Read-Host (Get-Text 'ChooseCandidate')
        if (-not ($answer -match '^\d+$')) {
            throw (Get-Text 'InvalidCandidate')
        }
        $index = [int]$answer
        if ($index -lt 0 -or $index -ge $sorted.Count) {
            throw (Get-Text 'CandidateOutOfRange')
        }
        return $sorted[$index]
    }
    return $sorted[0]
}

function New-PatchedFontPayload {
    param([byte[]]$FontBytes)
    $payload = New-Object byte[] ($FontBytes.Length + 1 + $Script:PatchMarker.Length)
    [System.Array]::Copy($FontBytes, 0, $payload, 0, $FontBytes.Length)
    [System.Array]::Copy($Script:PatchMarker, 0, $payload, $FontBytes.Length + 1, $Script:PatchMarker.Length)
    return $payload
}

function Find-SectionCave {
    param($Pe, [int]$PayloadLength, $PreferredCandidate)
    if ($null -ne $PreferredCandidate -and $PreferredCandidate.Kind -eq 'existing-adobe-no-simsun') {
        $existingLen = [System.Text.Encoding]::ASCII.GetByteCount($PreferredCandidate.FontName)
        $existingCapacity = $existingLen + 1 + $Script:PatchMarker.Length
        if ($PayloadLength -le $existingCapacity) {
            $section = Get-PESectionForOffset $Pe $PreferredCandidate.SourceOffset
            if ($null -ne $section) {
                return [pscustomobject]@{
                    Section = $section
                    Offset = $PreferredCandidate.SourceOffset
                    Va = $PreferredCandidate.SourceVa
                    Capacity = $existingCapacity
                    ExtendsVirtualSize = $false
                    Description = (Get-Text 'ReuseExistingPatchArea')
                }
            }
        }
    }

    $sections = New-Object System.Collections.Generic.List[object]
    foreach ($s in (Get-ExecutablePESections $Pe)) {
        $sections.Add($s) | Out-Null
    }
    foreach ($s in (Get-ReadablePESections $Pe)) {
        if (-not (Test-PESectionExecutable $s) -and $s.Name -ne '.reloc') {
            $sections.Add($s) | Out-Null
        }
    }

    foreach ($section in $sections) {
        $used = [Math]::Min($section.VirtualSize, $section.RawSize)
        $slack = $section.RawSize - $used
        if ($slack -lt $PayloadLength) {
            continue
        }
        $off = $section.RawPtr + $used
        $ok = $true
        for ($i = 0; $i -lt $PayloadLength; $i++) {
            $b = $Pe.Bytes[$off + $i]
            if ($b -ne 0x00 -and $b -ne 0x90 -and $b -ne 0xCC) {
                $ok = $false
                break
            }
        }
        if ($ok) {
            return [pscustomobject]@{
                Section = $section
                Offset = $off
                Va = [int64]($Pe.ImageBase + $section.VirtualAddress + $used)
                Capacity = $slack
                ExtendsVirtualSize = $true
                Description = (Get-Text -Key 'TailSlackInSection' -Values @($section.Name))
            }
        }
    }

    foreach ($section in $sections) {
        $begin = $section.RawPtr
        $mappedSize = [Math]::Min($section.RawSize, [Math]::Max($section.VirtualSize, 1))
        $end = $begin + $mappedSize
        $pos = $begin
        while ($pos -lt $end) {
            $b = $Pe.Bytes[$pos]
            if ($b -ne 0x00 -and $b -ne 0x90 -and $b -ne 0xCC) {
                $pos++
                continue
            }
            $runStart = $pos
            while ($pos -lt $end -and $Pe.Bytes[$pos] -eq $b) {
                $pos++
            }
            if (($pos - $runStart) -ge $PayloadLength) {
                return [pscustomobject]@{
                    Section = $section
                    Offset = $runStart
                    Va = [int64]($Pe.ImageBase + $section.VirtualAddress + ($runStart - $section.RawPtr))
                    Capacity = $pos - $runStart
                    ExtendsVirtualSize = $false
                    Description = (Get-Text -Key 'PaddingRunInSection' -Values @($section.Name))
                }
            }
        }
    }

    throw (Get-Text -Key 'SafeCaveNotFound' -Values @($PayloadLength))
}

function Align-Up {
    param([int64]$Value, [int64]$Alignment)
    return [int64]([Math]::Floor(([double]($Value + $Alignment - 1)) / [double]$Alignment) * $Alignment)
}

function Update-PEImageSize {
    param($Pe)
    $size = [int64]0
    foreach ($section in $Pe.Sections) {
        $end = [int64]$section.VirtualAddress + (Align-Up ([Math]::Max($section.VirtualSize, $section.RawSize)) $Pe.SectionAlignment)
        if ($end -gt $size) {
            $size = $end
        }
    }
    Write-U32 $Pe.Bytes $Pe.SizeOfImageOffset ([uint32]$size)
}

function Set-PESectionVirtualSize {
    param($Pe, $Section, [int]$NewSize)
    if ($NewSize -le $Section.VirtualSize) {
        return
    }
    $Section.VirtualSize = $NewSize
    Write-U32 $Pe.Bytes ($Section.HeaderOffset + 8) ([uint32]$NewSize)
    Update-PEImageSize $Pe
}

function Initialize-PEByteSearch {
    if (-not ('AdobeNoSimSun.ByteSearch' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
namespace AdobeNoSimSun {
    public static class ByteSearch {
        public static int[] Find(byte[] data, byte[] pattern) {
            var hits = new List<int>();
            for (int i = 0; i <= data.Length - pattern.Length; i++) {
                if (data[i] != pattern[0]) continue;
                int j = 1;
                for (; j < pattern.Length && data[i+j] == pattern[j]; j++) {}
                if (j == pattern.Length) hits.Add(i);
            }
            return hits.ToArray();
        }
        public static int[] References(byte[] data, int begin, int end, long baseVa, long[] starts, long[] ends) {
            var hits = new List<int>();
            for (int i = begin; i <= end-7; i++) {
                if (data[i] != 0x48 || data[i+1] != 0x8d || data[i+2] != 0x15) continue;
                long target = baseVa + i-begin + 7 + BitConverter.ToInt32(data, i+3);
                for (int j = 0; j < starts.Length; j++) {
                    if (target >= starts[j] && target <= ends[j]) { hits.Add(i); break; }
                }
            }
            return hits.ToArray();
        }
    }
}
'@
    }
}

function Find-MergedPremiereThemeCandidate {
    param($Pe)
    # Compiled scans keep merged EXEs fast. No Japanese/Korean table dependency.
    Initialize-PEByteSearch
    function AssignmentTargets($Image, [int]$Offset, [byte]$Opcode) {
        for ($i = $Offset; $i -lt [Math]::Min($Offset+64,$Image.Bytes.Length-4); $i++) {
            if ($Image.Bytes[$i] -ne $Opcode) { continue }
            $va = Resolve-Relative32TargetVa $Image $i 1
            $section = Get-PESectionForVa $Image $va
            if ($null -ne $section -and (Test-PESectionExecutable $section)) { $va }
        }
    }
    $object = New-Object byte[] 32
    [Array]::Copy([Text.Encoding]::ASCII.GetBytes('SimSun'), $object, 6)
    $object[16] = 6; $object[24] = 15
    $originals = @([AdobeNoSimSun.ByteSearch]::Find($Pe.Bytes,$object) | ForEach-Object { Convert-PEImageOffsetToVa $Pe $_ })
    $starts = New-Object 'System.Collections.Generic.List[long]'
    $ends = New-Object 'System.Collections.Generic.List[long]'
    foreach ($va in $originals) { if ($null -eq $va) { continue }; $starts.Add($va); $ends.Add($va) }
    foreach ($off in [AdobeNoSimSun.ByteSearch]::Find($Pe.Bytes,$Script:PatchMarker)) {
        $va = Convert-PEImageOffsetToVa $Pe $off
        if ($null -ne $va) { $starts.Add($va-241); $ends.Add($va-2) }
    }
    $refs = @()
    foreach ($section in (Get-ExecutablePESections $Pe)) {
        $baseVa = [long]$Pe.ImageBase + $section.VirtualAddress
        $refs += [AdobeNoSimSun.ByteSearch]::References($Pe.Bytes,$section.RawPtr,($section.RawPtr+$section.RawSize),$baseVa,$starts.ToArray(),$ends.ToArray())
    }
    $asciiHead = [byte[]](0x45,0x33,0xc0,0x48,0x8b,0xc2)
    $matches = @()
    foreach ($lea in $refs) {
        $sourceVa = Resolve-Relative32TargetVa $Pe $lea 3
        $original = $originals -contains $sourceVa
        $sourceOff = Convert-PEImageVaToOffset $Pe $sourceVa
        if ($null -eq $sourceOff) { continue }
        try { $font = Read-AsciiCString $Pe.Bytes $sourceOff 241 } catch { continue }
        $patched = Test-ByteSequenceAt $Pe.Bytes ($sourceOff+$font.Length+1) $Script:PatchMarker
        if (-not $original -and -not $patched) { continue }
        $local = $lea+7
        $size = 0
        if (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x4d))) { $size = 4 }
        elseif (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x8d))) { $size = 7 }
        elseif (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x4c,0x24))) { $size = 5 }
        elseif (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x8c,0x24))) { $size = 8 }
        if ($size -eq 0) { continue }
        $call = $local+$size
        if (($call+5) -gt $Pe.Bytes.Length -or $Pe.Bytes[$call] -ne 0xe8) { continue }
        $assignOff = Convert-PEImageVaToOffset $Pe (Resolve-Relative32TargetVa $Pe $call 1)
        if ($null -eq $assignOff) { continue }
        $asciiOffsets = @()
        if ($patched -and -not $original) {
            if ((Test-ByteSequenceAt $Pe.Bytes $assignOff $asciiHead) -and @(AssignmentTargets $Pe $assignOff 0xe9).Count -gt 0) { $asciiOffsets = @($assignOff) }
        } else {
            $copyTargets = @(AssignmentTargets $Pe $assignOff 0xe8)
            for ($i = [Math]::Max(0,$assignOff-256); $i -lt [Math]::Min($assignOff+256,$Pe.Bytes.Length-64); $i++) {
                if (-not (Test-ByteSequenceAt $Pe.Bytes $i $asciiHead)) { continue }
                $shared = @(AssignmentTargets $Pe $i 0xe9 | Where-Object { $copyTargets -contains $_ })
                if ($shared.Count -gt 0) { $asciiOffsets += $i }
            }
        }
        if ($asciiOffsets.Count -ne 1) { continue }
        $matches += [pscustomobject]@{
            Kind = $(if ($original) { 'original-simsun' } else { 'existing-adobe-no-simsun' })
            LeaRdxOffset = $lea; AsciiAssignOffset = $asciiOffsets[0]; AssignCallOffset = $call
            SourceVa = $sourceVa; SourceOffset = $sourceOff; GlobalVa = $sourceVa
            FontName = $font; Score = 100
        }
    }
    if ($matches.Count -ne 1) { throw "Expected one Premiere Chinese font assignment, found $($matches.Count); refusing an ambiguous patch." }
    return $matches[0]
}


function New-MergedPremiereFontPatchPlan {
    param([string]$Path, [string]$NewFont)
    $fontBytes = ConvertTo-AsciiFontBytes $NewFont
    $payload = New-PatchedFontPayload $fontBytes
    $pe = Read-PortableExecutableImage $Path
    $candidate = Find-MergedPremiereThemeCandidate $pe
    if ($candidate.Kind -eq 'existing-adobe-no-simsun' -and $candidate.FontName -eq $NewFont) {
        return [pscustomobject]@{ Changed = $false; BackupRequired = $false; Bytes = $pe.Bytes; Lines = @((Get-Text 'AlreadyPatched')) }
    }
    $cave = Find-SectionCave $pe $payload.Length $candidate
    Write-ByteSequence $pe.Bytes $cave.Offset $payload
    # Write only the chosen payload, preserving unrelated section padding.
    if ($cave.ExtendsVirtualSize) { Set-PESectionVirtualSize $pe $cave.Section (($cave.Offset-$cave.Section.RawPtr)+$payload.Length) }
    Set-LeaRdxTargetVa $pe $candidate.LeaRdxOffset $cave.Va
    $call = $candidate.AssignCallOffset
    $asciiVa = Convert-PEImageOffsetToVa $pe $candidate.AsciiAssignOffset
    $callVa = Convert-PEImageOffsetToVa $pe $call
    Write-I32 $pe.Bytes ($call+1) ([int]($asciiVa-($callVa+5)))
    $verified = Find-MergedPremiereThemeCandidate $pe
    if ($verified.Kind -ne 'existing-adobe-no-simsun' -or $verified.FontName -ne $NewFont) { throw 'Merged Premiere Theme patch verification failed' }
    return [pscustomobject]@{
        Changed = $true; BackupRequired = $candidate.Kind -ne 'existing-adobe-no-simsun'; Bytes = $pe.Bytes
        Lines = @('Patch plan: merged Premiere Chinese Theme branch',
            (Get-Text -Key 'PreviousSource' -Values @($candidate.FontName,$candidate.Kind)),
            (Get-Text -Key 'PatchNewFont' -Values @($NewFont)),
            ('  Chinese branch LEA file offset: 0x{0:x}' -f $candidate.LeaRdxOffset),
            (Get-Text -Key 'StringCave' -Values @($cave.Description,$cave.Offset,$cave.Va)))
    }
}

function Find-UIFrameworkStringCandidate {
    param($Pe)
    Initialize-PEByteSearch
    $object = New-Object byte[] 32
    [Array]::Copy([Text.Encoding]::ASCII.GetBytes('SimSun'), $object, 6)
    $object[16] = 6; $object[24] = 15
    $globals = @([AdobeNoSimSun.ByteSearch]::Find($Pe.Bytes,$object) | ForEach-Object { Convert-PEImageOffsetToVa $Pe $_ })
    if ($globals.Count -eq 0) { return $null }
    $refs = @()
    foreach ($section in (Get-ExecutablePESections $Pe)) {
        $refs += [AdobeNoSimSun.ByteSearch]::References($Pe.Bytes,$section.RawPtr,($section.RawPtr+$section.RawSize),([long]$Pe.ImageBase+$section.VirtualAddress),[long[]]$globals,[long[]]$globals)
    }
    $matches = @()
    foreach ($lea in $refs) {
        $local = $lea+7
        $size = 0
        if (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x4d))) { $size = 4 }
        elseif (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x8d))) { $size = 7 }
        elseif (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x4c,0x24))) { $size = 5 }
        elseif (Test-ByteSequenceAt $Pe.Bytes $local ([byte[]](0x48,0x8d,0x8c,0x24))) { $size = 8 }
        $call = $local+$size
        if ($size -eq 0 -or ($call+5) -gt $Pe.Bytes.Length -or $Pe.Bytes[$call] -ne 0xe8) { continue }
        $copyVa = Resolve-Relative32TargetVa $Pe $call 1
        $section = Get-PESectionForVa $Pe $copyVa
        if ($null -eq $section -or -not (Test-PESectionExecutable $section)) { continue }
        $sourceVa = Resolve-Relative32TargetVa $Pe $lea 3
        $sourceOff = Convert-PEImageVaToOffset $Pe $sourceVa
        $kind = 'original-simsun'
        if ($section.Name -eq '.asfont') {
            $stub = Convert-PEImageVaToOffset $Pe $copyVa
            if ($null -eq $stub -or
                -not (Test-ByteSequenceAt $Pe.Bytes $stub ([byte[]](0x48,0x8d,0x15))) -or
                -not (Test-ByteSequenceAt $Pe.Bytes ($stub+7) ([byte[]](0x48,0x89,0x15))) -or
                -not (Test-ByteSequenceAt $Pe.Bytes ($stub+14) ([byte[]](0x48,0x8d,0x15))) -or $Pe.Bytes[$stub+21] -ne 0xe9) {
                throw 'Unrecognized font adapter in .asfont'
            }
            $sourceVa = Resolve-Relative32TargetVa $Pe $stub 3
            $sourceOff = Convert-PEImageVaToOffset $Pe $sourceVa
            if ($sourceOff -ne $section.RawPtr) { throw 'Invalid font adapter source' }
            $font = Read-AsciiCString $Pe.Bytes $sourceOff 241
            if (-not (Test-ByteSequenceAt $Pe.Bytes ($sourceOff+$font.Length+1) $Script:PatchMarker)) { throw 'Missing font adapter marker' }
            $copyVa = Resolve-Relative32TargetVa $Pe ($stub+21) 1
            $kind = 'existing-adobe-no-simsun'
        }
        $matches += [pscustomobject]@{
            Kind = $kind; LeaRdxOffset = $lea; AssignCallOffset = $call; CopyAssignVa = $copyVa
            SourceVa = $sourceVa; SourceOffset = $sourceOff; FontName = (Read-AsciiCString $Pe.Bytes $sourceOff 241)
        }
    }
    if ($matches.Count -gt 1) { throw 'Multiple Chinese string assignments found; refusing an ambiguous patch' }
    if ($matches.Count -eq 0) { return $null }
    return $matches[0]
}

function New-UIFrameworkStringPatchPlan {
    param([string]$Path, [string]$NewFont)
    $fontBytes = ConvertTo-AsciiFontBytes $NewFont
    $payload = New-PatchedFontPayload $fontBytes
    $pe = Read-PortableExecutableImage $Path
    $candidate = Find-UIFrameworkStringCandidate $pe
    if ($null -eq $candidate) { return New-PEFontPatchPlan -Path $Path -NewFont $NewFont }
    if ($candidate.Kind -eq 'existing-adobe-no-simsun' -and $candidate.FontName -eq $NewFont) {
        return [pscustomobject]@{ Changed = $false; BackupRequired = $false; Bytes = $pe.Bytes; Lines = @((Get-Text 'AlreadyPatched')) }
    }
    $sections = @($pe.Sections | Where-Object { $_.Name -eq '.asfont' })
    $section = $null
    if ($sections.Count -gt 0) { $section = $sections[0] }
    $coff = [int](Read-U32 $pe.Bytes 0x3c)+4
    $optional = $coff+20
    if ($null -eq $section) {
        $count = Read-U16 $pe.Bytes ($coff+2)
        $header = $optional+(Read-U16 $pe.Bytes ($coff+16))+$count*40
        $firstRaw = ($pe.Sections | Where-Object { $_.RawSize -gt 0 } | Measure-Object RawPtr -Minimum).Minimum
        if (($header+40) -gt $firstRaw) { throw 'No room for a font section header' }
        $fileAlign = Read-U32 $pe.Bytes ($optional+36)
        $rawPtr = [int](Align-Up $pe.Bytes.Length $fileAlign)
        $rva = 0
        foreach ($s in $pe.Sections) { $rva = [Math]::Max($rva,$s.VirtualAddress+[Math]::Max($s.VirtualSize,$s.RawSize)) }
        $rva = [int](Align-Up $rva $pe.SectionAlignment)
        $rawSize = [int](Align-Up 512 $fileAlign)
        $bytes = New-Object byte[] ($rawPtr+$rawSize)
        [Array]::Copy($pe.Bytes,$bytes,$pe.Bytes.Length)
        $pe.Bytes = $bytes
        [Array]::Clear($pe.Bytes,$header,40)
        Write-ByteSequence $pe.Bytes $header ([Text.Encoding]::ASCII.GetBytes('.asfont'))
        Write-U32 $pe.Bytes ($header+8) 512
        Write-U32 $pe.Bytes ($header+12) $rva
        Write-U32 $pe.Bytes ($header+16) $rawSize
        Write-U32 $pe.Bytes ($header+20) $rawPtr
        Write-U32 $pe.Bytes ($header+36) ([uint32]3758096416)
        Write-ByteSequence $pe.Bytes ($coff+2) ([BitConverter]::GetBytes([uint16]($count+1)))
        $section = [pscustomobject]@{ Name = '.asfont'; VirtualSize = 512; VirtualAddress = $rva; RawSize = $rawSize; RawPtr = $rawPtr; Characteristics = [uint32]3758096416; HeaderOffset = $header }
        $pe.Sections.Add($section) | Out-Null
        Write-U32 $pe.Bytes ($optional+4) ((Read-U32 $pe.Bytes ($optional+4))+$rawSize)
        Write-U32 $pe.Bytes ($optional+60) ([Math]::Max((Read-U32 $pe.Bytes ($optional+60)),(Align-Up ($header+40) $fileAlign)))
        Update-PEImageSize $pe
    } elseif ($candidate.Kind -ne 'existing-adobe-no-simsun') { throw 'An unrelated .asfont section already exists' }
    if ((Read-U16 $pe.Bytes $coff) -ne 0x8664 -or (Read-U16 $pe.Bytes $optional) -ne 0x20b -or $section.RawSize -lt 512 -or $section.VirtualSize -lt 512) {
        throw 'The font adapter requires an x64 PE section with 512 mapped bytes'
    }
    $base = $section.RawPtr
    $fontVa = Convert-PEImageOffsetToVa $pe $base
    $objectVa = Convert-PEImageOffsetToVa $pe ($base+448)
    $stubVa = Convert-PEImageOffsetToVa $pe ($base+480)
    [Array]::Clear($pe.Bytes,$base,512)
    Write-ByteSequence $pe.Bytes $base $payload
    Write-ByteSequence $pe.Bytes ($base+464) ([BitConverter]::GetBytes([int64]$fontBytes.Length))
    Write-ByteSequence $pe.Bytes ($base+472) ([BitConverter]::GetBytes([int64]([Math]::Max(16,$fontBytes.Length))))
    $stub = $base+480
    Write-ByteSequence $pe.Bytes $stub ([byte[]](0x48,0x8d,0x15,0,0,0,0,0x48,0x89,0x15,0,0,0,0,0x48,0x8d,0x15,0,0,0,0,0xe9,0,0,0,0))
    Write-I32 $pe.Bytes ($stub+3) ([int]($fontVa-($stubVa+7)))
    Write-I32 $pe.Bytes ($stub+10) ([int]($objectVa-($stubVa+14)))
    Write-I32 $pe.Bytes ($stub+17) ([int]($objectVa-($stubVa+21)))
    Write-I32 $pe.Bytes ($stub+22) ([int]($candidate.CopyAssignVa-($stubVa+26)))
    $callVa = Convert-PEImageOffsetToVa $pe $candidate.AssignCallOffset
    Write-I32 $pe.Bytes ($candidate.AssignCallOffset+1) ([int]($stubVa-($callVa+5)))
    $verified = Find-UIFrameworkStringCandidate $pe
    if ($null -eq $verified -or $verified.Kind -ne 'existing-adobe-no-simsun' -or $verified.FontName -ne $NewFont) { throw 'UIFramework Chinese string patch verification failed' }
    return [pscustomobject]@{
        Changed = $true; BackupRequired = $candidate.Kind -ne 'existing-adobe-no-simsun'; Bytes = $pe.Bytes
        Lines = @('Patch plan: UIFramework Chinese string assignment',
            (Get-Text -Key 'PreviousSource' -Values @($candidate.FontName,$candidate.Kind)),
            (Get-Text -Key 'PatchNewFont' -Values @($NewFont)),
            ('  Chinese CALL file offset: 0x{0:x}' -f $candidate.AssignCallOffset),
            ('  font section: .asfont, file offset 0x{0:x}' -f $base))
    }
}

function New-PEFontPatchPlan {
    param([string]$Path, [string]$NewFont, [switch]$PlanOnly)

    $fontBytes = ConvertTo-AsciiFontBytes $NewFont
    $payload = New-PatchedFontPayload $fontBytes
    $pe = Read-PortableExecutableImage $Path

    $candidates = @(Find-OriginalSimSunInitializerCandidates $pe)
    if ($candidates.Count -eq 0) {
        $candidates = @(Find-ExistingPatchInitializerCandidates $pe)
    }
    $candidate = Select-BestInitializerCandidate $candidates

    if ($candidate.Kind -eq 'existing-adobe-no-simsun' -and $candidate.FontName -eq $NewFont) {
        return [pscustomobject]@{
            Changed = $false
            BackupRequired = $false
            Bytes = $pe.Bytes
            Lines = @(
                (Get-Text 'AlreadyPatched'),
                (Get-Text -Key 'CurrentFont' -Values @($candidate.FontName)),
                (Get-Text -Key 'InitializerLeaOffset' -Values @($candidate.LeaRdxOffset))
            )
        }
    }

    $backupRequired = $candidate.Kind -ne 'existing-adobe-no-simsun'
    $cave = Find-SectionCave $pe $payload.Length $candidate
    Write-ByteSequence $pe.Bytes $cave.Offset $payload
    if ($cave.Capacity -gt $payload.Length) {
        for ($i = $payload.Length; $i -lt $cave.Capacity; $i++) {
            $pe.Bytes[$cave.Offset + $i] = 0
        }
    }

    if ($cave.ExtendsVirtualSize) {
        $newVirtualSize = ($cave.Offset - $cave.Section.RawPtr) + $payload.Length
        Set-PESectionVirtualSize $pe $cave.Section $newVirtualSize
    }

    Write-ByteSequence $pe.Bytes $candidate.MovR8Offset ([byte[]](0x41, 0xB8))
    Write-U32 $pe.Bytes ($candidate.MovR8Offset + 2) ([uint32]$fontBytes.Length)
    Set-LeaRdxTargetVa $pe $candidate.LeaRdxOffset $cave.Va

    $patchedLen = Read-U32 $pe.Bytes ($candidate.MovR8Offset + 2)
    $patchedVa = Resolve-Relative32TargetVa $pe $candidate.LeaRdxOffset 3
    $patchedOff = Convert-PEImageVaToOffset $pe $patchedVa -IncludeRawSlack
    if ($patchedLen -ne $fontBytes.Length -or $null -eq $patchedOff) {
        throw (Get-Text 'InternalPatchVerificationFailed')
    }
    for ($i = 0; $i -lt $fontBytes.Length; $i++) {
        if ($pe.Bytes[$patchedOff + $i] -ne $fontBytes[$i]) {
            throw (Get-Text 'PatchedInitializerWrongFont')
        }
    }

    $lines = @(
        (Get-Text 'PatchPlan'),
        (Get-Text -Key 'PreviousSource' -Values @($candidate.FontName, $candidate.Kind)),
        (Get-Text -Key 'PatchNewFont' -Values @($NewFont)),
        ("  {0}" -f (Get-Text -Key 'InitializerLeaOffset' -Values @($candidate.LeaRdxOffset))),
        (Get-Text -Key 'InitializerGlobalVa' -Values @($candidate.GlobalVa)),
        (Get-Text -Key 'StringCave' -Values @($cave.Description, $cave.Offset, $cave.Va))
    )
    if ($cave.ExtendsVirtualSize) {
        $lines += (Get-Text -Key 'ExtendedVirtualSize' -Values @($cave.Section.Name, $cave.Section.VirtualSize))
    }

    return [pscustomobject]@{
        Changed = $true
        BackupRequired = $backupRequired
        Bytes = $pe.Bytes
        Lines = $lines
    }
}

function New-IllustratorDvaaiFontPatchPlan {
    param([string]$Path, [string]$NewFont, [switch]$PlanOnly)

    $fontBytes = ConvertTo-AsciiFontBytes $NewFont
    $payload = New-PatchedFontPayload $fontBytes
    $pe = Read-PortableExecutableImage $Path

    $candidates = @(Find-OriginalIllustratorLocaleCandidates $pe)
    if ($candidates.Count -eq 0) {
        $candidates = @(Find-ExistingIllustratorLocaleCandidates $pe)
    }
    $selected = @(Select-IllustratorLocaleCandidates $candidates)

    $already = $true
    foreach ($candidate in $selected) {
        if ($candidate.Kind -ne 'illustrator-dvaai-existing' -or $candidate.FontName -ne $NewFont) {
            $already = $false
            break
        }
    }
    if ($already) {
        $lines = @(
            (Get-Text 'AlreadyPatched'),
            (Get-Text -Key 'CurrentFont' -Values @($NewFont)),
            (Get-Text 'IllustratorMapping')
        )
        foreach ($candidate in $selected) {
            $lines += (Get-Text -Key 'MappingLeaOffset' -Values @($candidate.Label, $candidate.LeaRdxOffset))
        }
        return [pscustomobject]@{
            Changed = $false
            BackupRequired = $false
            Bytes = $pe.Bytes
            Lines = $lines
        }
    }

    $existingSelected = @($selected | Where-Object { $_.Kind -eq 'illustrator-dvaai-existing' })
    $backupRequired = $existingSelected.Count -eq 0
    $cave = Find-SectionCave $pe $payload.Length $null
    Write-ByteSequence $pe.Bytes $cave.Offset $payload
    if ($cave.Capacity -gt $payload.Length) {
        for ($i = $payload.Length; $i -lt $cave.Capacity; $i++) {
            $pe.Bytes[$cave.Offset + $i] = 0
        }
    }
    if ($cave.ExtendsVirtualSize) {
        $newVirtualSize = ($cave.Offset - $cave.Section.RawPtr) + $payload.Length
        Set-PESectionVirtualSize $pe $cave.Section $newVirtualSize
    }

    foreach ($candidate in $selected) {
        Write-ByteSequence $pe.Bytes $candidate.MovR8Offset ([byte[]](0x41, 0xB8))
        Write-U32 $pe.Bytes ($candidate.MovR8Offset + 2) ([uint32]$fontBytes.Length)
        Set-LeaRdxTargetVa $pe $candidate.LeaRdxOffset $cave.Va
    }

    foreach ($candidate in $selected) {
        $patchedLen = Read-U32 $pe.Bytes ($candidate.MovR8Offset + 2)
        $patchedVa = Resolve-Relative32TargetVa $pe $candidate.LeaRdxOffset 3
        $patchedOff = Convert-PEImageVaToOffset $pe $patchedVa -IncludeRawSlack
        if ($patchedLen -ne $fontBytes.Length -or $null -eq $patchedOff) {
            throw (Get-Text 'InternalIllustratorVerificationFailed')
        }
        for ($i = 0; $i -lt $fontBytes.Length; $i++) {
            if ($pe.Bytes[$patchedOff + $i] -ne $fontBytes[$i]) {
                throw (Get-Text 'PatchedIllustratorWrongFont')
            }
        }
    }

    $old = (($selected | ForEach-Object { "$($_.Label)='$($_.FontName)'" }) -join ', ')
    $lines = @(
        (Get-Text 'IllustratorMappingPatch'),
        (Get-Text -Key 'PreviousSources' -Values @($old)),
        (Get-Text -Key 'PatchNewFont' -Values @($NewFont))
    )
    foreach ($candidate in $selected) {
        $lines += (Get-Text -Key 'MappingLeaOffset' -Values @($candidate.Label, $candidate.LeaRdxOffset))
    }
    $lines += (Get-Text -Key 'StringCave' -Values @($cave.Description, $cave.Offset, $cave.Va))
    if ($cave.ExtendsVirtualSize) {
        $lines += (Get-Text -Key 'ExtendedVirtualSize' -Values @($cave.Section.Name, $cave.Section.VirtualSize))
    }

    return [pscustomobject]@{
        Changed = $true
        BackupRequired = $backupRequired
        Bytes = $pe.Bytes
        Lines = $lines
    }
}

function Test-CurrentProcessElevated {
    try {
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Get-ProductSpecs {
    param([string]$ProductKey = 'All')
    if ($ProductKey -eq 'All') {
        return @($Script:SupportedProducts)
    }
    return @($Script:SupportedProducts | Where-Object { $_.Key -eq $ProductKey })
}

function Expand-UserPath {
    param([string]$PathText)
    if ([string]::IsNullOrWhiteSpace($PathText)) {
        return $null
    }
    return [Environment]::ExpandEnvironmentVariables($PathText.Trim().Trim('"'))
}

function ConvertTo-RegistryPathCandidate {
    param([string]$RawPath)
    $path = Expand-UserPath $RawPath
    if ([string]::IsNullOrWhiteSpace($path)) {
        return $null
    }
    if (-not (Test-Path -LiteralPath $path) -and $path -match '^(?<file>.+\.exe),\d+$') {
        $path = $Matches.file.Trim('"')
    }
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        return Split-Path -Parent $path
    }
    return $path
}

function Get-ProductTargetPathCandidates {
    param(
        [string]$BasePath,
        [psobject]$Spec
    )
    $expanded = Expand-UserPath $BasePath
    if ([string]::IsNullOrWhiteSpace($expanded)) {
        return @()
    }
    if (Test-Path -LiteralPath $expanded -PathType Leaf) {
        $leaf = Split-Path -Leaf $expanded
        if ($Spec.Key -eq 'Premiere' -and $leaf -ieq $Script:PremiereExeName -and
            -not (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $expanded) $Script:TargetDllName))) {
            return @((Resolve-Path -LiteralPath $expanded).Path)
        }
        if ($leaf -ieq $Spec.TargetName) {
            return @((Resolve-Path -LiteralPath $expanded).Path)
        }
        if ($leaf -ieq $Spec.ExeName) {
            $expanded = Split-Path -Parent $expanded
        } else {
            return @()
        }
    }
    if (Test-Path -LiteralPath $expanded -PathType Container) {
        return @($Spec.TargetRelPaths | ForEach-Object { Join-Path $expanded $_ })
    }
    return @()
}

function Resolve-ProductTargetPath {
    param(
        [string]$BasePath,
        [psobject]$Spec
    )
    foreach ($candidate in (Get-ProductTargetPathCandidates -BasePath $BasePath -Spec $Spec)) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }
    return $null
}

function Test-ProductTargetPathExists {
    param(
        [string]$BasePath,
        [psobject]$Spec
    )
    return $null -ne (Resolve-ProductTargetPath -BasePath $BasePath -Spec $Spec)
}

function New-PatchTarget {
    param(
        [psobject]$Spec,
        [string]$InstallPath,
        [string]$TargetPath,
        [string]$Source
    )
    $resolvedInstallPath = $InstallPath
    $resolvedTargetPath = $TargetPath
    try {
        if (Test-Path -LiteralPath $InstallPath) {
            $resolvedInstallPath = (Resolve-Path -LiteralPath $InstallPath).Path
        }
    } catch {
    }
    try {
        $resolvedTargetPath = (Resolve-Path -LiteralPath $TargetPath).Path
    } catch {
    }
    return [pscustomobject]@{
        ProductKey = $Spec.Key
        ProductName = $Spec.DisplayName
        InstallPath = $resolvedInstallPath
        TargetPath = $resolvedTargetPath
        TargetFile = Split-Path -Leaf $resolvedTargetPath
        Source = $Source
    }
}

function New-PatchTargetFromInstallPath {
    param(
        [psobject]$Spec,
        [string]$InstallPath,
        [string]$Source
    )
    $targetPath = Resolve-ProductTargetPath -BasePath $InstallPath -Spec $Spec
    if ($null -eq $targetPath) {
        return $null
    }
    return New-PatchTarget -Spec $Spec -InstallPath $InstallPath -TargetPath $targetPath -Source $Source
}

function Resolve-ManualPatchTarget {
    param(
        [string]$PathText,
        [string]$ProductKey = 'All'
    )
    $expanded = Expand-UserPath $PathText
    if ([string]::IsNullOrWhiteSpace($expanded)) {
        throw (Get-Text 'NeedPath')
    }
    foreach ($spec in (Get-ProductSpecs $ProductKey)) {
        $targetPath = Resolve-ProductTargetPath -BasePath $expanded -Spec $spec
        if ($null -ne $targetPath) {
            $installPath = if (Test-Path -LiteralPath $expanded -PathType Container) {
                $expanded
            } else {
                Split-Path -Parent $targetPath
            }
            return New-PatchTarget -Spec $spec -InstallPath $installPath -TargetPath $targetPath -Source 'manual'
        }
    }
    $expected = ((Get-ProductSpecs $ProductKey | ForEach-Object { $_.TargetName } | Sort-Object -Unique) -join ', ')
    throw (Get-Text -Key 'TargetNotFound' -Values @($expected, $PathText))
}

function Get-ProductSpecsForTargetPath {
    param([string]$TargetPath)
    $directory = Split-Path -Parent $TargetPath
    $leaf = Split-Path -Leaf $TargetPath
    $lowerPath = $TargetPath.ToLowerInvariant()
    $matches = @($Script:SupportedProducts | Where-Object {
        $leaf -ieq $_.TargetName -or
        $lowerPath.Contains($_.DisplayName.ToLowerInvariant()) -or
        (Test-Path -LiteralPath (Join-Path $directory $_.ExeName) -PathType Leaf)
    })
    if ($matches.Count -gt 0) {
        return $matches
    }
    return @($Script:SupportedProducts)
}

function Get-RunningProductNamesForTarget {
    param([string]$TargetPath)
    $running = New-Object System.Collections.Generic.List[string]
    foreach ($spec in (Get-ProductSpecsForTargetPath $TargetPath)) {
        try {
            if ($null -ne (Get-Process -Name $spec.ProcessName -ErrorAction SilentlyContinue)) {
                $running.Add($spec.DisplayName) | Out-Null
            }
        } catch {
        }
    }
    return @($running)
}

function Get-RegistryInstallTargets {
    param([string]$ProductKey = 'All')
    $registryRoots = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $records = New-Object System.Collections.Generic.List[object]
    foreach ($root in $registryRoots) {
        try {
            $items = Get-ItemProperty -Path $root -ErrorAction SilentlyContinue
        } catch {
            continue
        }
        foreach ($item in $items) {
            $matchingSpecs = @(Get-ProductSpecs $ProductKey | Where-Object { $item.DisplayName -like $_.DisplayPattern })
            if ($matchingSpecs.Count -eq 0) {
                continue
            }
            foreach ($location in @($item.InstallLocation, $item.InstallDir, $item.DisplayIcon)) {
                $installPath = ConvertTo-RegistryPathCandidate $location
                if ([string]::IsNullOrWhiteSpace($installPath)) {
                    continue
                }
                foreach ($spec in $matchingSpecs) {
                    $record = New-PatchTargetFromInstallPath -Spec $spec -InstallPath $installPath -Source 'registry'
                    if ($null -ne $record) {
                        $records.Add($record) | Out-Null
                        break
                    }
                }
                if ($records.Count -gt 0 -and $records[$records.Count - 1].InstallPath -eq $installPath) {
                    break
                }
            }
        }
    }
    return $records.ToArray()
}

function Get-CommonInstallTargets {
    param([string]$ProductKey = 'All')
    $roots = New-Object System.Collections.Generic.List[string]
    if (-not [string]::IsNullOrWhiteSpace(${env:ProgramFiles})) {
        $roots.Add((Join-Path ${env:ProgramFiles} 'Adobe')) | Out-Null
    }
    if (-not [string]::IsNullOrWhiteSpace(${env:ProgramFiles(x86)})) {
        $roots.Add((Join-Path ${env:ProgramFiles(x86)} 'Adobe')) | Out-Null
    }

    $records = New-Object System.Collections.Generic.List[object]
    foreach ($root in $roots.ToArray()) {
        if (-not (Test-Path -LiteralPath $root -PathType Container)) {
            continue
        }
        foreach ($spec in (Get-ProductSpecs $ProductKey)) {
            Get-ChildItem -LiteralPath $root -Directory -Filter $spec.FolderFilter -ErrorAction SilentlyContinue | ForEach-Object {
                $record = New-PatchTargetFromInstallPath -Spec $spec -InstallPath $_.FullName -Source 'common'
                if ($null -ne $record) {
                    $records.Add($record) | Out-Null
                }
            }
        }
    }
    return $records.ToArray()
}

function Find-AdobeInstallations {
    param([string]$ProductKey = 'All')
    $seenTargets = @{}
    $records = New-Object System.Collections.Generic.List[object]
    $discovered = @()
    $discovered += @(Get-RegistryInstallTargets $ProductKey)
    $discovered += @(Get-CommonInstallTargets $ProductKey)
    foreach ($record in $discovered) {
        if ($null -eq $record -or [string]::IsNullOrWhiteSpace($record.TargetPath)) {
            continue
        }
        $key = $record.TargetPath.ToLowerInvariant()
        if ($seenTargets.ContainsKey($key)) {
            continue
        }
        $seenTargets[$key] = $true
        $records.Add($record) | Out-Null
    }
    return @($records.ToArray() | Sort-Object ProductName, InstallPath)
}

function Get-TargetBackups {
    param([string]$TargetPath)
    $directory = Split-Path -Parent $TargetPath
    $leaf = Split-Path -Leaf $TargetPath
    return @(Get-ChildItem -LiteralPath $directory -File -Filter "$leaf.bak.no_simsun_*" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
}

function Select-HighestScoreItem {
    param([object[]]$Items)
    return @($Items | Sort-Object -Property Score -Descending | Select-Object -First 1)[0]
}

function New-PatchStatus {
    param(
        [psobject]$Target,
        [string]$State,
        [string]$FontName = '',
        [string]$Detail = ''
    )
    $backups = @(Get-TargetBackups -TargetPath $Target.TargetPath)
    return [pscustomobject]@{
        ProductName = $Target.ProductName
        TargetPath = $Target.TargetPath
        TargetFile = $Target.TargetFile
        State = $State
        FontName = $FontName
        Detail = $Detail
        BackupCount = $backups.Count
    }
}

function Get-GenericPEPatchStatus {
    param([psobject]$Target)
    $pe = Read-PortableExecutableImage $Target.TargetPath
    if ((Split-Path -Leaf $Target.TargetPath) -ieq $Script:TargetDllName) {
        $candidate = Find-UIFrameworkStringCandidate $pe
        if ($null -ne $candidate) {
            $state = if ($candidate.Kind -eq 'existing-adobe-no-simsun') { 'patched' } else { 'not-patched' }
            return New-PatchStatus -Target $Target -State $state -FontName $candidate.FontName -Detail ('0x{0:x}' -f $candidate.AssignCallOffset)
        }
    }
    $existingCandidates = @(Find-ExistingPatchInitializerCandidates $pe)
    if ($existingCandidates.Count -gt 0) {
        $candidate = Select-HighestScoreItem $existingCandidates
        return New-PatchStatus -Target $Target -State 'patched' -FontName $candidate.FontName -Detail ('0x{0:x}' -f $candidate.LeaRdxOffset)
    }

    $originalCandidates = @(Find-OriginalSimSunInitializerCandidates $pe)
    if ($originalCandidates.Count -gt 0) {
        $candidate = Select-HighestScoreItem $originalCandidates
        return New-PatchStatus -Target $Target -State 'not-patched' -FontName $candidate.FontName -Detail ('0x{0:x}' -f $candidate.LeaRdxOffset)
    }

    return New-PatchStatus -Target $Target -State 'unknown' -Detail (Get-Text 'NoKnownPattern')
}

function Get-IllustratorDvaaiPatchStatus {
    param([psobject]$Target)
    $pe = Read-PortableExecutableImage $Target.TargetPath
    $existingCandidates = @(Find-ExistingIllustratorLocaleCandidates $pe)
    if ($existingCandidates.Count -gt 0) {
        $candidateLabels = @(($existingCandidates | ForEach-Object { $_.Label } | Sort-Object -Unique))
        $labels = @('gb18030', 'default' | Where-Object { $candidateLabels -contains $_ })
        $labels += @($candidateLabels | Where-Object { $labels -notcontains $_ })
        $fonts = @(($existingCandidates | ForEach-Object { $_.FontName } | Sort-Object -Unique))
        $detail = if ($labels.Count -ge 2) {
            Get-Text -Key 'CompleteMapping' -Values @(($labels -join ', '))
        } else {
            Get-Text -Key 'IncompleteMapping' -Values @(($labels -join ', '))
        }
        $state = if ($labels -contains 'gb18030' -and $labels -contains 'default') { 'patched' } else { 'partial' }
        return New-PatchStatus -Target $Target -State $state -FontName ($fonts -join ', ') -Detail $detail
    }

    $originalCandidates = @(Find-OriginalIllustratorLocaleCandidates $pe)
    if ($originalCandidates.Count -gt 0) {
        $candidateLabels = @(($originalCandidates | ForEach-Object { $_.Label } | Sort-Object -Unique))
        $labels = @('gb18030', 'default' | Where-Object { $candidateLabels -contains $_ })
        $labels += @($candidateLabels | Where-Object { $labels -notcontains $_ })
        $fonts = @(($originalCandidates | ForEach-Object { $_.FontName } | Sort-Object -Unique))
        $detail = if ($labels.Count -ge 2) {
            Get-Text -Key 'CompleteMapping' -Values @(($labels -join ', '))
        } else {
            Get-Text -Key 'IncompleteMapping' -Values @(($labels -join ', '))
        }
        $state = if ($labels -contains 'gb18030' -and $labels -contains 'default') { 'not-patched' } else { 'partial' }
        return New-PatchStatus -Target $Target -State $state -FontName ($fonts -join ', ') -Detail $detail
    }

    return New-PatchStatus -Target $Target -State 'unknown' -Detail (Get-Text 'NoKnownPattern')
}

function Get-PatchStatusForTarget {
    param([psobject]$Target)
    try {
        $targetLeaf = Split-Path -Leaf $Target.TargetPath
        if ($targetLeaf -ieq $Script:PremiereExeName) {
            $candidate = Find-MergedPremiereThemeCandidate (Read-PortableExecutableImage $Target.TargetPath)
            $state = if ($candidate.Kind -eq 'existing-adobe-no-simsun') { 'patched' } else { 'not-patched' }
            return New-PatchStatus -Target $Target -State $state -FontName $candidate.FontName -Detail ('0x{0:x}' -f $candidate.LeaRdxOffset)
        }
        if ($targetLeaf -ieq $Script:IllustratorDvaaiName) {
            return Get-IllustratorDvaaiPatchStatus -Target $Target
        }
        if (($targetLeaf -ieq $Script:TargetDllName) -or
            ($targetLeaf -ieq $Script:AfterEffectsDvauiName) -or
            ($targetLeaf -ieq $Script:IllustratorExeName)) {
            return Get-GenericPEPatchStatus -Target $Target
        }
        return New-PatchStatus -Target $Target -State 'error' -Detail (Get-Text -Key 'UnsupportedStatusTarget' -Values @($targetLeaf))
    } catch {
        return New-PatchStatus -Target $Target -State 'error' -Detail $_.Exception.Message
    }
}

function Get-StatusLabel {
    param([string]$State)
    switch ($State) {
        'patched' { return Get-Text 'StatusPatched' }
        'not-patched' { return Get-Text 'StatusNotPatched' }
        'partial' { return Get-Text 'StatusPartial' }
        'error' { return Get-Text 'StatusError' }
        default { return Get-Text 'StatusUnknown' }
    }
}

function Show-PatchStatuses {
    param([psobject[]]$Targets)
    Write-Section (Get-Text 'StatusTitle')
    foreach ($target in $Targets) {
        $status = Get-PatchStatusForTarget -Target $target
        Write-Host $status.ProductName -ForegroundColor Cyan
        Write-Host ("  {0}: {1}" -f (Get-Text 'TargetFile'), $status.TargetPath)
        Write-Host ("  {0}: {1}" -f (Get-Text 'StatusLabel'), (Get-StatusLabel $status.State))
        if (-not [string]::IsNullOrWhiteSpace($status.FontName)) {
            $fontKey = if ($status.State -eq 'not-patched') { 'StatusOriginalFont' } else { 'StatusCurrentFont' }
            Write-Host ("  {0}" -f (Get-Text -Key $fontKey -Values @($status.FontName)))
        }
        if (-not [string]::IsNullOrWhiteSpace($status.Detail)) {
            Write-Host ("  {0}" -f (Get-Text -Key 'StatusDetails' -Values @($status.Detail)))
        }
        $backupText = if ($status.BackupCount -gt 0) {
            Get-Text -Key 'StatusFoundBackups' -Values @($status.BackupCount)
        } else {
            Get-Text 'StatusNoBackups'
        }
        Write-Host ("  {0}" -f $backupText)
    }
}

function New-MenuItem {
    param(
        [string]$Label,
        [object]$Value
    )
    return [pscustomobject]@{
        Label = $Label
        Value = $Value
    }
}

function Read-MenuChoice {
    param(
        [string]$Prompt,
        [object[]]$Items,
        [int]$DefaultIndex = -1
    )
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $suffix = if ($i -eq $DefaultIndex) { ' *' } else { '' }
        $lines = @($Items[$i].Label -split "(`r`n|`n|`r)")
        Write-Host ("  {0}. {1}{2}" -f ($i + 1), $lines[0], $suffix)
        for ($lineIndex = 1; $lineIndex -lt $lines.Count; $lineIndex++) {
            if (-not [string]::IsNullOrWhiteSpace($lines[$lineIndex])) {
                Write-Host ("     {0}" -f $lines[$lineIndex])
            }
        }
    }
    while ($true) {
        $answer = Read-Host $Prompt
        if ([string]::IsNullOrWhiteSpace($answer) -and $DefaultIndex -ge 0) {
            return $Items[$DefaultIndex]
        }
        if ($answer -match '^\d+$') {
            $index = [int]$answer - 1
            if ($index -ge 0 -and $index -lt $Items.Count) {
                return $Items[$index]
            }
        }
        Write-WarningMessage (Get-Text 'InvalidNumber')
    }
}

function Read-Confirmation {
    param(
        [string]$Prompt,
        [bool]$Default = $false
    )
    $hint = if ($Default) { 'Y/n' } else { 'y/N' }
    while ($true) {
        $answer = (Read-Host "$Prompt [$hint]").Trim()
        if ([string]::IsNullOrWhiteSpace($answer)) {
            return $Default
        }
        if ($answer -match '^(y|yes|是|好|确认|確定)$') {
            return $true
        }
        if ($answer -match '^(n|no|否|不)$') {
            return $false
        }
        Write-WarningMessage (Get-Text 'YesNo')
    }
}

function Wait-ForMainMenu {
    [void](Read-Host (Get-Text 'ContinuePrompt'))
}

function Show-DetectedInstallations {
    param([string]$ProductKey = 'All')
    Write-Section (Get-Text 'Detecting')
    $targets = @(Find-AdobeInstallations $ProductKey)
    if ($targets.Count -eq 0) {
        Write-WarningMessage (Get-Text 'NoInstallations')
        return @()
    }
    Write-Section (Get-Text 'DetectedInstallations')
    for ($i = 0; $i -lt $targets.Count; $i++) {
        $target = $targets[$i]
        Write-Host ("  {0}. {1}" -f ($i + 1), $target.ProductName) -ForegroundColor Cyan
        Write-Host ("     {0}" -f $target.InstallPath)
        Write-Host ("     {0}: {1}" -f (Get-Text 'TargetFile'), $target.TargetPath)
    }
    return $targets
}

function Select-ProductScope {
    $items = New-Object System.Collections.Generic.List[object]
    $items.Add((New-MenuItem -Label (Get-Text 'ProductAll') -Value 'All')) | Out-Null
    foreach ($spec in $Script:SupportedProducts) {
        $items.Add((New-MenuItem -Label $spec.DisplayName -Value $spec.Key)) | Out-Null
    }
    $items.Add((New-MenuItem -Label (Get-Text 'Back') -Value '__back')) | Out-Null
    Write-Section (Get-Text 'ProductTitle')
    return (Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items.ToArray() -DefaultIndex 0).Value
}

function Select-PatchTargets {
    param(
        [string]$ProductKey,
        [switch]$DryRun
    )
    $detectedTargets = @(Show-DetectedInstallations $ProductKey)
    $items = New-Object System.Collections.Generic.List[object]
    if ($detectedTargets.Count -gt 1) {
        $label = if ($DryRun) { Get-Text 'DryRunAllDetected' } else { Get-Text 'PatchAllDetected' }
        $items.Add((New-MenuItem -Label $label -Value $detectedTargets)) | Out-Null
    }
    foreach ($target in $detectedTargets) {
        $items.Add((New-MenuItem -Label $target.ProductName -Value @($target))) | Out-Null
    }
    $items.Add((New-MenuItem -Label (Get-Text 'EnterPathManually') -Value '__manual')) | Out-Null
    $items.Add((New-MenuItem -Label (Get-Text 'Back') -Value '__back')) | Out-Null

    while ($true) {
        Write-Section (Get-Text 'TargetMenuTitle')
        $choice = Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items.ToArray()
        if ($choice.Value -eq '__back') {
            return @()
        }
        if ($choice.Value -eq '__manual') {
            $manualPath = Read-Host (Get-Text 'ManualPathPrompt')
            try {
                return @((Resolve-ManualPatchTarget -PathText $manualPath -ProductKey $ProductKey))
            } catch {
                Write-ErrorMessage $_.Exception.Message
                continue
            }
        }
        return @($choice.Value)
    }
}

function Select-RestoreTargets {
    param([string]$ProductKey)
    $detectedTargets = @(Show-DetectedInstallations $ProductKey)
    $items = New-Object System.Collections.Generic.List[object]
    if ($detectedTargets.Count -gt 1) {
        $items.Add((New-MenuItem -Label (Get-Text 'RestoreAllDetected') -Value ([pscustomobject]@{
            Targets = $detectedTargets
            UseLatestBackup = $true
        }))) | Out-Null
    }
    foreach ($target in $detectedTargets) {
        $items.Add((New-MenuItem -Label $target.ProductName -Value ([pscustomobject]@{
            Targets = @($target)
            UseLatestBackup = $false
        }))) | Out-Null
    }
    $items.Add((New-MenuItem -Label (Get-Text 'EnterPathManually') -Value '__manual')) | Out-Null
    $items.Add((New-MenuItem -Label (Get-Text 'Back') -Value '__back')) | Out-Null

    while ($true) {
        Write-Section (Get-Text 'RestoreTargetMenuTitle')
        $choice = Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items.ToArray()
        if ($choice.Value -eq '__back') {
            return [pscustomobject]@{ Targets = @(); UseLatestBackup = $false }
        }
        if ($choice.Value -eq '__manual') {
            $manualPath = Read-Host (Get-Text 'ManualPathPrompt')
            try {
                return [pscustomobject]@{
                    Targets = @((Resolve-ManualPatchTarget -PathText $manualPath -ProductKey $ProductKey))
                    UseLatestBackup = $false
                }
            } catch {
                Write-ErrorMessage $_.Exception.Message
                continue
            }
        }
        return $choice.Value
    }
}

function Select-SinglePatchTarget {
    param(
        [string]$ProductKey,
        [string]$TitleKey = 'TargetMenuTitle'
    )
    $detectedTargets = @(Show-DetectedInstallations $ProductKey)
    $items = New-Object System.Collections.Generic.List[object]
    foreach ($target in $detectedTargets) {
        $items.Add((New-MenuItem -Label $target.ProductName -Value $target)) | Out-Null
    }
    $items.Add((New-MenuItem -Label (Get-Text 'EnterPathManually') -Value '__manual')) | Out-Null
    $items.Add((New-MenuItem -Label (Get-Text 'Back') -Value '__back')) | Out-Null

    while ($true) {
        Write-Section (Get-Text $TitleKey)
        $choice = Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items.ToArray()
        if ($choice.Value -eq '__back') {
            return $null
        }
        if ($choice.Value -eq '__manual') {
            $manualPath = Read-Host (Get-Text 'ManualPathPrompt')
            try {
                return Resolve-ManualPatchTarget -PathText $manualPath -ProductKey $ProductKey
            } catch {
                Write-ErrorMessage $_.Exception.Message
                continue
            }
        }
        return $choice.Value
    }
}

function Select-FontName {
    $items = @(
        (New-MenuItem -Label ("Microsoft YaHei UI ({0})" -f (Get-Text 'Recommended')) -Value 'Microsoft YaHei UI'),
        (New-MenuItem -Label 'Noto Sans CJK SC' -Value 'Noto Sans CJK SC'),
        (New-MenuItem -Label 'Source Han Sans SC' -Value 'Source Han Sans SC'),
        (New-MenuItem -Label (Get-Text 'CustomFont') -Value '__custom')
    )
    while ($true) {
        Write-Section (Get-Text 'FontTitle')
        $choice = Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items -DefaultIndex 0
        if ($choice.Value -ne '__custom') {
            [void](ConvertTo-AsciiFontBytes $choice.Value)
            return $choice.Value
        }
        $customFont = Read-Host (Get-Text 'CustomFontPrompt')
        try {
            [void](ConvertTo-AsciiFontBytes $customFont)
            return $customFont.Trim()
        } catch {
            Write-ErrorMessage $_.Exception.Message
        }
    }
}

function New-TargetBackup {
    param([string]$TargetPath)
    $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $leaf = Split-Path -Leaf $TargetPath
    $backup = Join-Path (Split-Path -Parent $TargetPath) "$leaf.bak.no_simsun_$timestamp"
    Copy-Item -LiteralPath $TargetPath -Destination $backup -Force
    return $backup
}

function Select-BackupFile {
    param([string]$TargetPath)
    $backups = @(Get-TargetBackups -TargetPath $TargetPath)
    if ($backups.Count -eq 0) {
        Write-WarningMessage (Get-Text 'NoBackupFiles')
    }
    $items = New-Object System.Collections.Generic.List[object]
    foreach ($backup in $backups) {
        $items.Add((New-MenuItem -Label "$($backup.Name)  ($($backup.LastWriteTime))" -Value $backup.FullName)) | Out-Null
    }
    $items.Add((New-MenuItem -Label (Get-Text 'EnterBackupManually') -Value '__manual')) | Out-Null
    $items.Add((New-MenuItem -Label (Get-Text 'Back') -Value '__back')) | Out-Null

    while ($true) {
        Write-Section (Get-Text 'BackupMenuTitle')
        $choice = Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items.ToArray()
        if ($choice.Value -eq '__back') {
            return $null
        }
        if ($choice.Value -eq '__manual') {
            $manualBackup = Read-Host (Get-Text 'BackupPathPrompt')
            if (Test-Path -LiteralPath $manualBackup -PathType Leaf) {
                return (Resolve-Path -LiteralPath $manualBackup).Path
            }
            Write-WarningMessage (Get-Text 'BackupNotFound')
            continue
        }
        return $choice.Value
    }
}

function New-PatchPlanForTarget {
    param(
        [string]$TargetPath,
        [string]$FontName,
        [switch]$DryRun
    )
    $targetLeaf = Split-Path -Leaf $TargetPath
    if ($targetLeaf -ieq $Script:TargetDllName) {
        return New-UIFrameworkStringPatchPlan -Path $TargetPath -NewFont $FontName
    }
    if ($targetLeaf -ieq $Script:PremiereExeName) {
        return New-MergedPremiereFontPatchPlan -Path $TargetPath -NewFont $FontName
    }
    if ($targetLeaf -ieq $Script:IllustratorDvaaiName) {
        return New-IllustratorDvaaiFontPatchPlan -Path $TargetPath -NewFont $FontName -PlanOnly:$DryRun
    }
    if (($targetLeaf -ieq $Script:TargetDllName) -or
        ($targetLeaf -ieq $Script:AfterEffectsDvauiName) -or
        ($targetLeaf -ieq $Script:IllustratorExeName)) {
        return New-PEFontPatchPlan -Path $TargetPath -NewFont $FontName -PlanOnly:$DryRun
    }
    throw (Get-Text -Key 'UnsupportedTargetFile' -Values @($targetLeaf))
}

function Invoke-SinglePatchTarget {
    param(
        [psobject]$Target,
        [string]$FontName,
        [switch]$DryRun,
        [switch]$AutoConfirm,
        [switch]$AllowRunning
    )

    Write-Section ("{0} - {1}" -f $Target.ProductName, $Target.TargetFile)
    Write-Host ("{0}: {1}" -f (Get-Text 'Target'), $Target.TargetPath)
    Write-Host ("{0}: {1}" -f (Get-Text 'Font'), $FontName)

    $runningProducts = @(Get-RunningProductNamesForTarget $Target.TargetPath)
    if ($runningProducts.Count -gt 0 -and -not $AllowRunning) {
        $runningMessage = Get-Text -Key 'Running' -Values @(($runningProducts -join ', '))
        if ($AutoConfirm) {
            throw $runningMessage
        }
        Write-WarningMessage $runningMessage
        if (-not (Read-Confirmation -Prompt (Get-Text 'ContinueAnyway') -Default $false)) {
            Write-WarningMessage (Get-Text 'OperationSkipped')
            return
        }
    }

    if ($Target.TargetPath -like '*\Program Files\*' -and -not (Test-CurrentProcessElevated)) {
        if ($AutoConfirm) {
            Write-WarningMessage (Get-Text 'ProgramFilesWarning')
        } else {
            Write-WarningMessage (Get-Text 'ProgramFilesWarning')
            if (-not (Read-Confirmation -Prompt (Get-Text 'ContinueAnyway') -Default $false)) {
                Write-WarningMessage (Get-Text 'OperationSkipped')
                return
            }
        }
    }

    Write-Section (Get-Text 'AnalyzePatch')
    $result = New-PatchPlanForTarget -TargetPath $Target.TargetPath -FontName $FontName -DryRun:$DryRun
    $result.Lines | ForEach-Object { Write-Host $_ }

    if (-not $result.Changed) {
        Write-SuccessMessage (Get-Text 'NoChange')
        return
    }
    if ($DryRun) {
        Write-SuccessMessage (Get-Text 'DryRunNoWrite')
        return
    }

    if (-not $AutoConfirm -and -not (Read-Confirmation -Prompt (Get-Text 'ConfirmPatch') -Default $true)) {
        Write-WarningMessage (Get-Text 'OperationSkipped')
        return
    }

    $backupRequired = $true
    if ($null -ne $result.PSObject.Properties['BackupRequired']) {
        $backupRequired = [bool]$result.BackupRequired
    }
    $backup = $null
    if ($backupRequired) {
        $backup = New-TargetBackup $Target.TargetPath
    }
    [System.IO.File]::WriteAllBytes($Target.TargetPath, $result.Bytes)
    if ($backupRequired) {
        Write-Host ("{0}: {1}" -f (Get-Text 'Backup'), $backup)
    } else {
        Write-Host (Get-Text 'BackupSkippedAlreadyPatched')
    }
    Write-SuccessMessage (Get-Text 'PatchApplied')
}

function Invoke-PatchTargets {
    param(
        [psobject[]]$Targets,
        [string]$FontName,
        [switch]$DryRun,
        [switch]$AutoConfirm,
        [switch]$AllowRunning
    )
    [void](ConvertTo-AsciiFontBytes $FontName)
    foreach ($target in $Targets) {
        try {
            Invoke-SinglePatchTarget -Target $target -FontName $FontName -DryRun:$DryRun -AutoConfirm:$AutoConfirm -AllowRunning:$AllowRunning
        } catch {
            Write-ErrorMessage (Get-Text -Key 'OperationFailed' -Values @($_.Exception.Message))
        }
    }
}

function Invoke-RestoreTarget {
    param(
        [psobject]$Target,
        [string]$Backup,
        [switch]$AutoConfirm
    )
    if ([string]::IsNullOrWhiteSpace($Backup)) {
        $Backup = Select-BackupFile -TargetPath $Target.TargetPath
        if ([string]::IsNullOrWhiteSpace($Backup)) {
            return
        }
    }
    if (-not (Test-Path -LiteralPath $Backup -PathType Leaf)) {
        throw (Get-Text 'BackupNotFound')
    }
    Write-Host ("{0}: {1}" -f (Get-Text 'Target'), $Target.TargetPath)
    Write-Host ("{0}: {1}" -f (Get-Text 'Backup'), $Backup)
    if (-not $AutoConfirm -and -not (Read-Confirmation -Prompt (Get-Text 'ConfirmRestore') -Default $false)) {
        Write-WarningMessage (Get-Text 'OperationSkipped')
        return
    }
    Copy-Item -LiteralPath $Backup -Destination $Target.TargetPath -Force
    Remove-Item -LiteralPath $Backup -Force
    Write-SuccessMessage (Get-Text 'RestoreDone')
    Write-Host (Get-Text -Key 'BackupDeleted' -Values @($Backup))
}

function Invoke-RestoreTargets {
    param(
        [psobject[]]$Targets,
        [switch]$AutoConfirm
    )
    foreach ($target in $Targets) {
        $backups = @(Get-TargetBackups -TargetPath $target.TargetPath)
        if ($backups.Count -eq 0) {
            Write-WarningMessage (Get-Text -Key 'RestoreSkippedNoBackup' -Values @($target.ProductName))
            continue
        }
        try {
            Invoke-RestoreTarget -Target $target -Backup $backups[0].FullName -AutoConfirm:$AutoConfirm
        } catch {
            Write-ErrorMessage (Get-Text -Key 'OperationFailed' -Values @($_.Exception.Message))
        }
    }
}

function Invoke-InteractivePatch {
    param([switch]$DryRun)
    $productScope = Select-ProductScope
    if ($productScope -eq '__back') {
        return
    }
    $targets = @(Select-PatchTargets -ProductKey $productScope -DryRun:$DryRun)
    if ($targets.Count -eq 0) {
        return
    }
    $fontName = Select-FontName
    $confirmKey = if ($DryRun) { 'ConfirmDryRun' } else { 'ConfirmPatch' }
    if (-not (Read-Confirmation -Prompt (Get-Text $confirmKey) -Default $true)) {
        Write-WarningMessage (Get-Text 'OperationSkipped')
        return
    }
    Invoke-PatchTargets -Targets $targets -FontName $fontName -DryRun:$DryRun -AutoConfirm -AllowRunning:$AllowRunning
}

function Invoke-InteractiveStatus {
    $productScope = Select-ProductScope
    if ($productScope -eq '__back') {
        return
    }
    $targets = @(Find-AdobeInstallations $productScope)
    if ($targets.Count -eq 0) {
        Write-WarningMessage (Get-Text 'NoInstallations')
        return
    }
    Show-PatchStatuses -Targets $targets
}

function Invoke-InteractiveRestore {
    $productScope = Select-ProductScope
    if ($productScope -eq '__back') {
        return
    }
    $selection = Select-RestoreTargets -ProductKey $productScope
    $targets = @($selection.Targets)
    if ($targets.Count -eq 0) {
        return
    }
    try {
        Show-PatchStatuses -Targets $targets
        if ($selection.UseLatestBackup) {
            if (-not (Read-Confirmation -Prompt (Get-Text 'ConfirmRestoreAll') -Default $false)) {
                Write-WarningMessage (Get-Text 'OperationSkipped')
                return
            }
            Invoke-RestoreTargets -Targets $targets -AutoConfirm
            return
        }
        Invoke-RestoreTarget -Target $targets[0]
    } catch {
        Write-ErrorMessage (Get-Text -Key 'OperationFailed' -Values @($_.Exception.Message))
    }
}

function Select-UiLanguage {
    $items = @(
        (New-MenuItem -Label '中文' -Value 'zh-CN'),
        (New-MenuItem -Label 'English' -Value 'en-US'),
        (New-MenuItem -Label (Get-Text 'Back') -Value '__back')
    )
    Write-Section (Get-Text 'LanguageTitle')
    $choice = Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items -DefaultIndex 0
    if ($choice.Value -ne '__back') {
        $Script:UiLanguage = $choice.Value
        Write-SuccessMessage (Get-Text 'LanguageChanged')
    }
}

function Start-InteractiveMenu {
    Assert-Windows
    while ($true) {
        Write-AppTitle
        Write-Section (Get-Text 'MainTitle')
        $items = @(
            (New-MenuItem -Label (Get-Text 'MainPatch') -Value 'patch'),
            (New-MenuItem -Label (Get-Text 'MainDryRun') -Value 'dry-run'),
            (New-MenuItem -Label (Get-Text 'MainStatus') -Value 'status'),
            (New-MenuItem -Label (Get-Text 'MainRestore') -Value 'restore'),
            (New-MenuItem -Label (Get-Text 'MainList') -Value 'list'),
            (New-MenuItem -Label (Get-Text 'MainLanguage') -Value 'language'),
            (New-MenuItem -Label (Get-Text 'MainQuit') -Value 'quit')
        )
        $choice = Read-MenuChoice -Prompt (Get-Text 'ChooseAction') -Items $items -DefaultIndex 0
        switch ($choice.Value) {
            'patch' {
                try { Invoke-InteractivePatch } catch { Write-ErrorMessage (Get-Text -Key 'OperationFailed' -Values @($_.Exception.Message)) }
                Wait-ForMainMenu
            }
            'dry-run' {
                try { Invoke-InteractivePatch -DryRun } catch { Write-ErrorMessage (Get-Text -Key 'OperationFailed' -Values @($_.Exception.Message)) }
                Wait-ForMainMenu
            }
            'status' {
                try { Invoke-InteractiveStatus } catch { Write-ErrorMessage (Get-Text -Key 'OperationFailed' -Values @($_.Exception.Message)) }
                Wait-ForMainMenu
            }
            'restore' {
                Invoke-InteractiveRestore
                Wait-ForMainMenu
            }
            'list' {
                [void](Show-DetectedInstallations $Product)
                Wait-ForMainMenu
            }
            'language' {
                Select-UiLanguage
            }
            'quit' {
                return
            }
        }
    }
}

function Start-CommandLineAction {
    Assert-Windows
    if ($Action -eq 'Menu') {
        Start-InteractiveMenu
        return
    }

    Write-AppTitle
    switch ($Action) {
        'List' {
            [void](Show-DetectedInstallations $Product)
        }
        'Patch' {
            if ($All) {
                $targets = @(Find-AdobeInstallations $Product)
            } elseif (-not [string]::IsNullOrWhiteSpace($Path)) {
                $targets = @((Resolve-ManualPatchTarget -PathText $Path -ProductKey $Product))
            } else {
                throw (Get-Text 'NeedAllOrPath')
            }
            if ($targets.Count -eq 0) {
                Write-WarningMessage (Get-Text 'NoInstallations')
                return
            }
            Invoke-PatchTargets -Targets $targets -FontName $Font -AutoConfirm:$Yes -AllowRunning:$AllowRunning
        }
        'DryRun' {
            if ($All) {
                $targets = @(Find-AdobeInstallations $Product)
            } elseif (-not [string]::IsNullOrWhiteSpace($Path)) {
                $targets = @((Resolve-ManualPatchTarget -PathText $Path -ProductKey $Product))
            } else {
                throw (Get-Text 'NeedAllOrPath')
            }
            if ($targets.Count -eq 0) {
                Write-WarningMessage (Get-Text 'NoInstallations')
                return
            }
            Invoke-PatchTargets -Targets $targets -FontName $Font -DryRun -AutoConfirm:$Yes -AllowRunning:$AllowRunning
        }
        'Status' {
            if (-not [string]::IsNullOrWhiteSpace($Path)) {
                $targets = @((Resolve-ManualPatchTarget -PathText $Path -ProductKey $Product))
            } else {
                $targets = @(Find-AdobeInstallations $Product)
            }
            if ($targets.Count -eq 0) {
                Write-WarningMessage (Get-Text 'NoInstallations')
                return
            }
            Show-PatchStatuses -Targets $targets
        }
        'Restore' {
            if ($All) {
                $targets = @(Find-AdobeInstallations $Product)
                if ($targets.Count -eq 0) {
                    Write-WarningMessage (Get-Text 'NoInstallations')
                    return
                }
                if (-not $Yes -and -not (Read-Confirmation -Prompt (Get-Text 'ConfirmRestoreAll') -Default $false)) {
                    Write-WarningMessage (Get-Text 'OperationSkipped')
                    return
                }
                Invoke-RestoreTargets -Targets $targets -AutoConfirm
                return
            }
            if ([string]::IsNullOrWhiteSpace($Path)) {
                throw (Get-Text 'NeedPath')
            }
            $target = Resolve-ManualPatchTarget -PathText $Path -ProductKey $Product
            if ([string]::IsNullOrWhiteSpace($BackupPath)) {
                $backups = @(Get-TargetBackups -TargetPath $target.TargetPath)
                if ($backups.Count -eq 0) {
                    throw (Get-Text 'NoBackupFiles')
                }
                Invoke-RestoreTarget -Target $target -Backup $backups[0].FullName -AutoConfirm:$Yes
                return
            }
            Invoke-RestoreTarget -Target $target -Backup $BackupPath -AutoConfirm:$Yes
        }
    }
}

try {
    Start-CommandLineAction
} catch {
    Write-ErrorMessage (Get-Text -Key 'OperationFailed' -Values @($_.Exception.Message))
    exit 1
}
