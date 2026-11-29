# 盒子助手 · iStoreOS 版

盒子助手装在 iStoreOS（OpenWrt 25.12 / apk 包管理）上，浏览器打开网页即可管理
局域网内的 Android 盒子 / 电视，电脑上不用装任何东西。

- 📦 装应用：把手机/电脑上的 .apk / .xapk / .apkm 直接装进盒子（支持批量，自动按盒子架构把关，装错版本会当场提醒）
- 🗂 管应用：看已装列表，启动 / 强制停止 / 卸载 / 清除数据，系统应用可禁用
- 🎮 当遥控器：方向键、返回、主页、菜单、音量、电源、播放/快进退、流媒体 info 键
- ⌨️ ADB 终端 + 截图 + 重启，含完整设备信息（型号、CPU、内存、存储占用等）

## 在 iStoreOS 安装

下载 `boxadb-<版本>.apk`，在 **iStore 商店**：iStore → 手动安装 → 上传 .apk 或者 .ipk

装完在 LuCI「服务 ▸ 盒子助手」打开。

## 使用前提：运行时环境（仅无线配对需要）

装好即可使用装应用、管应用、遥控器、终端等功能。只有 **Android 无线配对** 这一步需要 Node.js 24 运行时，请先在 **iStore 商店**准备好「运行时环境」：

1. iStore 商店 → 安装「运行时环境」
2. 打开它 → 设置一个存储位置（建议选开机自动挂载的磁盘）
3. 运行环境 → 添加 **Node.js 24**

准备好后回到盒子助手即可进行无线配对；未准备时，界面也会给出同样的引导提示。

## 相关项目

界面与桌面 / 网页版「盒子助手」是同一套前端，按场景二选一：

- **[boxadb（桌面 / 网页版）](https://github.com/wukongdaily/boxadb)** —— 电脑开本地桥，浏览器直接访问 <https://wukongdaily.github.io/boxadb/>，支持 WebUSB 数据线直连
- **[boxadb-fnos（飞牛版）](https://github.com/wukongdaily/boxadb-fnos)** —— 盒子助手跑在飞牛 NAS 上、经统一网关与登录态同源，手机在客厅也能开网页连盒子
- **boxadb-istoreos（本项目 · iStoreOS 版）** —— 盒子助手跑在 iStoreOS 路由器上

## 第三方组件致谢（均为 MIT）

- **[@yume-chan/ya-webadb (Tango)](https://github.com/yume-chan/ya-webadb)** —— ADB 协议引擎（Simon Chan）
- **[xterm.js](https://xtermjs.org/)** —— 浏览器终端
- **[fflate](https://github.com/101arrowz/fflate)** —— APK/XAPK 解包

## 许可

[MIT](LICENSE)
