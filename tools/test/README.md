# HarmonyOS 测试运行说明

## 分层边界

- `hm-core/src/test`：Geometry、Path、changes、FlowStore 等纯逻辑 Local Test。
- `hm-flow/src/test`：Controller、状态迁移、可控时钟和回调协议 Local Test。
- `entry/src/test`：HAR 公共导出和宿主消费契约 Local Test。
- `entry/src/ohosTest`：依赖 ArkUI、系统 API、设备输入和渲染结果的 Instrument Test。
- `tools/device-test`：真机手势、布局树与截图 parity 回归。

Local Test 不应调用系统 API，也不能代替 ArkUI 渲染和真实手势验证。

## Local Test

官方命令格式：

```bash
hvigorw test -p module=hm_core -p coverage=false
hvigorw test -p module=hm_flow -p coverage=false
hvigorw test -p module=entry -p coverage=false
```

筛选套件或用例时，给包含 `#` 的参数加引号，避免被 shell 当成注释：

```bash
hvigorw test -p module=hm_flow \
  -p 'scope=flowControllerTest#applies_effective_public_defaults'
```

在支持的宿主环境中也可以运行封装脚本：

```bash
DEVECO_SDK_HOME=/path/to/sdk bash tools/test/run-host-tests.sh
COVERAGE=true DEVECO_SDK_HOME=/path/to/sdk bash tools/test/run-host-tests.sh hm_core
```

测试结果位于：

```text
<module>/.test/default/intermediates/test/coverage_data/test_result.txt
```

开启覆盖率后的 HTML 报告位于：

```text
<module>/.test/default/outputs/test/reports/index.html
```

## Linux / WSL

当前 HarmonyOS 26.0.0 Linux Previewer 会在 Local Test 执行阶段报告
`Linux is not supported`。Hvigor 插件没有正确处理 Previewer 提前退出，因此终端只显示
`Linux` 后持续等待。脚本会在 Linux 上提前失败；请在 Windows 或 macOS 的 DevEco
Studio 环境执行 Local Test。

Linux 上的 `assembleApp` 成功只证明生产源码可编译，不代表测试已经执行。当前新增测试
已由 `UnitTestArkTS` 编译通过，但在得到 `test_result.txt` 前不能记为通过。

## ArkUI 与设备测试

涉及组件生命周期、系统 API、触摸仲裁、渲染、无障碍和截图的测试放入
`entry/src/ohosTest`，在模拟器或真机上执行。现有 parity 回归通过
[`../device-test/README.md`](../device-test/README.md) 运行。
