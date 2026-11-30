# 安装盒子助手

盒子助手为 iStoreOS 提供两种安装包，按你的系统版本选一个即可（在 [Releases](https://github.com/wukongdaily/boxadb-istoreos/releases) 页面下载）：

| iStoreOS 版本 | 下载文件 |
|---|---|
| 25.12 | `boxadb-<版本>.apk` |
| 24.10 | `boxadb_<版本>_all.ipk` |

## 安装步骤（iStore 商店）

1. 打开 **iStore** 商店
2. 进入 **手动安装**
3. 上传刚下载的 `.apk` 或 `.ipk` 文件
4. 等待安装完成

> iStore 商店对 `.apk` 和 `.ipk` 两种格式都兼容，按提示上传即可，无需命令行。

## 打开

安装完成后，在 **LuCI → 服务 → 盒子助手** 打开。

## 首次使用：准备运行时环境

盒子助手需要一个 Node.js 运行时。请在 iStore 商店安装「运行时环境」，打开后设置存储位置，并添加一个 **Node.js 24** 环境。

若尚未准备，盒子助手界面会自动分层引导你到对应页面（缺插件 → iStore 商店；缺 Node → 运行时环境配置页）。更多说明见 [Wiki「使用前提：运行时环境」](https://github.com/wukongdaily/boxadb-istoreos/wiki)。
