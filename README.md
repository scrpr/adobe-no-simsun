
# Adobe No SimSun

> [!CAUTION]
> 本项目仅修改本地已合法安装的 Adobe 软件的字体，**不涉及任何破解或盗版行为**。使用本项目即表示你理解并同意：因使用本工具造成的任何后果由使用者本人承担。如对软件改动有顾虑，请勿使用。

一键替换 Windows 版 Adobe 系列软件用户界面中硬编码的宋体（SimSun）。

---

## 这是什么

部分 Windows 版 Adobe 系列软件会在语言为中文时强制使用宋体，在高分屏下显示效果非常差。中文环境下字体的选择是被硬编码的，常规途径无法更改，非常的野蛮，非常的谔谔。本项目提供两个脚本，能将其替换为任意已安装的字体，改善UI文字的显示效果。

## 效果预览

![alt text](assets/preview.jpg)

## 支持应用

> [!IMPORTANT]
> 脚本仅在以下版本测试通过。其他版本不做任何保证。

+ Adobe After Effects 2026 `26.2.1`
+ Adobe Illustrator 2026 `30.4`
+ Adobe Premiere Pro 2026 `26.2.2`
+ Adobe Premiere Pro 2026 `26.5.2`
+ Adobe Media Encoder 2026 `26.2.2`
+ Adobe Media Encoder 2026 `26.5.2`


## 特性

- **自动检测**：扫描注册表与默认安装路径，自动定位所有支持的 Adobe 应用。
- **安全备份**：写入前自动在原文件旁创建带时间戳的备份，随时一键还原。
- **批量操作**：支持「一键 patch 所有检测到的应用」与「一键还原所有备份」。

## 快速开始

开始菜单中搜索PowerShell，选择以管理员身份运行，然后复制并粘贴如下命令。

```powershell
irm https://raw.githubusercontent.com/scrpr/adobe-no-simsun/main/adobe_no_simsun_NoBOM.ps1 | iex
```

回车后根据向导提示操作。

> [!WARNING]
> `irm | iex` 会直接执行远程服务器返回的任意代码，等同于把电脑控制权交给该 URL 的持有者。
>
> - **永远不要**对来源不明的脚本使用这种方式。
> - 执行前请务必确认网址来源完全可信。

## 下载后运行

> [!NOTE]
> 修改 `Program Files` 下的文件需要管理员权限。运行脚本前请**先关闭对应的 Adobe 应用**。

1. 下载 [`adobe_no_simsun.ps1`](./adobe_no_simsun.ps1)。
2. 右键 PowerShell 「以管理员身份运行」。
3. 进入脚本所在目录后执行：

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\adobe_no_simsun.ps1
   ```

4. 按向导提示选择操作、应用、字体即可。


## PowerShell 命令行用法

```powershell
# 列出所有检测到的安装
.\adobe_no_simsun.ps1 -Action List

# 查看当前 patch 状态
.\adobe_no_simsun.ps1 -Action Status

# 对所有检测到的应用执行 dry-run
.\adobe_no_simsun.ps1 -Action DryRun -All

# 一键 patch 全部应用，使用指定字体，跳过确认
.\adobe_no_simsun.ps1 -Action Patch -All -Font "Microsoft YaHei UI" -Yes

# 指定单个应用与安装路径
.\adobe_no_simsun.ps1 -Action Patch -Product Premiere      -Yes
.\adobe_no_simsun.ps1 -Action Patch -Product MediaEncoder  -Font "Noto Sans CJK SC" -Yes
.\adobe_no_simsun.ps1 -Action Patch -Product AfterEffects  -Yes
.\adobe_no_simsun.ps1 -Action Patch -Product Illustrator   -Yes

# 还原备份
.\adobe_no_simsun.ps1 -Action Restore -All -Yes
```

支持的 `-Product` 取值：`Premiere`、`MediaEncoder`、`AfterEffects`、`Illustrator`、`All`
支持的 `-Action` 取值：`Menu`（默认）、`List`、`Status`、`DryRun`、`Patch`、`Restore`
切换语言：`-Language en-US` 或 `-Language zh-CN`

## Python 版用法

环境要求：**Python 3.8+**，无第三方依赖。

```powershell
# 默认字体 Microsoft YaHei UI，自动检测全部应用
python .\adobe_no_simsun.py

# 自定义字体
python .\adobe_no_simsun.py --font "Noto Sans CJK SC"

# 只 patch 指定应用
python .\adobe_no_simsun.py --product premiere
python .\adobe_no_simsun.py --product media-encoder
python .\adobe_no_simsun.py --product after-effects
python .\adobe_no_simsun.py --product illustrator

# 手动指定安装目录
python .\adobe_no_simsun.py --premiere-path       "C:\Program Files\Adobe\Adobe Premiere Pro 2026"
python .\adobe_no_simsun.py --after-effects-path  "C:\Program Files\Adobe\Adobe After Effects 2026\Support Files"
python .\adobe_no_simsun.py --illustrator-path    "C:\Program Files\Adobe\Adobe Illustrator 2026\Support Files\Contents\Windows"

# 预览将要进行的修改，不写盘
python .\adobe_no_simsun.py --dry-run

# 列出检测到的安装
python .\adobe_no_simsun.py --list
```

完整参数请运行 `python .\adobe_no_simsun.py --help`。

## 注意事项

- 请在运行脚本前关闭目标 Adobe 应用。
- 修改 `Program Files` 下的文件需要管理员权限，务必在管理员权限终端下运行脚本。
- Adobe 更新应用后，被 patch 的 DLL / EXE 通常会被覆盖，重新跑一次脚本即可。
- 字体可填任意系统已安装的字体的英文 family name（不要使用中文显示名）。注意不要太长，不然填充区域会不够。
