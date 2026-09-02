# HmFlow 平板真机回归

基于 `hdc` 和 ArkUI `uitest` 驱动真实触摸输入。截图、布局树、应用日志和设备元数据保存在项目根目录 `.device-test/`，不进入 Git。

```bash
cd hmflow/tools/device-test
uv sync

# 检查连接、安装并启动
uv run python hmflow_device.py status
uv run python hmflow_device.py deploy

# 执行全部自动回归
uv run python run_parity.py

# 单独执行或采集现场
uv run python parity_connection_reconnect.py
uv run python hmflow_device.py capture --name baseline
uv run python hmflow_device.py nodes
```

自动脚本覆盖节点拖拽、实时框选、Controls 缩放、双击缩放、连接/重连、NodeResizer，以及节点自动平移后的 fitView。每个脚本都强制重启 demo，避免场景之间共享状态。

## 平板人工矩阵

自动化不能伪造真实触控板的轴事件，也不能代替横竖屏和外设兼容性检查。发布前在目标平板逐项记录结果。

| 输入/场景 | 验收动作 | 预期 |
|---|---|---|
| 单指触屏 | 空白画布拖动、节点拖动、拖框选择 | 画布/节点职责不串扰，框选中实时高亮节点和边 |
| 双指触屏 | 以两指中心捏合缩放 | 缩放中心稳定，松手后视口不跳变 |
| 触控板双指 | 水平、垂直和斜向滚动 | 画布按两个轴平移，一个轴不吞另一个轴 |
| 触控板捏合 | 连续放大缩小 | 使用累计比例，缩放中心位于指针附近 |
| 鼠标滚轮 | 指向空白画布和节点内 List 分别滚动 | 空白处缩放画布，受保护 List 内只滚动内容 |
| 鼠标双击 | 双击空白画布 | 围绕点击位置放大；双击节点/控件不缩放画布 |
| 键盘 | 方向键、Shift+方向键、Delete、+/-、0、Escape | 节点移动/删除/视口操作正确，输入框编辑时不抢快捷键 |
| 富交互节点 | 操作 TextInput、Slider、List、Button，再拖标题栏 | 控件不拖节点，只有 DragHandle 区域可拖动 |
| 横竖屏 | 有选择、缩放和 MiniMap 时旋转屏幕 | 无重叠/裁切，fitView、热区和坐标换算仍正确 |
| 自动平移 | 节点拖到四边后点击 fitView | 自动平移连续，fitView 后全部节点可见 |

## 执行记录

- 2026-09-02：当前开发机 `hdc list targets -v` 返回空设备；脚本已通过 Python 语法和导入静态检查，真机结果待连接目标平板后填写。
