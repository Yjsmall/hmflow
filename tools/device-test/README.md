# HmFlow 真机测试工具

基于 `hdc` 和 ArkUI `uitest` 的轻量测试脚本。截图、布局树和应用日志保存在
项目根目录的 `.device-test/` 中。

```bash
cd hmflow/tools/device-test
uv sync

# 检查连接、安装并启动
uv run python hmflow_device.py status
uv run python hmflow_device.py deploy

# 采集截图、布局树、日志和缩略图
uv run python hmflow_device.py capture --name baseline

# 按可见文字操作控件或拖动节点（位移单位为物理像素）
uv run python hmflow_device.py tap 适
uv run python hmflow_device.py drag Input 300 100

# 输出当前所有带文字的 UI 节点及其 bounds
uv run python hmflow_device.py nodes
```
