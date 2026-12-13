# C 盘空间完整诊断报告

生成时间：2026-11-20 23:40 | 全盘 robocopy 枚举（含隐藏/系统文件）

## 一、结论：不是东西多了，是页面文件在吃

| 时间 | C 盘可用 | pagefile.sys | hiberfil.sys |
|---|---|---|---|
| 21:55 | 106.18 GB | 24.94 GB | 12.47 GB |
| 23:30 | 93.22 GB | 37.50 GB | 12.77 GB |
| 变化 | **-12.96 GB** | **+12.56 GB** | +0.30 GB |

一小时内 C 盘少了 13GB，其中 12.56GB 全是 pagefile.sys 长出来的。该文件当前实际只用了 4.29GB（峰值 6.35GB），却占了 37.5GB —— 白占约 33GB。

机理：物理内存 31.18GB，可用仅 5.71GB。Windows 自动管理页面文件在内存压力下持续扩容，扩容后不会自动缩回，只有重启才回收。这就是清理完 → 用一会儿 → 又满的循环。

## 二、磁盘总览

| 盘符 | 总容量 | 已用 | 可用 | 使用率 |
|---|---|---|---|---|
| C: | 300.05 GB | 206.83 GB | 93.22 GB | 68.9% |
| D: | 400.00 GB | 217.98 GB | 182.02 GB | 54.5% |
| E: | 218.00 GB | 96.29 GB | 121.71 GB | 44.2% |
| F: | 635.56 GB | 497.04 GB | 138.52 GB | 78.2% |
| G: | 100.00 GB | 34.25 GB | 65.75 GB | 34.3% |
| H: | 253.71 GB | 7.10 GB | 246.61 GB | 2.8% |

## 三、顶层目录占用

| 目录 | 占用 | 说明 |
|---|---|---|
| C:\pagefile.sys | 37.50 GB | 虚拟内存，实际只用 4.29GB |
| C:\hiberfil.sys | 12.77 GB | 快速启动用，本机休眠不可用 |
| C:\Users | 57.34 GB | 其中 AppData 55.6GB |
| C:\Windows | 42.48 GB | System32 18.4GB + WinSxS 11.7GB |
| C:\Program Files | 27.63 GB | dotnet 5.63GB 最大 |
| C:\Program Files (x86) | 18.36 GB | SDKs 5.4GB 最大 |
| C:\ProgramData | 13.02 GB | NVIDIA 4.03GB + Autodesk 3.71GB |

## 四、可清理项：逐个文件清单

### 4.1 临时文件 + 更新残留 + 安装源缓存（可直接删）

| 大小 | 文件 | 分类 |
|---|---|---|
| 805 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\c02494b5bfcef52002b91df4d1d2cea6\621.24-notebook-win10-win11-64bit-international-nsd-dch-whql-g.exe | 7 安装源缓存 |
| 504 MB | C:\Program Files (x86)\Google\GoogleUpdater\crx_cache\53ac72b4c35bc89e79ff3c7d3674077fc18e3174ba6cc4fd705388371202c3b8 | 4 更新残留(可删) |
| 488 MB | C:\Users\Admin\AppData\Local\@genieworkbuddy-desktop-updater\installer.exe | 4 更新残留(可删) |
| 447 MB | C:\Users\Admin\AppData\Local\Temp\trae-cn-user-x64\TraeSetup-stable-2.3.103559.exe | 3 临时文件(可删) |
| 410 MB | C:\Users\Admin\AppData\Local\Temp\odis_download_dest\7CD87A4A-3177-3C72-901C-8FE72FD87EFD\pkg.odis.tar | 3 临时文件(可删) |
| 286 MB | C:\Users\Admin\AppData\Local\@deepseek-aidsh-desktop-updater\pending\deepseek-harness-0.2.2-rc.5-win-x64.exe | 4 更新残留(可删) |
| 286 MB | C:\Users\Admin\AppData\Local\@deepseek-aidsh-desktop-updater\installer.exe | 4 更新残留(可删) |
| 276 MB | C:\Users\Admin\AppData\Local\Temp\vscode-stable-user-x64\CodeSetup-stable-8a14f0cc1b08d531eb83255ea3764ae22aa932b5.exe | 3 临时文件(可删) |
| 250 MB | C:\ProgramData\MySQL\MySQL Installer for Windows\Product Cache\mysql-workbench-community-8.0.46-winx64.msi | 7 安装源缓存 |
| 238 MB | C:\Program Files (x86)\Common Files\VMware\InstallerCache\{C2E57BCF-B487-459D-A805-64CE6A806791}.msi | 7 安装源缓存 |
| 227 MB | C:\Users\Admin\AppData\Local\@zcodedesktop-updater\installer.exe | 4 更新残留(可删) |
| 227 MB | C:\Users\Admin\AppData\Local\@zcodedesktop-updater\pending\ZCode-3.18.2-win-x64.exe | 4 更新残留(可删) |
| 180 MB | C:\Users\Admin\AppData\Roaming\Xmind\Electron v3\vana\auto-updater\Xmind-for-Windows-x64bit-26.03.04126-202604280756.exe | 4 更新残留(可删) |
| 166 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvdxdlkernels.dll | 7 安装源缓存 |
| 166 MB | C:\Users\Admin\AppData\Local\antigravity-updater\installer.exe | 4 更新残留(可删) |
| 147 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvdxdlkernels.so | 7 安装源缓存 |
| 130 MB | C:\ProgramData\Package Cache\{8CC73C13-5C84-44CE-92B1-4706E72045D4}v44.11.32122\dotnet-sdk-internal-11.0.100-rtm.26529.118-win-x64.msi | 7 安装源缓存 |
| 127 MB | C:\Users\Admin\AppData\Local\motrix-turbo-updater\installer.exe | 4 更新残留(可删) |
| 127 MB | C:\Users\Admin\AppData\Local\motrix-updater\pending\Motrix-Setup-2.4.1.exe | 4 更新残留(可删) |
| 124 MB | C:\ProgramData\MySQL\MySQL Installer for Windows\Product Cache\mysql-8.0.45-winx64.msi | 7 安装源缓存 |
| 122 MB | C:\ProgramData\MySQL\MySQL Installer for Windows\Product Cache\mysql-shell-8.0.45-windows-x86-64bit.msi | 7 安装源缓存 |
| 120 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvidia-gpucomp.so | 7 安装源缓存 |
| 111 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvdxgml.dll | 7 安装源缓存 |
| 110 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvgpucomp64.dll | 7 安装源缓存 |
| 102 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvidia-tileiras.so | 7 安装源缓存 |
| 100 MB | C:\Users\Admin\AppData\Local\Temp\DiagOutputDir\RdClientAutoTrace\RdClientAutoTrace-WppAutoTrace-20261120-081424-666-30592.etl | 3 临时文件(可删) |
| 98 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvlddmkm.sys | 7 安装源缓存 |
| 89 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvgpucomp32.dll | 7 安装源缓存 |
| 88 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvwgf2umx.dll | 7 安装源缓存 |
| 81 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvtileiras64.dll | 7 安装源缓存 |
| 81 MB | C:\ProgramData\Package Cache\{D108F8C6-2E33-53DE-E6B5-7ECAD00CB834}v10.1.26100.9457\Installers\WPTx64 (DesktopEditions)-x64_en-us.msi | 7 安装源缓存 |
| 81 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTx64 (DesktopEditions)-x64_en-us.msi | 3 临时文件(可删) |
| 81 MB | C:\ProgramData\Package Cache\{42872F01-2E82-DFE4-553B-195AD47AFEA7}v10.1.26100.9457\Installers\WPTx64 (DesktopEditions)-x86_en-us.msi | 7 安装源缓存 |
| 81 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTx64 (DesktopEditions)-x86_en-us.msi | 3 临时文件(可删) |
| 77 MB | C:\ProgramData\Package Cache\{D108F8C6-2E33-53DE-E6B5-7ECAD00CB834}v10.1.26100.9457\Installers\WPTarm64 (DesktopEditions)-arm64_en-us.msi | 7 安装源缓存 |
| 77 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTarm64 (DesktopEditions)-arm64_en-us.msi | 3 临时文件(可删) |
| 77 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvoptix.dll | 7 安装源缓存 |
| 74 MB | C:\ProgramData\Package Cache\{D108F8C6-2E33-53DE-E6B5-7ECAD00CB834}v10.1.26100.9457\Installers\WPTx86 (DesktopEditions)-x86_en-us.msi | 7 安装源缓存 |
| 74 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTx86 (DesktopEditions)-x86_en-us.msi | 3 临时文件(可删) |
| 71 MB | C:\Users\Admin\AppData\Local\Google\Chrome\User Data\extensions_crx_cache\c45bf2effe91a739708e5ab84fad6de08815b749602bf36d29e4847c7c2db672 | 7 安装源缓存 |
| 71 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvcubins.bin | 7 安装源缓存 |
| 65 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvvm64.dll | 7 安装源缓存 |
| 63 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvtileiras32.dll | 7 安装源缓存 |
| 63 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvoptix.bin | 7 安装源缓存 |
| 60 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvwgf2um.dll | 7 安装源缓存 |
| 58 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvvm32.dll | 7 安装源缓存 |
| 57 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvwgf2umx.so | 7 安装源缓存 |
| 54 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\ucodes_ga10x.bin | 7 安装源缓存 |
| 52 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_10.0.26100.33CB91E8D8190C6A58CA\Installers\78fa3c824c2c48bd4a49ab5969adaaf7.cab | 3 临时文件(可删) |
| 52 MB | C:\ProgramData\Package Cache\{ECC668B0-7BAD-63A1-2F07-9BFB2422285E}v10.1.26100.9457\Installers\78fa3c824c2c48bd4a49ab5969adaaf7.cab | 7 安装源缓存 |
| 52 MB | C:\ProgramData\Package Cache\{7D4D186C-70F0-6990-1792-DAA557B1E010}v10.1.26100.7705\Installers\78fa3c824c2c48bd4a49ab5969adaaf7.cab | 7 安装源缓存 |
| 51 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvidia-ptxjitcompiler.so.1 | 7 安装源缓存 |

**小计：52 个文件，7.92 GB**

### 4.2 虚拟机 / 模拟器镜像（需你确认是否还在用）

| 大小 | 文件 | 最后修改 |
|---|---|---|
| 4096 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\ram.img |  |
| 2579 MB | C:\Users\Admin\AppData\Local\Android\Sdk\system-images\android-37.0\google_apis_playstore\x86_64\system.img |  |
| 1836 MB | C:\Users\Admin\AppData\Local\wsl\{ee8edde2-ca7c-487f-b6d9-bd13b2504f9d}\ext4.vhdx |  |
| 809 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\userdata.img.qcow2 |  |
| 723 MB | C:\Program Files\WSL\system.vhd |  |
| 512 MB | C:\Users\Admin\.android\avd\Medium_Phone.avd\sdcard.img |  |
| 226 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\ram.bin |  |
| 97 MB | C:\Program Files\WSL\tools\artifacts.vhd |  |
| 69 MB | C:\Users\Admin\AppData\Local\Android\Sdk\system-images\android-37.0\google_apis_playstore\x86_64\vendor.img |  |
| 66 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\cache.img |  |

**小计：10 个文件，10.76 GB**

### 4.3 包管理器缓存（清了会重新下载）

| 大小 | 文件 |
|---|---|
| 282 MB | C:\Users\Admin\AppData\Local\pnpm\store\v11\files\c6\c5e591fcddfcd2adbcf270f3c8f5e686939fe84d38066aeabb5d90f5b75dba48eb120b565a529b74ead8fdd9dfde38e5876e263e638cbdadb2914a01b74284-exec |
| 209 MB | C:\Users\Admin\AppData\Local\pnpm\store\v11\files\e2\bc263c0344cd60c668c51da78a201d96de0cfa50400049289a28a5aa94d04191e7ddd955f0d67f5a2631f675801459b8015b0664fa9535e07824848e83ecc2-exec |
| 178 MB | C:\Users\Admin\AppData\Local\npm-cache\_cacache\content-v2\sha512\9c\2f\8c70553cc5134bf6d937221c5c29d85cc8e125c05fc784f3be833490098ef28e1dd777349a8d7f8c6167075151d64476a37f09f7fd68096092b6c12f975a |
| 178 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sandbox_runtime\.cache\node\npm-cache\_cacache\content-v2\sha512\9c\2f\8c70553cc5134bf6d937221c5c29d85cc8e125c05fc784f3be833490098ef28e1dd777349a8d7f8c6167075151d64476a37f09f7fd68096092b6c12f975a |
| 164 MB | C:\Users\Admin\AppData\Local\npm-cache\_cacache\content-v2\sha512\00\6b\a1d8898e61b76c282abc2748da6a6beab8275d07d1c2ef4bbe224f0e610dbcc6418f1fec45e28100afc18a642813d666eea03975aa29c8fc05c4af02f2bb |
| 164 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sandbox_runtime\.cache\node\npm-cache\_cacache\content-v2\sha512\00\6b\a1d8898e61b76c282abc2748da6a6beab8275d07d1c2ef4bbe224f0e610dbcc6418f1fec45e28100afc18a642813d666eea03975aa29c8fc05c4af02f2bb |
| 69 MB | C:\Users\Admin\AppData\Local\pnpm\store\v11\files\5a\9fca0acc72596c282f7a37d347e098c2548360be19789d86b2298629525f70e40921a25809e8d9333b6257d8f1671365ace4344446d1d1bf064bc5b3381dee-exec |

**小计：7 个文件，1.22 GB**

### 4.4 系统级三项（收益最大）

| 项目 | 当前 | 处理后 | 可回收 | 做法 |
|---|---|---|---|---|
| pagefile.sys | 37.50 GB | 8 GB 固定 | **约 29 GB** | 设初始/最大为 8192MB |
| hiberfil.sys | 12.77 GB | 0 | **12.77 GB** | powercfg /h off（代价：开机会慢几秒） |
| WinSxS 组件 | 11.68 GB | 约 10 GB | 1-2 GB | DISM StartComponentCleanup |

## 五、全部大文件清单（大于 50MB，共 430 个，107.01 GB）

| # | 大小 | 路径 | 分类 | 修改时间 |
|---|---|---|---|---|
| 1 | 37499 MB | C:\pagefile.sys | 0 系统虚拟内存 |  |
| 2 | 12773 MB | C:\hiberfil.sys | 0 系统虚拟内存 |  |
| 3 | 4096 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\ram.img | 5 虚拟机镜像 |  |
| 4 | 2579 MB | C:\Users\Admin\AppData\Local\Android\Sdk\system-images\android-37.0\google_apis_playstore\x86_64\system.img | 5 虚拟机镜像 |  |
| 5 | 1836 MB | C:\Users\Admin\AppData\Local\wsl\{ee8edde2-ca7c-487f-b6d9-bd13b2504f9d}\ext4.vhdx | 5 虚拟机镜像 |  |
| 6 | 809 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\userdata.img.qcow2 | 5 虚拟机镜像 |  |
| 7 | 805 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\c02494b5bfcef52002b91df4d1d2cea6\621.24-notebook-win10-win11-64bit-international-nsd-dch-whql-g.exe | 7 安装源缓存 |  |
| 8 | 723 MB | C:\Program Files\WSL\system.vhd | 5 虚拟机镜像 |  |
| 9 | 556 MB | C:\Windows\Installer\6571ea.msi | 1 系统安装缓存(勿删) |  |
| 10 | 512 MB | C:\Users\Admin\.android\avd\Medium_Phone.avd\sdcard.img | 5 虚拟机镜像 |  |
| 11 | 504 MB | C:\Program Files (x86)\Google\GoogleUpdater\crx_cache\53ac72b4c35bc89e79ff3c7d3674077fc18e3174ba6cc4fd705388371202c3b8 | 4 更新残留(可删) |  |
| 12 | 488 MB | C:\Users\Admin\AppData\Local\@genieworkbuddy-desktop-updater\installer.exe | 4 更新残留(可删) |  |
| 13 | 447 MB | C:\Users\Admin\AppData\Local\Temp\trae-cn-user-x64\TraeSetup-stable-2.3.103559.exe | 3 临时文件(可删) |  |
| 14 | 410 MB | C:\Program Files\Autodesk\AdODIS\odis-cache\self-update\AdODIS-installer.exe | 8 应用程序 |  |
| 15 | 410 MB | C:\Users\Admin\AppData\Local\Temp\odis_download_dest\7CD87A4A-3177-3C72-901C-8FE72FD87EFD\pkg.odis.tar | 3 临时文件(可删) |  |
| 16 | 388 MB | C:\Windows\Installer\361aea6.msi | 1 系统安装缓存(勿删) |  |
| 17 | 384 MB | C:\Windows\Installer\1810a4.msi | 1 系统安装缓存(勿删) |  |
| 18 | 352 MB | C:\Users\Admin\AppData\Local\OpenAI\Codex\bin\f71a721e0e6193a9\codex.exe | 8 应用程序 |  |
| 19 | 351 MB | C:\Windows\Installer\b57f67.msi | 1 系统安装缓存(勿删) |  |
| 20 | 348 MB | C:\Windows\Installer\30cfb29.msi | 1 系统安装缓存(勿删) |  |
| 21 | 342 MB | C:\Program Files (x86)\Microsoft\Edge\Application\157.0.4341.60\msedge.dll | 8 应用程序 |  |
| 22 | 342 MB | C:\Program Files (x86)\Microsoft\EdgeCore\157.0.4341.60\msedge.dll | 8 应用程序 |  |
| 23 | 342 MB | C:\Program Files (x86)\Microsoft\EdgeCore\Optimized\msedge.dll | 8 应用程序 |  |
| 24 | 342 MB | C:\Program Files (x86)\Microsoft\EdgeWebView\Application\157.0.4341.60\msedge.dll | 8 应用程序 |  |
| 25 | 342 MB | C:\Program Files (x86)\Microsoft\EdgeWebView\Application\157.0.4341.46\msedge.dll | 8 应用程序 |  |
| 26 | 342 MB | C:\Program Files (x86)\Microsoft\EdgeCore\157.0.4341.46\msedge.dll | 8 应用程序 |  |
| 27 | 333 MB | C:\ProgramData\Autodesk\ApplicationPlugins\VRay3dsMax2026\bin\prgskymodeldata.dat | 8 应用程序 |  |
| 28 | 324 MB | C:\ProgramData\GamePPPublic\PCBenchmark\scene.pak | 8 应用程序 |  |
| 29 | 308 MB | C:\Windows\Installer\669eb70.msi | 1 系统安装缓存(勿删) |  |
| 30 | 296 MB | C:\Program Files\Google\Chrome\Application\157.0.8103.79\chrome.dll | 8 应用程序 |  |
| 31 | 294 MB | C:\Users\Admin\AppData\Roaming\com.qoder.app.stable\main.sqlite | 8 应用程序 |  |
| 32 | 292 MB | C:\Autodesk\WI\409881466108127603\pkg.asc.tar.xz | 8 应用程序 |  |
| 33 | 286 MB | C:\Users\Admin\AppData\Local\@deepseek-aidsh-desktop-updater\pending\deepseek-harness-0.2.2-rc.5-win-x64.exe | 4 更新残留(可删) |  |
| 34 | 286 MB | C:\Users\Admin\AppData\Local\@deepseek-aidsh-desktop-updater\installer.exe | 4 更新残留(可删) |  |
| 35 | 282 MB | C:\Users\Admin\AppData\Local\pnpm\store\v11\files\c6\c5e591fcddfcd2adbcf270f3c8f5e686939fe84d38066aeabb5d90f5b75dba48eb120b565a529b74ead8fdd9dfde38e5876e263e638cbdadb2914a01b74284-exec | 6 包管理器缓存 |  |
| 36 | 276 MB | C:\Users\Admin\AppData\Local\Temp\vscode-stable-user-x64\CodeSetup-stable-8a14f0cc1b08d531eb83255ea3764ae22aa932b5.exe | 3 临时文件(可删) |  |
| 37 | 272 MB | C:\Users\Admin\AppData\Local\Packages\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\AC\INetCache\M1D9KN1U\PowerToysUserSetup-0.100.2-x64[1].exe | 8 应用程序 |  |
| 38 | 250 MB | C:\ProgramData\MySQL\MySQL Installer for Windows\Product Cache\mysql-workbench-community-8.0.46-winx64.msi | 7 安装源缓存 |  |
| 39 | 248 MB | C:\Users\Admin\AppData\Roaming\Tencent\xwechat\xplugin\plugins\RadiumWMPF\26514\extracted\runtime\flue.dll | 8 应用程序 |  |
| 40 | 238 MB | C:\Program Files (x86)\Common Files\VMware\InstallerCache\{C2E57BCF-B487-459D-A805-64CE6A806791}.msi | 7 安装源缓存 |  |
| 41 | 238 MB | C:\Windows\Installer\32f3e6.msi | 1 系统安装缓存(勿删) |  |
| 42 | 229 MB | C:\Users\Admin\AppData\Local\Figma\app-126.10.13\Figma.exe | 8 应用程序 |  |
| 43 | 227 MB | C:\Users\Admin\AppData\Roaming\Tencent\xwechat\xplugin\plugins\RadiumWMPF\26134\extracted\runtime\flue.dll | 8 应用程序 |  |
| 44 | 227 MB | C:\Users\Admin\AppData\Local\@zcodedesktop-updater\installer.exe | 4 更新残留(可删) |  |
| 45 | 227 MB | C:\Users\Admin\AppData\Local\@zcodedesktop-updater\pending\ZCode-3.18.2-win-x64.exe | 4 更新残留(可删) |  |
| 46 | 226 MB | C:\Users\Admin\AppData\Local\Programs\Microsoft VS Code\Code.exe | 8 应用程序 |  |
| 47 | 226 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\ram.bin | 5 虚拟机镜像 |  |
| 48 | 221 MB | C:\Users\Admin\AppData\Local\Programs\@opencode-aidesktop\OpenCode.exe | 8 应用程序 |  |
| 49 | 219 MB | C:\Users\Admin\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.0.2-full_build\bin\ffplay.exe | 8 应用程序 |  |
| 50 | 218 MB | C:\WEPE\WEPE64.WIM | 8 应用程序 |  |
| 51 | 217 MB | C:\Users\Admin\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.0.2-full_build\bin\ffmpeg.exe | 8 应用程序 |  |
| 52 | 217 MB | C:\Users\Admin\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.0.2-full_build\bin\ffprobe.exe | 8 应用程序 |  |
| 53 | 213 MB | C:\Program Files\NVIDIA Corporation\NVIDIA App\CEF\libcef.dll | 8 应用程序 |  |
| 54 | 212 MB | C:\Users\Admin\AppData\Local\Figma\app-126.8.16\Figma.exe | 8 应用程序 |  |
| 55 | 209 MB | C:\Users\Admin\AppData\Local\Postman\packages\Postman-x64-12.37.3-full.nupkg | 8 应用程序 |  |
| 56 | 209 MB | C:\Users\Admin\AppData\Local\pnpm\store\v11\files\e2\bc263c0344cd60c668c51da78a201d96de0cfa50400049289a28a5aa94d04191e7ddd955f0d67f5a2631f675801459b8015b0664fa9535e07824848e83ecc2-exec | 6 包管理器缓存 |  |
| 57 | 204 MB | C:\Program Files\Autodesk\AdODIS\odis-cache\self-update\Setup\ui-launcher\AdskAccessUIHost.exe | 8 应用程序 |  |
| 58 | 204 MB | C:\Program Files\Autodesk\AdODIS\V1\Setup\ui-launcher\AdskAccessUIHost.exe | 8 应用程序 |  |
| 59 | 202 MB | C:\Program Files\Autodesk\Genuine Service\libcef.dll | 8 应用程序 |  |
| 60 | 201 MB | C:\Users\Admin\AppData\Local\Postman\app-12.37.3\Postman.exe | 8 应用程序 |  |
| 61 | 201 MB | C:\Users\Admin\AppData\Local\Postman\app-12.37.2\Postman.exe | 8 应用程序 |  |
| 62 | 199 MB | C:\ProgramData\Blackmagic Design\DaVinci Resolve\Support\plugins\6bb96c0ef4e92cdca639ce1478a60ceb.bin | 8 应用程序 |  |
| 63 | 189 MB | C:\Users\Admin\AppData\Local\pip\cache\http-v2\9\7\8\a\d\978ad535caaeb5cde92e675dc39237392f0dc93ee091c6edb3d3ac5a.body | 8 应用程序 |  |
| 64 | 189 MB | C:\Users\Admin\AppData\Local\Huawei\DevEcoStudio26.0\caches\appanalyzer\pythonconfig\cache\package_current\torch-2.2.2-cp312-cp312-win_amd64.whl | 8 应用程序 |  |
| 65 | 188 MB | C:\Users\Admin\AppData\Local\puccinialin\puccinialin\Cache\rustup\toolchains\stable-x86_64-pc-windows-msvc\bin\rustc_driver-e41b336de1bfe42c.dll | 8 应用程序 |  |
| 66 | 186 MB | C:\Users\Admin\AppData\Local\Programs\Xmind\resources\app.asar | 8 应用程序 |  |
| 67 | 183 MB | C:\Program Files\Common Files\Adobe\Adobe Desktop Common\CEF\libcef.dll | 8 应用程序 |  |
| 68 | 182 MB | C:\Windows\Installer\342f8.msi | 1 系统安装缓存(勿删) |  |
| 69 | 180 MB | C:\Users\Admin\AppData\Roaming\Xmind\Electron v3\vana\auto-updater\Xmind-for-Windows-x64bit-26.03.04126-202604280756.exe | 4 更新残留(可删) |  |
| 70 | 178 MB | C:\Users\Admin\AppData\Local\npm-cache\_cacache\content-v2\sha512\9c\2f\8c70553cc5134bf6d937221c5c29d85cc8e125c05fc784f3be833490098ef28e1dd777349a8d7f8c6167075151d64476a37f09f7fd68096092b6c12f975a | 6 包管理器缓存 |  |
| 71 | 178 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sandbox_runtime\.cache\node\npm-cache\_cacache\content-v2\sha512\9c\2f\8c70553cc5134bf6d937221c5c29d85cc8e125c05fc784f3be833490098ef28e1dd777349a8d7f8c6167075151d64476a37f09f7fd68096092b6c12f975a | 6 包管理器缓存 |  |
| 72 | 178 MB | C:\Users\Admin\AppData\Roaming\Tencent\QQLive\WxMiniGameX64\2.1.2.26_V50229\runtime\WeChatAppEx.exe | 8 应用程序 |  |
| 73 | 178 MB | C:\Program Files\ATK HUB\ATK HUB.exe | 8 应用程序 |  |
| 74 | 171 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\BDF51B2F-B955-4656-A3A1-AC21D050C229\MediaIntelligence\module\ONNX\v18\audioclip_p16_text.mlem | 8 应用程序 |  |
| 75 | 170 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\BDF51B2F-B955-4656-A3A1-AC21D050C229\MediaIntelligence\module\ONNX\v17\A1T-B16BV-FP16.mlem | 8 应用程序 |  |
| 76 | 169 MB | C:\Users\Admin\AppData\Local\Microsoft\Edge\User Data\ProvenanceData\2025.10.7.5\vti-b-p32-visual.quant.ort | 8 应用程序 |  |
| 77 | 166 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvdxdlkernels.dll | 7 安装源缓存 |  |
| 78 | 166 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvdxdlkernels.dll | 2 Windows 组件 |  |
| 79 | 166 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvdxdlkernels.dll | 2 Windows 组件 |  |
| 80 | 166 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvdxdlkernels.dll | 2 Windows 组件 |  |
| 81 | 166 MB | C:\Users\Admin\AppData\Local\antigravity-updater\installer.exe | 4 更新残留(可删) |  |
| 82 | 165 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\BDF51B2F-B955-4656-A3A1-AC21D050C229\MediaIntelligence\module\ONNX\v17\A1V-B16BV-FP16.mlem | 8 应用程序 |  |
| 83 | 164 MB | C:\Users\Admin\AppData\Local\npm-cache\_cacache\content-v2\sha512\00\6b\a1d8898e61b76c282abc2748da6a6beab8275d07d1c2ef4bbe224f0e610dbcc6418f1fec45e28100afc18a642813d666eea03975aa29c8fc05c4af02f2bb | 6 包管理器缓存 |  |
| 84 | 164 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sandbox_runtime\.cache\node\npm-cache\_cacache\content-v2\sha512\00\6b\a1d8898e61b76c282abc2748da6a6beab8275d07d1c2ef4bbe224f0e610dbcc6418f1fec45e28100afc18a642813d666eea03975aa29c8fc05c4af02f2bb | 6 包管理器缓存 |  |
| 85 | 158 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_2026.1113.1.log | 8 应用程序 |  |
| 86 | 154 MB | C:\Program Files\dotnet\packs\Microsoft.Android.Ref.35\35.0.78\ref\net9.0\Mono.Android.xml | 8 应用程序 |  |
| 87 | 150 MB | C:\Users\Admin\AppData\Local\Programs\Xmind\Xmind.exe | 8 应用程序 |  |
| 88 | 147 MB | C:\Windows\System32\lxss\lib\libnvdxdlkernels.so | 2 Windows 组件 |  |
| 89 | 147 MB | C:\Users\Admin\AppData\Local\Figma\packages\Figma-126.10.13-full.nupkg | 8 应用程序 |  |
| 90 | 147 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\libnvdxdlkernels.so | 2 Windows 组件 |  |
| 91 | 147 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvdxdlkernels.so | 7 安装源缓存 |  |
| 92 | 147 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\libnvdxdlkernels.so | 2 Windows 组件 |  |
| 93 | 147 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\libnvdxdlkernels.so | 2 Windows 组件 |  |
| 94 | 147 MB | C:\Users\Admin\AppData\Local\Programs\Microsoft VS Code\8a14f0cc1b\resources\app\node_modules.asar.unpacked\@github\copilot-sdk-win32-x64\prebuilds\win32-x64\runtime.node | 8 应用程序 |  |
| 95 | 146 MB | C:\Windows\Installer\278d59d.msi | 1 系统安装缓存(勿删) |  |
| 96 | 145 MB | C:\Autodesk\WI\15774538139301305903\pkg.ags.tar.xz | 8 应用程序 |  |
| 97 | 142 MB | C:\Users\Admin\AppData\Local\WV2RTFixed\WV2RTFixed_cf7cfde56620b4d965cf1490b0c422f6.cache | 8 应用程序 |  |
| 98 | 142 MB | C:\Windows\System32\catroot2\{F750E6C3-38EE-11D1-85E5-00C04FC295EE}\catdb | 2 Windows 组件 |  |
| 99 | 138 MB | C:\Program Files\Eclipse Adoptium\jdk-25.0.5.8-hotspot\lib\modules | 8 应用程序 |  |
| 100 | 138 MB | C:\ProgramData\Blackmagic Design\DaVinci Resolve\Support\plugins\7cf5a5256dbf385b565e80db327065d6.bin | 8 应用程序 |  |
| 101 | 138 MB | C:\Users\Admin\AppData\Local\Programs\@opencode-aidesktop\resources\app.asar | 8 应用程序 |  |
| 102 | 137 MB | C:\Program Files\Chaos\V-Ray\3ds Max 2026\lib\alembic_s.lib | 8 应用程序 |  |
| 103 | 130 MB | C:\ProgramData\Package Cache\{8CC73C13-5C84-44CE-92B1-4706E72045D4}v44.11.32122\dotnet-sdk-internal-11.0.100-rtm.26529.118-win-x64.msi | 7 安装源缓存 |  |
| 104 | 130 MB | C:\Windows\Installer\136689f.msi | 1 系统安装缓存(勿删) |  |
| 105 | 129 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_2026.1120.0.log | 8 应用程序 |  |
| 106 | 129 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_2026.1115.0.log | 8 应用程序 |  |
| 107 | 128 MB | C:\Users\Admin\AppData\Roaming\Code\CachedExtensionVSIXs\redhat.java-1.58.0-win32-x64 | 8 应用程序 |  |
| 108 | 128 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_frontend_2026.1120.0.log | 8 应用程序 |  |
| 109 | 128 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_frontend_2026.1119.0.log | 8 应用程序 |  |
| 110 | 128 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_frontend_2026.1115.0.log | 8 应用程序 |  |
| 111 | 128 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_frontend_2026.1115.1.log | 8 应用程序 |  |
| 112 | 128 MB | C:\Windows\WinSxS\amd64_windows-defender-am-sigs_31bf3856ad364e35_10.0.28000.1_none_89f6b862ba562a90\MpAsBase.vdm | 1 系统组件(勿删) |  |
| 113 | 127 MB | C:\Windows\Installer\30ba31.msi | 1 系统安装缓存(勿删) |  |
| 114 | 127 MB | C:\Users\Admin\AppData\Local\motrix-turbo-updater\installer.exe | 4 更新残留(可删) |  |
| 115 | 127 MB | C:\Users\Admin\AppData\Local\motrix-updater\pending\Motrix-Setup-2.4.1.exe | 4 更新残留(可删) |  |
| 116 | 124 MB | C:\Users\Admin\AppData\Local\Postman\app-12.37.3\resources\app.asar | 8 应用程序 |  |
| 117 | 124 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sandbox_runtime\downloads\fa694f517e5995233c80a9a8db5212c2 | 8 应用程序 |  |
| 118 | 124 MB | C:\ProgramData\Autodesk\ApplicationPlugins\MAXtoA_2026\bin\ai.dll | 8 应用程序 |  |
| 119 | 124 MB | C:\Users\Admin\AppData\Local\Postman\app-12.37.2\resources\app.asar | 8 应用程序 |  |
| 120 | 124 MB | C:\Users\Admin\AppData\Local\CapCut\User Data\Cache\ressdk_db\7813408640267359588\rp.db | 8 应用程序 |  |
| 121 | 124 MB | C:\ProgramData\MySQL\MySQL Installer for Windows\Product Cache\mysql-8.0.45-winx64.msi | 7 安装源缓存 |  |
| 122 | 124 MB | C:\Windows\Installer\6571f2.msi | 1 系统安装缓存(勿删) |  |
| 123 | 124 MB | C:\ProgramData\Blackmagic Design\DaVinci Resolve\Support\plugins\9c3d35ff8376370ad287aaebe7767dc6.bin | 8 应用程序 |  |
| 124 | 122 MB | C:\Program Files (x86)\Android\openjdk\jdk-17.0.14\lib\modules | 8 应用程序 |  |
| 125 | 122 MB | C:\ProgramData\MySQL\MySQL Installer for Windows\Product Cache\mysql-shell-8.0.45-windows-x86-64bit.msi | 7 安装源缓存 |  |
| 126 | 122 MB | C:\Program Files\Common Files\Autodesk Shared\Components\2026\1.8.0\atf_ifc_producer.dll | 8 应用程序 |  |
| 127 | 122 MB | C:\Program Files\Common Files\Autodesk Shared\Components\2026\1.8.0\atf_ifc_producer-i.dll | 8 应用程序 |  |
| 128 | 120 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\libnvidia-gpucomp.so | 2 Windows 组件 |  |
| 129 | 120 MB | C:\Windows\LastGood.Tmp\system32\lxss\lib\libnvidia-gpucomp.so | 2 Windows 组件 |  |
| 130 | 120 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvidia-gpucomp.so | 7 安装源缓存 |  |
| 131 | 120 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\libnvidia-gpucomp.so | 2 Windows 组件 |  |
| 132 | 120 MB | C:\Windows\System32\lxss\lib\libnvidia-gpucomp.so | 2 Windows 组件 |  |
| 133 | 120 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdxc64.so | 2 Windows 组件 |  |
| 134 | 120 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdxc64.so | 2 Windows 组件 |  |
| 135 | 120 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\amdxc64.so | 2 Windows 组件 |  |
| 136 | 120 MB | C:\Windows\System32\amdxc64.so | 2 Windows 组件 |  |
| 137 | 120 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\amdxc64.so | 2 Windows 组件 |  |
| 138 | 120 MB | C:\ProgramData\Mozilla-1de4eec8-1241-4177-a864-e594e8d1fb38\updates\36E241D23554966B\updates\downloading\BIT6229.tmp | 8 应用程序 |  |
| 139 | 120 MB | C:\Program Files (x86)\Blackmagic Design\DaVinci Control Panels\Setup Utility\Qt6WebEngineCore.dll | 8 应用程序 |  |
| 140 | 119 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_frontend_2026.1119.1.log | 8 应用程序 |  |
| 141 | 118 MB | C:\Windows\Installer\30b96b.msi | 1 系统安装缓存(勿删) |  |
| 142 | 117 MB | C:\Program Files\Common Files\Autodesk Shared\Components\2026\1.8.0\atf_ifc_consumer-i.dll | 8 应用程序 |  |
| 143 | 117 MB | C:\Program Files\Common Files\Autodesk Shared\Components\2026\1.8.0\atf_ifc_consumer.dll | 8 应用程序 |  |
| 144 | 116 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\lib64\qt\lib\Qt6WebEngineCoreAndroidEmu.dll | 8 应用程序 |  |
| 145 | 115 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\gecko_cache\f27e9d719abe85bee2e0e7362cd12035\desktop2_web_resource\7710204066151825417 | 8 应用程序 |  |
| 146 | 115 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvlddmkm.sys | 2 Windows 组件 |  |
| 147 | 112 MB | C:\Windows\Installer\631889.msi | 1 系统安装缓存(勿删) |  |
| 148 | 112 MB | C:\Users\Admin\AppData\Local\cloud-code\cloudcode_cli\cloudcode_cli\ba7a39f0\cloudcode_cli.exe | 8 应用程序 |  |
| 149 | 111 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvdxgml.dll | 2 Windows 组件 |  |
| 150 | 111 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvdxgml.dll | 2 Windows 组件 |  |
| 151 | 111 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvdxgml.dll | 7 安装源缓存 |  |
| 152 | 111 MB | C:\Windows\Installer\12e7ed0.msi | 1 系统安装缓存(勿删) |  |
| 153 | 110 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvgpucomp64.dll | 7 安装源缓存 |  |
| 154 | 110 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvgpucomp64.dll | 2 Windows 组件 |  |
| 155 | 110 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvgpucomp64.dll | 2 Windows 组件 |  |
| 156 | 109 MB | C:\Windows\System32\DriverStore\FileRepository\amdocl.inf_amd64_9b2851b49eb3a271\amd_comgr_2.dll | 2 Windows 组件 |  |
| 157 | 108 MB | C:\Users\Admin\AppData\Local\puccinialin\puccinialin\Cache\rustup\toolchains\stable-x86_64-pc-windows-msvc\lib\rustlib\x86_64-pc-windows-msvc\bin\rust-lld.exe | 8 应用程序 |  |
| 158 | 108 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\hot_fix\2.37.12\desktop2_web_resource\1.0.10.654\biz\hot_update_biz.pak | 8 应用程序 |  |
| 159 | 108 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\gecko_cache\f27e9d719abe85bee2e0e7362cd12035\desktop2_web_resource\7710204066151825417_unzip\cn\biz\hot_update_biz.pak | 8 应用程序 |  |
| 160 | 107 MB | C:\Windows\Installer\631892.msi | 1 系统安装缓存(勿删) |  |
| 161 | 106 MB | C:\ProgramData\Blackmagic Design\DaVinci Resolve\Support\plugins\4345f30da85fd3adc63bdc7cbf965f2d.bin | 8 应用程序 |  |
| 162 | 102 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvidia-tileiras.so | 7 安装源缓存 |  |
| 163 | 102 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\libnvidia-tileiras.so | 2 Windows 组件 |  |
| 164 | 102 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\libnvidia-tileiras.so | 2 Windows 组件 |  |
| 165 | 102 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\libnvidia-gpucomp.so | 2 Windows 组件 |  |
| 166 | 102 MB | C:\Users\Admin\AppData\Roaming\Code\CachedExtensionVSIXs\ms-vscode.cpptools-1.35.6-win32-x64 | 8 应用程序 |  |
| 167 | 102 MB | C:\Program Files\Microsoft Office\root\Office16\ADDINS\Microsoft Power Query for Excel Integrated\bin\Microsoft.Mashup.Client.UI.dll | 8 应用程序 |  |
| 168 | 100 MB | C:\Windows\System32\DriverStore\FileRepository\amdocl.inf_amd64_9b2851b49eb3a271\amd_comgr.dll | 2 Windows 组件 |  |
| 169 | 100 MB | C:\Users\Admin\AppData\Local\Temp\DiagOutputDir\RdClientAutoTrace\RdClientAutoTrace-WppAutoTrace-20261120-081424-666-30592.etl | 3 临时文件(可删) |  |
| 170 | 99 MB | C:\Program Files (x86)\GamePP\GamePP.exe | 8 应用程序 |  |
| 171 | 99 MB | C:\Program Files\Google\Drive File Stream\134.0.1.0\GoogleDriveFS.exe | 8 应用程序 |  |
| 172 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\amdvlk64.dll | 2 Windows 组件 |  |
| 173 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\amdvlk64.dll | 2 Windows 组件 |  |
| 174 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\amdkmdag.sys | 2 Windows 组件 |  |
| 175 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdvlk64.dll | 2 Windows 组件 |  |
| 176 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdkmdag.sys | 2 Windows 组件 |  |
| 177 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdvlk64.dll | 2 Windows 组件 |  |
| 178 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdkmdag.sys | 2 Windows 组件 |  |
| 179 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\amdkmdag.sys | 2 Windows 组件 |  |
| 180 | 98 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvlddmkm.sys | 7 安装源缓存 |  |
| 181 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvlddmkm.sys | 2 Windows 组件 |  |
| 182 | 98 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvlddmkm.sys | 2 Windows 组件 |  |
| 183 | 97 MB | C:\Program Files\WSL\tools\artifacts.vhd | 5 虚拟机镜像 |  |
| 184 | 97 MB | C:\Windows\Installer\23e0d13.msi | 1 系统安装缓存(勿删) |  |
| 185 | 95 MB | C:\Windows\WinSxS\amd64_microsoft-windows-s..boot-firmwareupdate_31bf3856ad364e35_10.0.28000.3501_none_def44042f601bbcc\BucketConfidenceData.cab | 1 系统组件(勿删) |  |
| 186 | 95 MB | C:\Windows\System32\SecureBootUpdates\BucketConfidenceData.cab | 2 Windows 组件 |  |
| 187 | 95 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvgpucomp64.dll | 2 Windows 组件 |  |
| 188 | 94 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\libnvidia-tileiras.so | 2 Windows 组件 |  |
| 189 | 94 MB | C:\Users\Admin\AppData\Local\JetBrains\Daemon\bundles\current\jetbrainsd\bin\jetbrainsd.exe | 8 应用程序 |  |
| 190 | 92 MB | C:\Windows\System32\DriverStore\FileRepository\amdocl.inf_amd64_9b2851b49eb3a271\amd_comgr32.dll | 2 Windows 组件 |  |
| 191 | 92 MB | C:\Users\Admin\AppData\Local\Google\Chrome\User Data\Default\Cache\Cache_Data\data_3 | 8 应用程序 |  |
| 192 | 91 MB | C:\Users\Admin\AppData\Local\Programs\Microsoft VS Code\8a14f0cc1b\resources\app\extensions\copilot\node_modules\@github\copilot\sdk\prebuilds\win32-x64\runtime.node | 8 应用程序 |  |
| 193 | 90 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_2026.1114.0.log | 8 应用程序 |  |
| 194 | 90 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\269D396B-30D3-44E5-96A4-9D4D2E74D7BF\ObjectMask\module\ONNX\v11\domolite_ppyoloe__fp32.mlem | 8 应用程序 |  |
| 195 | 89 MB | C:\Users\Admin\AppData\Local\OpenAI\Codex\runtimes\cua_node\db1cc9e06a6c48d6\bin\node.exe | 8 应用程序 |  |
| 196 | 89 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvcubins.bin | 2 Windows 组件 |  |
| 197 | 89 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvgpucomp32.dll | 7 安装源缓存 |  |
| 198 | 89 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvgpucomp32.dll | 2 Windows 组件 |  |
| 199 | 89 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvgpucomp32.dll | 2 Windows 组件 |  |
| 200 | 88 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvwgf2umx.dll | 2 Windows 组件 |  |
| 201 | 88 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvwgf2umx.dll | 2 Windows 组件 |  |
| 202 | 88 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvwgf2umx.dll | 7 安装源缓存 |  |
| 203 | 87 MB | C:\Windows\Installer\f6d4ce.msi | 1 系统安装缓存(勿删) |  |
| 204 | 86 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvwgf2umx.dll | 2 Windows 组件 |  |
| 205 | 86 MB | C:\Users\Admin\AppData\Roaming\IQIYI Video\LStyle\QyUpdate\IQIYIsetup_update_202610141441.exe | 8 应用程序 |  |
| 206 | 86 MB | C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\ucrt\arm64\libucrtd.lib | 8 应用程序 |  |
| 207 | 86 MB | C:\Users\Admin\AppData\Local\Huawei\DevEcoStudio26.0\caches\appanalyzer\ux-model\resnet18_best_new.onnx | 8 应用程序 |  |
| 208 | 86 MB | C:\Windows\System32\OneDriveSetup.exe | 2 Windows 组件 |  |
| 209 | 86 MB | C:\Windows\WinSxS\amd64_microsoft-windows-onedrive-setup_31bf3856ad364e35_10.0.28000.1_none_f2b23b82c4c5369a\OneDriveSetup.exe | 1 系统组件(勿删) |  |
| 210 | 86 MB | C:\Windows\WinSxS\amd64_microsoft-windows-onedrive-setup_31bf3856ad364e35_10.0.28000.2179_none_4f9fea041669b01a\OneDriveSetup.exe | 1 系统组件(勿删) |  |
| 211 | 84 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdvlk32.dll | 2 Windows 组件 |  |
| 212 | 84 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\amdvlk32.dll | 2 Windows 组件 |  |
| 213 | 84 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdvlk32.dll | 2 Windows 组件 |  |
| 214 | 84 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\amdvlk32.dll | 2 Windows 组件 |  |
| 215 | 84 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-x64.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 216 | 83 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-arm.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 217 | 83 MB | C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\ucrt\arm64\libucrt.lib | 8 应用程序 |  |
| 218 | 83 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sandbox_runtime\bases\fa694f517e5995233c80a9a8db5212c2\node\node.exe | 8 应用程序 |  |
| 219 | 83 MB | C:\Program Files\LaoYing\RyzenTuner\LaoYing.RyzenTuner.exe | 8 应用程序 |  |
| 220 | 82 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdxcffx64.dll | 2 Windows 组件 |  |
| 221 | 82 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-arm64.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 222 | 82 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdxcffx64.dll | 2 Windows 组件 |  |
| 223 | 82 MB | C:\Program Files\Microsoft Office\root\vfs\ProgramFilesCommonX64\Microsoft Shared\OFFICE16\DataModelv16\msmdlocal_xl.dll | 8 应用程序 |  |
| 224 | 81 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvtileiras64.dll | 7 安装源缓存 |  |
| 225 | 81 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvtileiras64.dll | 2 Windows 组件 |  |
| 226 | 81 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvtileiras64.dll | 2 Windows 组件 |  |
| 227 | 81 MB | C:\Program Files\Adobe\Adobe Creative Cloud Experience\libs\node.exe | 8 应用程序 |  |
| 228 | 81 MB | C:\ProgramData\Package Cache\{D108F8C6-2E33-53DE-E6B5-7ECAD00CB834}v10.1.26100.9457\Installers\WPTx64 (DesktopEditions)-x64_en-us.msi | 7 安装源缓存 |  |
| 229 | 81 MB | C:\Windows\Installer\ba9527.msi | 1 系统安装缓存(勿删) |  |
| 230 | 81 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTx64 (DesktopEditions)-x64_en-us.msi | 3 临时文件(可删) |  |
| 231 | 81 MB | C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit\Redistributables\WPTx64 (DesktopEditions)-x64_en-us.msi | 8 应用程序 |  |
| 232 | 81 MB | C:\ProgramData\Package Cache\{42872F01-2E82-DFE4-553B-195AD47AFEA7}v10.1.26100.9457\Installers\WPTx64 (DesktopEditions)-x86_en-us.msi | 7 安装源缓存 |  |
| 233 | 81 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTx64 (DesktopEditions)-x86_en-us.msi | 3 临时文件(可删) |  |
| 234 | 81 MB | C:\Program Files\Microsoft Office\root\vfs\ProgramFilesX64\Microsoft Analysis Services\AS OLEDB\140\msmdlocal.dll | 8 应用程序 |  |
| 235 | 81 MB | C:\Program Files (x86)\Visual Studio\Shared\RemotedSimulator\VisualStudio.Remoted.Simulator.Server.zip | 8 应用程序 |  |
| 236 | 81 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-x86.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 237 | 80 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\gsp_ga10x.bin | 2 Windows 组件 |  |
| 238 | 80 MB | C:\ProgramData\Blackmagic Design\DaVinci Resolve\Support\plugins\f41780b4b857c4868ff387f7bc3f36fe.bin | 8 应用程序 |  |
| 239 | 80 MB | C:\Program Files\ATK HUB\resources\app.asar | 8 应用程序 |  |
| 240 | 79 MB | C:\Users\Admin\AppData\Roaming\Code\CachedExtensionVSIXs\vmware.vscode-spring-boot-2.4.1 | 8 应用程序 |  |
| 241 | 79 MB | C:\Program Files\Microsoft Office\root\vfs\ProgramFilesCommonX64\Microsoft Shared\OFFICE16\MSORES.DLL | 8 应用程序 |  |
| 242 | 79 MB | C:\Program Files\Microsoft Office\root\vfs\ProgramFilesCommonX86\Microsoft Shared\OFFICE16\MSORES.DLL | 8 应用程序 |  |
| 243 | 79 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\amdxc64.dll | 2 Windows 组件 |  |
| 244 | 79 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdxc64.dll | 2 Windows 组件 |  |
| 245 | 79 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdxc64.dll | 2 Windows 组件 |  |
| 246 | 79 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\amdxc64.dll | 2 Windows 组件 |  |
| 247 | 78 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_2026.1119.0.log | 8 应用程序 |  |
| 248 | 77 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-x64.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\chk\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 249 | 77 MB | C:\ProgramData\Package Cache\{D108F8C6-2E33-53DE-E6B5-7ECAD00CB834}v10.1.26100.9457\Installers\WPTarm64 (DesktopEditions)-arm64_en-us.msi | 7 安装源缓存 |  |
| 250 | 77 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTarm64 (DesktopEditions)-arm64_en-us.msi | 3 临时文件(可删) |  |
| 251 | 77 MB | C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit\Redistributables\WPTarm64 (DesktopEditions)-arm64_en-us.msi | 8 应用程序 |  |
| 252 | 77 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvoptix.dll | 2 Windows 组件 |  |
| 253 | 77 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvoptix.dll | 7 安装源缓存 |  |
| 254 | 77 MB | C:\Users\Admin\AppData\Local\Huawei\DevEcoStudio26.0\caches\appanalyzer\ux-model\truncation_detect.onnx | 8 应用程序 |  |
| 255 | 77 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvoptix.dll | 2 Windows 组件 |  |
| 256 | 77 MB | C:\Users\Admin\AppData\Local\OpenAI\Codex\bin\f71a721e0e6193a9\codex-code-mode-host.exe | 8 应用程序 |  |
| 257 | 77 MB | C:\Program Files\Microsoft Office\root\Office16\EXCEL.EXE | 8 应用程序 |  |
| 258 | 76 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvgpucomp32.dll | 2 Windows 组件 |  |
| 259 | 76 MB | C:\ProgramData\NVIDIA\NGX\models\dlssd\versions\20318081\files\160_E658700.bin | 8 应用程序 |  |
| 260 | 76 MB | C:\ProgramData\NVIDIA\NGX\models\dlssd\versions\20318480\files\160_E658700.bin | 8 应用程序 |  |
| 261 | 76 MB | C:\ProgramData\NVIDIA\NGX\models\dlssd\versions\20318464\files\160_E658700.bin | 8 应用程序 |  |
| 262 | 76 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_2026.1115.1.log | 8 应用程序 |  |
| 263 | 75 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-arm.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\chk\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 264 | 75 MB | C:\Program Files\Chaos\Cosmos\cbservice.exe | 8 应用程序 |  |
| 265 | 74 MB | C:\Program Files\LaoYing\RyzenTuner\.LaoYing.RyzenTuner.exe.backup.47a26f46c0c7478aaf07c6c774902567.tmp | 8 应用程序 |  |
| 266 | 74 MB | C:\ProgramData\Package Cache\{D108F8C6-2E33-53DE-E6B5-7ECAD00CB834}v10.1.26100.9457\Installers\WPTx86 (DesktopEditions)-x86_en-us.msi | 7 安装源缓存 |  |
| 267 | 74 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_WindowsPerformanceToolkit.C143BD4BEF4B87FAEBEB\Installers\WPTx86 (DesktopEditions)-x86_en-us.msi | 3 临时文件(可删) |  |
| 268 | 74 MB | C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit\Redistributables\WPTx86 (DesktopEditions)-x86_en-us.msi | 8 应用程序 |  |
| 269 | 73 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-x86.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\chk\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 270 | 73 MB | C:\ProgramData\Autodesk\ApplicationPlugins\MAXtoA_2026\plugins\usd_proc.dll | 8 应用程序 |  |
| 271 | 72 MB | C:\Users\Admin\AppData\Local\Everything\Everything.ZHOUMO.Admin.db | 8 应用程序 |  |
| 272 | 72 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvtileiras64.dll | 2 Windows 组件 |  |
| 273 | 71 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\269D396B-30D3-44E5-96A4-9D4D2E74D7BF\ObjectMask\module\ONNX\v17\fastmask3_mask_decoder_mem3_512.mlem | 8 应用程序 |  |
| 274 | 71 MB | C:\Users\Admin\AppData\Local\Google\Chrome\User Data\extensions_crx_cache\c45bf2effe91a739708e5ab84fad6de08815b749602bf36d29e4847c7c2db672 | 7 安装源缓存 |  |
| 275 | 71 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\runtime.win10-arm64.microsoft.net.native.sharedlibrary\2.2.8-rel-31116-00\tools\SharedLibrary\chk\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 276 | 71 MB | C:\ProgramData\NVIDIA\NGX\models\dlss\versions\20318480\files\160_E658700.bin | 8 应用程序 |  |
| 277 | 71 MB | C:\ProgramData\NVIDIA\NGX\models\dlss\versions\20318464\files\160_E658700.bin | 8 应用程序 |  |
| 278 | 71 MB | C:\ProgramData\NVIDIA\NGX\models\dlss\versions\20318081\files\160_E658700.bin | 8 应用程序 |  |
| 279 | 71 MB | C:\ProgramData\NVIDIA\NGX\models\dlss\versions\20317696\files\160_E658700.bin | 8 应用程序 |  |
| 280 | 71 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvcubins.bin | 2 Windows 组件 |  |
| 281 | 71 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvcubins.bin | 2 Windows 组件 |  |
| 282 | 71 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvcubins.bin | 7 安装源缓存 |  |
| 283 | 70 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\amdxc32.dll | 2 Windows 组件 |  |
| 284 | 70 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\amdxc32.dll | 2 Windows 组件 |  |
| 285 | 70 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdxc32.dll | 2 Windows 组件 |  |
| 286 | 70 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdxc32.dll | 2 Windows 组件 |  |
| 287 | 70 MB | C:\Program Files\Common Files\Autodesk Shared\Components\2026\1.8.0\atf_sdtk_util-i.dll | 8 应用程序 |  |
| 288 | 70 MB | C:\Program Files\Common Files\Autodesk Shared\Components\2026\1.8.0\atf_sdtk_util.dll | 8 应用程序 |  |
| 289 | 69 MB | C:\Users\Admin\AppData\Local\pnpm\store\v11\files\5a\9fca0acc72596c282f7a37d347e098c2548360be19789d86b2298629525f70e40921a25809e8d9333b6257d8f1671365ace4344446d1d1bf064bc5b3381dee-exec | 6 包管理器缓存 |  |
| 290 | 69 MB | C:\Users\Admin\AppData\Local\Android\Sdk\system-images\android-37.0\google_apis_playstore\x86_64\vendor.img | 5 虚拟机镜像 |  |
| 291 | 69 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_2026.1113.2.log | 8 应用程序 |  |
| 292 | 69 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\sdk_storage\log\saman_frontend_2026.1114.2.log | 8 应用程序 |  |
| 293 | 69 MB | C:\Users\Admin\AppData\Local\PowerToys\WinUI3Apps\CmdPal\Microsoft.CmdPal.UI_0.13.13096.0_x64.msix | 8 应用程序 |  |
| 294 | 69 MB | C:\Users\Admin\AppData\Local\Microsoft\vscode-cpptools\ipch\cca65cf5b03fc071\C.ipch | 8 应用程序 |  |
| 295 | 69 MB | C:\Users\Admin\AppData\Local\Microsoft\vscode-cpptools\ipch\d8771a86089502db\C.ipch | 8 应用程序 |  |
| 296 | 69 MB | C:\Users\Admin\AppData\Roaming\bilibili\resource\22670a5615f0e432.asar | 8 应用程序 |  |
| 297 | 68 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\amdvlk_nexus.cab | 2 Windows 组件 |  |
| 298 | 68 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\amdvlk_nexus.cab | 2 Windows 组件 |  |
| 299 | 68 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\amdvlk_nexus.cab | 2 Windows 组件 |  |
| 300 | 68 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\amdvlk_nexus.cab | 2 Windows 组件 |  |
| 301 | 68 MB | C:\Program Files\Common Files\Autodesk Shared\Components\2026\1.8.0\pskernel.dll | 8 应用程序 |  |
| 302 | 67 MB | C:\Windows\System32\DriverStore\FileRepository\amdocl.inf_amd64_9b2851b49eb3a271\amdhsail64.dll | 2 Windows 组件 |  |
| 303 | 66 MB | C:\ProgramData\Blackmagic Design\DaVinci Resolve\Support\plugins\4479d03dac447ed0b77f5f7029581e6d.bin | 8 应用程序 |  |
| 304 | 66 MB | C:\Users\Admin\AppData\Local\PowerToys\PowerToys.ZoomIt.exe | 8 应用程序 |  |
| 305 | 66 MB | C:\Users\Admin\AppData\Local\Huawei\Emulator\deployed\MateBook Pro\cache.img | 5 虚拟机镜像 |  |
| 306 | 66 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvd3dum.dll | 2 Windows 组件 |  |
| 307 | 66 MB | C:\Users\Admin\AppData\Local\JetBrains\PyCharm2026.3\full-line\models\baa3b306-cd6c-3e90-9dc3-a8d38bd594ed\flcc.model | 8 应用程序 |  |
| 308 | 66 MB | C:\Users\Admin\AppData\Local\JetBrains\IntelliJIdea2026.3\full-line\models\0905e9b0-0606-368a-b34d-122e77024c3a\flcc.model | 8 应用程序 |  |
| 309 | 65 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvvm64.dll | 2 Windows 组件 |  |
| 310 | 65 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvvm64.dll | 2 Windows 组件 |  |
| 311 | 65 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvvm64.dll | 7 安装源缓存 |  |
| 312 | 65 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvvm64.dll | 2 Windows 组件 |  |
| 313 | 65 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-aarch64.exe | 8 应用程序 |  |
| 314 | 65 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-armel.exe | 8 应用程序 |  |
| 315 | 64 MB | C:\Windows\WinSxS\amd64_windows-defender-am-sigs_31bf3856ad364e35_10.0.28000.1_none_89f6b862ba562a90\MpAvBase.vdm | 1 系统组件(勿删) |  |
| 316 | 64 MB | C:\Users\Admin\AppData\Local\Google\AndroidStudio2026.2.2\caches\content.dat | 8 应用程序 |  |
| 317 | 64 MB | C:\Program Files\qemu\share\edk2-arm-vars.fd | 8 应用程序 |  |
| 318 | 64 MB | C:\Program Files\qemu\share\edk2-arm-code.fd | 8 应用程序 |  |
| 319 | 64 MB | C:\Users\Admin\AppData\Local\Huawei\DevEcoStudio26.0\caches\content.dat | 8 应用程序 |  |
| 320 | 64 MB | C:\Users\Admin\AppData\Local\JetBrains\IntelliJIdea2026.3\caches\records.dat | 8 应用程序 |  |
| 321 | 64 MB | C:\Users\Admin\AppData\Local\Google\AndroidStudio2026.2.2\caches\records.dat | 8 应用程序 |  |
| 322 | 64 MB | C:\Users\Admin\AppData\Local\Google\AndroidStudio2026.2.2\index\write-ahead-log.wal | 8 应用程序 |  |
| 323 | 64 MB | C:\Users\Admin\AppData\Local\JetBrains\IntelliJIdea2026.3\index\write-ahead-log.wal | 8 应用程序 |  |
| 324 | 64 MB | C:\Users\Admin\AppData\Local\JetBrains\IntelliJIdea2026.3\caches\content.dat | 8 应用程序 |  |
| 325 | 64 MB | C:\Users\Admin\AppData\Local\Huawei\DevEcoStudio26.0\caches\records.dat | 8 应用程序 |  |
| 326 | 64 MB | C:\Users\Admin\AppData\Local\JetBrains\PyCharm2026.3\index\write-ahead-log.wal | 8 应用程序 |  |
| 327 | 64 MB | C:\Program Files\qemu\share\edk2-aarch64-code.fd | 8 应用程序 |  |
| 328 | 64 MB | C:\Users\Admin\AppData\Local\JetBrains\PyCharm2026.3\caches\content.dat | 8 应用程序 |  |
| 329 | 64 MB | C:\Users\Admin\AppData\Local\JetBrains\PyCharm2026.3\caches\records.dat | 8 应用程序 |  |
| 330 | 64 MB | C:\Program Files\Cloudflare\Cloudflare WARP\warp-svc.exe | 8 应用程序 |  |
| 331 | 64 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-x86_64.exe | 8 应用程序 |  |
| 332 | 64 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-i386.exe | 8 应用程序 |  |
| 333 | 64 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\BDF51B2F-B955-4656-A3A1-AC21D050C229\MediaIntelligence\module\ONNX\v18\audioclip_p16_audio.mlem | 8 应用程序 |  |
| 334 | 63 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvtileiras32.dll | 2 Windows 组件 |  |
| 335 | 63 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvtileiras32.dll | 2 Windows 组件 |  |
| 336 | 63 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvtileiras32.dll | 7 安装源缓存 |  |
| 337 | 63 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\269D396B-30D3-44E5-96A4-9D4D2E74D7BF\ObjectMask\module\ONNX\v17\fastmask3_mask_encoder_mem3_512.mlem | 8 应用程序 |  |
| 338 | 63 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvoptix.bin | 7 安装源缓存 |  |
| 339 | 63 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvoptix.bin | 2 Windows 组件 |  |
| 340 | 63 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvoptix.bin | 2 Windows 组件 |  |
| 341 | 63 MB | C:\ProgramData\GamePPPublic\PCBenchmark\data\video.mp4 | 8 应用程序 |  |
| 342 | 62 MB | C:\Users\Admin\AppData\Local\Autodesk\Identity Services\Log\IdServices.log | 8 应用程序 |  |
| 343 | 61 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\atio6axx.dll | 2 Windows 组件 |  |
| 344 | 61 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\atio6axx.dll | 2 Windows 组件 |  |
| 345 | 61 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\atio6axx.dll | 2 Windows 组件 |  |
| 346 | 61 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\atio6axx.dll | 2 Windows 组件 |  |
| 347 | 61 MB | C:\Users\Admin\AppData\Local\puccinialin\puccinialin\Cache\rustup\toolchains\stable-x86_64-pc-windows-msvc\lib\rustlib\x86_64-pc-windows-msvc\lib\libcore-cf5ef8f9edb2b6bd.rmeta | 8 应用程序 |  |
| 348 | 60 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvwgf2um.dll | 7 安装源缓存 |  |
| 349 | 60 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvwgf2um.dll | 2 Windows 组件 |  |
| 350 | 60 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvwgf2um.dll | 2 Windows 组件 |  |
| 351 | 60 MB | C:\Program Files\Android\jdk\jdk-8.0.302.8-hotspot\jdk8u302-b08\jre\lib\rt.jar | 8 应用程序 |  |
| 352 | 60 MB | C:\Windows\Installer\f6d48f.msi | 1 系统安装缓存(勿删) |  |
| 353 | 60 MB | C:\Program Files (x86)\GamePP\OrtBench\models\dla34_Opset18.onnx | 8 应用程序 |  |
| 354 | 60 MB | C:\Program Files\Microsoft Office\root\vfs\ProgramFilesX86\Microsoft Analysis Services\AS OLEDB\140\msmdlocal.dll | 8 应用程序 |  |
| 355 | 60 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\73A9F96D-60D1-469A-91A9-5188FB8FDEC4\EnhanceSpeech-CCD\module\ONNX\v17\enhancespeech_flatten_48k_output_ccd.mlem | 8 应用程序 |  |
| 356 | 60 MB | C:\Windows\Installer\f6d498.msi | 1 系统安装缓存(勿删) |  |
| 357 | 60 MB | C:\Program Files\Common Files\Adobe\Premiere Pro\26.0\269D396B-30D3-44E5-96A4-9D4D2E74D7BF\ObjectMask\module\ONNX\v11\domolite_imp__fp16__EFv1l3_1_6AMP_4l_160_220k.mlem | 8 应用程序 |  |
| 358 | 58 MB | C:\Users\Admin\AppData\Local\Programs\Microsoft VS Code\8a14f0cc1b\resources\app\node_modules.asar | 8 应用程序 |  |
| 359 | 58 MB | C:\ProgramData\Autodesk\ApplicationPlugins\VRay3dsMax2026\bin\nvtt30106.dll | 8 应用程序 |  |
| 360 | 58 MB | C:\ProgramData\Autodesk\ApplicationPlugins\VRay3dsMax2026\plugins\nvtt30106.dll | 8 应用程序 |  |
| 361 | 58 MB | C:\Program Files\AMD\AMDInstallManager\AMDInstallManager.exe | 8 应用程序 |  |
| 362 | 58 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\nvvm32.dll | 2 Windows 组件 |  |
| 363 | 58 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\nvvm32.dll | 2 Windows 组件 |  |
| 364 | 58 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\nvvm32.dll | 7 安装源缓存 |  |
| 365 | 58 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvwgf2um.dll | 2 Windows 组件 |  |
| 366 | 58 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvvm32.dll | 2 Windows 组件 |  |
| 367 | 58 MB | C:\Program Files\Microsoft Office\root\Office16\WWLIB.DLL | 8 应用程序 |  |
| 368 | 57 MB | C:\Windows\Installer\10914563.msi | 1 系统安装缓存(勿删) |  |
| 369 | 57 MB | C:\Program Files\ATK HUB\resources\main\app.asar | 8 应用程序 |  |
| 370 | 57 MB | C:\ProgramData\NVIDIA\NGX\models\dlssd\versions\20317696\files\160_E658700.bin | 8 应用程序 |  |
| 371 | 57 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\libnvwgf2umx.so | 2 Windows 组件 |  |
| 372 | 57 MB | C:\Windows\System32\lxss\lib\libnvwgf2umx.so | 2 Windows 组件 |  |
| 373 | 57 MB | C:\Windows\LastGood.Tmp\system32\lxss\lib\libnvwgf2umx.so | 2 Windows 组件 |  |
| 374 | 57 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvwgf2umx.so | 7 安装源缓存 |  |
| 375 | 57 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvtileiras32.dll | 2 Windows 组件 |  |
| 376 | 57 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\libnvwgf2umx.so | 2 Windows 组件 |  |
| 377 | 56 MB | C:\Program Files\NVIDIA Corporation\NVIDIA App\NvDLISR\nvngx_dlisr.dll | 8 应用程序 |  |
| 378 | 56 MB | C:\Windows\System32\catroot2.bak\{F750E6C3-38EE-11D1-85E5-00C04FC295EE}\catdb | 2 Windows 组件 |  |
| 379 | 56 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-aarch64-headless.exe | 8 应用程序 |  |
| 380 | 56 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-armel-headless.exe | 8 应用程序 |  |
| 381 | 55 MB | C:\ProgramData\Autodesk\ApplicationPlugins\VRay3dsMax2026\bin\rt_cuda.dll | 8 应用程序 |  |
| 382 | 55 MB | C:\Users\Admin\AppData\Roaming\.minecraft\runtime\java-runtime-beta\lib\modules | 8 应用程序 |  |
| 383 | 55 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\libnvwgf2umx.so | 2 Windows 组件 |  |
| 384 | 55 MB | C:\Windows\System32\DriverStore\FileRepository\amdocl.inf_amd64_9b2851b49eb3a271\amdhsail32.dll | 2 Windows 组件 |  |
| 385 | 55 MB | C:\Users\Admin\AppData\Local\Microsoft\vscode-cpptools\c095edd93d1c9d17cb9b60aa9ba88cfa\.BROWSE.VC.DB | 8 应用程序 |  |
| 386 | 55 MB | C:\Program Files\Microsoft Office\root\vfs\ProgramFilesCommonX64\Microsoft Shared\OFFICE16\DataModel\msmdlocal_xl.dll | 8 应用程序 |  |
| 387 | 55 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-x86_64-headless.exe | 8 应用程序 |  |
| 388 | 54 MB | C:\Users\Admin\AppData\Local\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-i386-headless.exe | 8 应用程序 |  |
| 389 | 54 MB | C:\ProgramData\Autodesk\ApplicationPlugins\VRay3dsMax2026\plugins\libvraymdl.dll | 8 应用程序 |  |
| 390 | 54 MB | C:\ProgramData\Autodesk\ApplicationPlugins\VRay3dsMax2026\bin\libvraymdl.dll | 8 应用程序 |  |
| 391 | 54 MB | C:\Users\Admin\AppData\Local\Microsoft\vscode-cpptools\c0dd73bde8e4f96bb2f1cd9d7401e41b\.BROWSE.VC.DB | 8 应用程序 |  |
| 392 | 54 MB | C:\Users\Admin\AppData\Local\Microsoft\vscode-cpptools\889017ff93af6f077b8404626a9b8e0b\.BROWSE.VC.DB | 8 应用程序 |  |
| 393 | 54 MB | C:\Users\Admin\AppData\Local\OpenAI\Codex\runtimes\cua_node\db1cc9e06a6c48d6\bin\node_modules\@oai\sky\bin\windows\swift\x64\codex-computer-use-swift.exe | 8 应用程序 |  |
| 394 | 54 MB | C:\Users\Admin\AppData\Local\OpenAI\Codex\runtimes\cua_node\db1cc9e06a6c48d6\bin\node_modules\@oai\cua\bin\windows\swift\x64\codex-computer-use-swift.exe | 8 应用程序 |  |
| 395 | 54 MB | C:\Program Files\Microsoft Office\root\Office16\ADDINS\Microsoft Power Query for Excel Integrated\bin\Microsoft.Mashup.Client.Excel.Themes.dll | 8 应用程序 |  |
| 396 | 54 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\ucodes_ga10x.bin | 2 Windows 组件 |  |
| 397 | 54 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\ucodes_ga10x.bin | 7 安装源缓存 |  |
| 398 | 54 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\ucodes_ga10x.bin | 2 Windows 组件 |  |
| 399 | 53 MB | C:\Windows\Installer\26c92d.msi | 1 系统安装缓存(勿删) |  |
| 400 | 53 MB | C:\Windows\Installer\26c923.msi | 1 系统安装缓存(勿删) |  |
| 401 | 53 MB | C:\Program Files (x86)\Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.NET.Native.Framework.1.3\1.3\x64\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 402 | 53 MB | C:\Program Files (x86)\Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.NET.Native.Framework.1.3\1.3\arm\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 403 | 53 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\microsoft.net.native.sharedlibrary-arm\1.7.3\tools\SharedLibrary\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 404 | 53 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\microsoft.net.native.sharedlibrary-x64\1.7.3\tools\SharedLibrary\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 405 | 52 MB | C:\Users\Admin\AppData\Local\Temp\wfcaaczb\Win11SDK_10.0.26100.33CB91E8D8190C6A58CA\Installers\78fa3c824c2c48bd4a49ab5969adaaf7.cab | 3 临时文件(可删) |  |
| 406 | 52 MB | C:\ProgramData\Package Cache\{ECC668B0-7BAD-63A1-2F07-9BFB2422285E}v10.1.26100.9457\Installers\78fa3c824c2c48bd4a49ab5969adaaf7.cab | 7 安装源缓存 |  |
| 407 | 52 MB | C:\Windows\System32\DriverStore\FileRepository\u0203729.inf_amd64_86040bffb9b18b66\B026432\atioglxx.dll | 2 Windows 组件 |  |
| 408 | 52 MB | C:\Windows\System32\DriverStore\FileRepository\u0205305.inf_amd64_0a0a37c758a0b24b\B026653\atioglxx.dll | 2 Windows 组件 |  |
| 409 | 52 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_aff16755f3f0a857\nvrtum64.dll | 2 Windows 组件 |  |
| 410 | 52 MB | C:\Windows\System32\DriverStore\FileRepository\u0205498.inf_amd64_30135000ec443c23\B026715\atioglxx.dll | 2 Windows 组件 |  |
| 411 | 52 MB | C:\ProgramData\Package Cache\{7D4D186C-70F0-6990-1792-DAA557B1E010}v10.1.26100.7705\Installers\78fa3c824c2c48bd4a49ab5969adaaf7.cab | 7 安装源缓存 |  |
| 412 | 52 MB | C:\Windows\System32\DriverStore\FileRepository\u0204589.inf_amd64_e4a7e688e3162479\B026531\atioglxx.dll | 2 Windows 组件 |  |
| 413 | 52 MB | C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqld.exe | 8 应用程序 |  |
| 414 | 52 MB | C:\Program Files\Microsoft Office\root\Office16\excelcnv.exe | 8 应用程序 |  |
| 415 | 52 MB | C:\Program Files\dotnet\packs\Microsoft.iOS.Ref.net9.0_26.0\26.0.9752\ref\net9.0\Microsoft.iOS.xml | 8 应用程序 |  |
| 416 | 52 MB | C:\Program Files (x86)\Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.NET.Native.Framework.1.3\1.3\x86\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 417 | 51 MB | C:\Windows\SystemApps\MicrosoftWindows.Client.FileExp_cw5n1h2txyewy\OSClient.NET.dll | 2 Windows 组件 |  |
| 418 | 51 MB | C:\Windows\WinSxS\amd64_userexperience-aot_31bf3856ad364e35_10.0.28000.3501_none_cc359b0db592f5a7\OSClient.NET.dll | 1 系统组件(勿删) |  |
| 419 | 51 MB | C:\Windows\SystemApps\MicrosoftWindows.Client.Core_cw5n1h2txyewy\OSClient.NET.dll | 2 Windows 组件 |  |
| 420 | 51 MB | C:\Windows\SystemApps\Shared\AOT\OSClient.NET.dll | 2 Windows 组件 |  |
| 421 | 51 MB | C:\Windows\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\OSClient.NET.dll | 2 Windows 组件 |  |
| 422 | 51 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\Default\sandbox_envs_dir\.prepared_packages\1\dlcs\0-ab486258a10b0fa719a12a0e08151728\lark-cli.exe | 8 应用程序 |  |
| 423 | 51 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfi.inf_amd64_37f842ed1c0b9b30\libnvidia-ptxjitcompiler.so.1 | 2 Windows 组件 |  |
| 424 | 51 MB | C:\Windows\System32\DriverStore\FileRepository\nvtfsi.inf_amd64_256471fdd09ac11c\libnvidia-ptxjitcompiler.so.1 | 2 Windows 组件 |  |
| 425 | 51 MB | C:\Users\Admin\AppData\Local\Doubao\User Data\Default\sandbox_envs_dir\envs\9168759a-23c1-4cf8-a9d7-da6b8eb5043b\override_dlcs\lark-cli.exe | 8 应用程序 |  |
| 426 | 51 MB | C:\Program Files\Chaos\Cosmos\tools\vray-win.7z | 8 应用程序 |  |
| 427 | 51 MB | C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts\crd\post-processing\c02494b5bfcef52002b91df4d1d2cea6\Display.Driver\libnvidia-ptxjitcompiler.so.1 | 7 安装源缓存 |  |
| 428 | 50 MB | C:\Program Files (x86)\Microsoft SDKs\UWPNuGetPackages\microsoft.net.native.sharedlibrary-x86\1.7.3\tools\SharedLibrary\ret\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 429 | 50 MB | C:\Program Files (x86)\Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.NET.Native.Framework.1.3\1.3\arm\chk\Native\SharedLibrary.pdb | 8 应用程序 |  |
| 430 | 50 MB | C:\Program Files\Eclipse Adoptium\jdk-25.0.5.8-hotspot\lib\src.zip | 8 应用程序 |  |

## 六、目录级明细（大于 100MB，共 118 个）

| 大小 | 文件数 | 路径 |
|---|---|---|
| 18.38 GB | 24189 | C:\Windows\System32 |
| 11.68 GB | 104250 | C:\Windows\WinSxS |
| 6.48 GB | 12018 | C:\Users\Admin\AppData\Local\Huawei |
| 6.39 GB | 988 | C:\Windows\Installer |
| 5.63 GB | 19605 | C:\Program Files\dotnet |
| 5.55 GB | 22529 | C:\Program Files\Common Files |
| 5.4 GB | 21855 | C:\Program Files (x86)\Microsoft SDKs |
| 4.72 GB | 4452 | C:\Program Files (x86)\Microsoft |
| 4.67 GB | 11530 | C:\Program Files\Microsoft Office |
| 4.16 GB | 28413 | C:\Users\Admin\AppData\Local\Android |
| 4.03 GB | 820 | C:\ProgramData\NVIDIA Corporation |
| 3.9 GB | 23173 | C:\Users\Admin\AppData\Local\Doubao |
| 3.71 GB | 13438 | C:\ProgramData\Autodesk |
| 3.32 GB | 832 | C:\Program Files\Autodesk |
| 2.98 GB | 6304 | C:\Users\Admin\AppData\Local\Temp |
| 2.9 GB | 6423 | C:\Users\Admin\AppData\Roaming\Tencent |
| 2.61 GB | 16815 | C:\Users\Admin\AppData\Local\Google |
| 2.13 GB | 9989 | C:\Program Files (x86)\Windows Kits |
| 2.12 GB | 8466 | C:\Users\Admin\AppData\Local\Programs |
| 1.79 GB | 2 | C:\Users\Admin\AppData\Local\wsl |
| 1.78 GB | 570 | C:\ProgramData\Package Cache |
| 1.72 GB | 9635 | C:\Users\Admin\AppData\Local\Microsoft |
| 1.37 GB | 50351 | C:\Users\Admin\AppData\Local\pnpm |
| 1.36 GB | 7760 | C:\Windows\SystemApps |
| 1.28 GB | 7151 | C:\Users\Admin\AppData\Local\Postman |
| 1.27 GB | 5458 | C:\Windows\SysWOW64 |
| 1.17 GB | 3385 | C:\Program Files\qemu |
| 1.14 GB | 646 | C:\Program Files\WSL |
| 1.12 GB | 527 | C:\ProgramData\Blackmagic Design |
| 1.11 GB | 65 | C:\Users\Admin\AppData\Roaming\IDM |
| 1.07 GB | 2036 | C:\Users\Admin\AppData\Roaming\Code |
| 0.99 GB | 3042 | C:\Users\Admin\AppData\Local\PowerToys |
| 0.99 GB | 1370 | C:\Program Files\Chaos |
| 0.98 GB | 4041 | C:\Users\Admin\AppData\Local\JetBrains |
| 0.96 GB | 24748 | C:\Users\Admin\AppData\Local\CapCut |
| 0.94 GB | 895 | C:\Program Files\Google |
| 0.89 GB | 3127 | C:\Users\Admin\AppData\Local\AzureFunctionsTools |
| 0.87 GB | 3439 | C:\Program Files (x86)\Common Files |
| 0.85 GB | 152 | C:\ProgramData\NVIDIA |
| 0.84 GB | 170 | C:\Users\Admin\AppData\Local\Figma |
| 0.83 GB | 4685 | C:\Users\Admin\AppData\Roaming\com.qoder.app.stable |
| 0.78 GB | 4445 | C:\Program Files (x86)\Microsoft Visual Studio |
| 0.77 GB | 22901 | C:\Program Files (x86)\Android |
| 0.74 GB | 2466 | C:\Users\Admin\AppData\Local\OpenAI |
| 0.72 GB | 2409 | C:\Users\Admin\AppData\Local\Packages |
| 0.71 GB | 1066 | C:\Program Files\NVIDIA Corporation |
| 0.65 GB | 3362 | C:\Program Files (x86)\dotnet |
| 0.61 GB | 2554 | C:\Windows\Microsoft.NET |
| 0.6 GB | 540 | C:\Program Files (x86)\Blackmagic Design |
| 0.59 GB | 170 | C:\Users\Admin\AppData\Local\puccinialin |
| 0.58 GB | 421 | C:\Windows\Fonts |
| 0.56 GB | 5 | C:\Users\Admin\AppData\Local\@deepseek-aidsh-desktop-updater |
| 0.56 GB | 26 | C:\ProgramData\MySQL |
| 0.54 GB | 285 | C:\Program Files\MySQL |
| 0.53 GB | 530 | C:\Windows\assembly |
| 0.52 GB | 14 | C:\Program Files (x86)\Google |
| 0.51 GB | 6527 | C:\Users\Admin\AppData\Roaming\QQEX |
| 0.49 GB | 297 | C:\Program Files\ATK HUB |
| 0.49 GB | 1081 | C:\Users\Admin\AppData\Roaming\BaiduNetdisk |
| 0.48 GB | 2626 | C:\Program Files (x86)\Reference Assemblies |
| 0.48 GB | 1 | C:\Users\Admin\AppData\Local\@genieworkbuddy-desktop-updater |
| 0.44 GB | 2782 | C:\Users\Admin\AppData\Roaming\com.qodercn.app.stable |
| 0.44 GB | 5 | C:\Users\Admin\AppData\Local\@zcodedesktop-updater |
| 0.43 GB | 25 | C:\ProgramData\GamePPPublic |
| 0.42 GB | 5359 | C:\Users\Admin\AppData\Roaming\zen |
| 0.42 GB | 711 | C:\Program Files\Tencent |
| 0.41 GB | 249 | C:\Users\Admin\AppData\Local\pip |
| 0.4 GB | 620 | C:\Users\Admin\AppData\Local\npm-cache |
| 0.36 GB | 44 | C:\Windows\LastGood.Tmp |
| 0.36 GB | 1082 | C:\Users\Admin\AppData\Roaming\JetBrains |
| 0.36 GB | 618 | C:\Users\Admin\AppData\Roaming\aDrive |
| 0.35 GB | 1337 | C:\Users\Admin\AppData\Roaming\Postman |
| 0.35 GB | 32 | C:\Program Files (x86)\GamePP |
| 0.34 GB | 306 | C:\Users\Admin\AppData\Roaming\obsidian |
| 0.32 GB | 2016 | C:\Users\Admin\AppData\Roaming\Trae CN |
| 0.29 GB | 1870 | C:\Users\Admin\AppData\Roaming\QQ |
| 0.28 GB | 431 | C:\Program Files\Eclipse Adoptium |
| 0.27 GB | 2244 | C:\Users\Admin\AppData\Local\Autodesk |
| 0.27 GB | 910 | C:\Users\Admin\AppData\Local\pnpm-cache |
| 0.26 GB | 8844 | C:\Users\Admin\AppData\Roaming\Folia |
| 0.25 GB | 2371 | C:\Users\Admin\AppData\Roaming\IQIYI Video |
| 0.25 GB | 241 | C:\Program Files\Microsoft SQL Server |
| 0.25 GB | 127 | C:\Program Files\Windows Defender Advanced Threat Protection |
| 0.24 GB | 433 | C:\Users\Admin\AppData\Roaming\NVIDIA |
| 0.23 GB | 843 | C:\Users\Admin\AppData\Roaming\bilibili |
| 0.21 GB | 4529 | C:\Program Files\PostgreSQL |
| 0.21 GB | 257 | C:\Users\Admin\AppData\Roaming\Xmind |
| 0.2 GB | 58 | C:\Program Files (x86)\NVIDIA Corporation |
| 0.2 GB | 979 | C:\Program Files (x86)\MSBuild |
| 0.2 GB | 642 | C:\Windows\SystemResources |
| 0.2 GB | 30 | C:\Users\Admin\AppData\Local\DeskBox |
| 0.18 GB | 349 | C:\Program Files\Android |
| 0.18 GB | 601 | C:\Program Files\Cloudflare |
| 0.18 GB | 43 | C:\Users\Admin\AppData\Roaming\com.adobe.dunamis |
| 0.17 GB | 10381 | C:\Windows\servicing |
| 0.16 GB | 1 | C:\Users\Admin\AppData\Local\antigravity-updater |
| 0.16 GB | 1964 | C:\ProgramData\Microsoft |
| 0.16 GB | 3789 | C:\Users\Admin\AppData\Roaming\HBuilder X |
| 0.16 GB | 575 | C:\Users\Admin\AppData\Local\com.ccswitch.desktop |
| 0.15 GB | 5 | C:\Program Files\LaoYing |
| 0.15 GB | 140 | C:\Program Files (x86)\VMware |
| 0.15 GB | 3 | C:\Users\Admin\AppData\Local\Everything |
| 0.14 GB | 1 | C:\Users\Admin\AppData\Local\WV2RTFixed |
| 0.13 GB | 544 | C:\Program Files (x86)\AMD |
| 0.13 GB | 754 | C:\Program Files (x86)\Radmin VPN |
| 0.13 GB | 7438 | C:\Users\Admin\AppData\Roaming\uv |
| 0.13 GB | 1682 | C:\Users\Admin\AppData\Local\NVIDIA Corporation |
| 0.13 GB | 32 | C:\Windows\LastGood |
| 0.12 GB | 1 | C:\Users\Admin\AppData\Local\motrix-turbo-updater |
| 0.12 GB | 2 | C:\Users\Admin\AppData\Local\motrix-updater |
| 0.12 GB | 2267 | C:\Users\Admin\AppData\Roaming\OCS Desktop |
| 0.12 GB | 2212 | C:\Program Files\Adobe |
| 0.12 GB | 11 | C:\ProgramData\Mozilla-1de4eec8-1241-4177-a864-e594e8d1fb38 |
| 0.12 GB | 714 | C:\Users\Admin\AppData\Local\Yodao |
| 0.11 GB | 1359 | C:\Users\Admin\AppData\Local\node |
| 0.11 GB | 3 | C:\Users\Admin\AppData\Local\cloud-code |
| 0.11 GB | 22 | C:\Program Files\AntiCheatExpert |
| 0.11 GB | 311 | C:\Users\Admin\AppData\Local\PixPin |

---

## 七、执行记录（2026-11-21 00:43 – 00:57）

| 阶段 | 结果 |
|---|---|
| 缓存清理（非提权） | 52 项中 40 项删除成功（用户目录 19 项 + ProgramData 21 项），12 项因权限失败 |
| 提权补删 | 用户运行 bat 后 12 项全部删除，复核「仍存在 0 个」 |
| hiberfil.sys | 12.77 GB 已消失（非本会话操作所致，原因未确认） |
| pagefile 第一版 | 设 8192 / 8192，自动管理关闭 |
| pagefile 最终版 | 按用户要求改为 **8192 / 65536**（初始 8GB，峰值可扩到 64GB，覆盖历史峰值 62GB，支持大型编译），**需重启生效** |
| 回收站 | 4.61 GB 已清空 |
| C 盘可用 | 93.22 GB → 118.75 GB（+25.53 GB）；重启后 pagefile 缩回 8GB，预计再释放约 15 GB |
| 保留未动 | 华为模拟器 + Android 系统镜像 10.76 GB（用户确认保留）；pnpm store 1.40 GB（存在活项目 node_modules 硬链接，删除会损坏依赖） |
