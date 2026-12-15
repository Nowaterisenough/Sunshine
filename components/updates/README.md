# Sunshine 更新组件

本目录复用 JX3DPS 的 Qt 更新组件，保留[原始 MIT 许可](LICENSE)。项目可以独立检出和编译。Sunshine 面板链接 `ReleaseFeed`，原有 Widgets 界面库只用于通用组件回归测试。实际窗口由 [ReleaseNotesDialog.qml](../../ui/qt/qml/ReleaseNotesDialog.qml) 绘制，跟随 Qt Quick 的主题和缩放。

- [notes_feed.py](../../tools/release/notes_feed.py) 与 JX3DPS、7ZipContext 和 HomeNet 使用同一份 Python 实现。[qt_notes.py](../../tools/release/qt_notes.py) 按主机提交、已发布 Qt 标签和第一父提交链确定变更范围。历史里包含与目标在同一条发布线上的预览版本，选择稳定版只改变可下载的目标。
- `schema: 1` 的根对象含 `releases`。每个版本包含 `version`、`previous` 和 `changes`，每条变更包含 `type`、`scope`、`title` 和 `breaking`。Sunshine 的版本标识为 `qt-<12 位提交哈希>`。每一项的 `previous` 指向下一项。客户端校验目标、顺序和重复标签，缺少本机版本边界时仅列出目标版本，避免把旁支历史误当作升级内容。
- [panel_history.cpp](../../ui/qt/src/panel_history.cpp) 使用共享的 Markdown 解析、分类、去重及相关性排序，向 QML 提供纯文本行。宿主保留独立的 HTTPS 连接、重定向白名单、平台包选择和串流中断确认。日志请求与安装包请求互相独立。
- [update_controller.cpp](../../ui/qt/src/update_controller.cpp) 用共享的时间窗口、下载间隔和文件校验方法。面板的“稳定版”保留发布工作流定义的正式渠道，“每日版”选取最近一次 UTC 20:00 之前的正式版。

## 与通用版本同步

同步时保留三处版本适配文件中的扩展。其余 C++ 源码、组件测试、组件 CMake 及日志生成器可以与 JX3DPS 逐文件比较。

1. `release_notes.h` 与 `release_notes.cpp` 支持 `Release::previous`，并允许 `parseFeed` 接受自定义标签校验函数。省略校验函数仍走数字版本逻辑。
2. `update_session.h` 将是否升级的判断与持久化拆开，宿主可先验证提交关系，再调用 `Session::record`。

在 Git 完整检出目录中可以生成本地样例。正式发布时使用 GitHub 已发布的标签集，草稿不计入版本边界。

```sh
python3 tools/release/qt_notes.py --commit "$(git rev-parse HEAD)" --output build/changelog.json
python3 -m unittest discover -s tests/tools -p 'test_qt_*.py'
ctest --test-dir build/panel -C Release --output-on-failure
```
