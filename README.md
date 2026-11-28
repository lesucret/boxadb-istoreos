# boxadb for iStoreOS

在 iStoreOS（OpenWrt 25.12 / apk 包管理）上运行 boxadb 的原生插件。

## 安装

```sh
apk add --allow-untrusted ./boxadb-<版本>.apk
```

（正式发布版带签名，公钥放 `/etc/apk/keys/` 后无需 `--allow-untrusted`）

## 无线配对依赖

本插件**不强制**依赖任何运行时环境。安装后 LuCI 界面立即可用；
要使用 Android 无线配对，需要在 iStore 商店安装「运行时环境」并添加
Node.js 24 环境——网页会自动检测并引导，无需命令行操作。

## License

GPL-3.0。`pair/` 无线配对真源来自 [boxadb](https://github.com/wukongdaily/boxadb) 主仓，构建期拷入。
