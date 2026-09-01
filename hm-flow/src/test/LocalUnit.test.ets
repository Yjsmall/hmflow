import { describe, it, expect } from '@ohos/hypium';

export default function localUnitTest() {
  describe('hmFlowLocalUnitTest', () => {
    it('module_placeholder', 0, () => {
      /*
       * hm-flow 是 ArkUI 组件层（@Component struct），无法在本地单测的
       * 无渲染环境中实例化；组件级验证走 ohosTest + 真机 UI 测试，
       * 策略记录在 TODO.md 第五节「测试缺口」。
       *
       * 本占位用例的作用：让 hm_flow 模块的 default@UnitTestArkTS
       * 测试构建链路可用 —— testability 入口固定引用
       * src/test/List.test，缺失时整个 `hvigorw test` 会编译失败。
       */
      const moduleName: string = 'hm-flow';
      expect(moduleName).assertEqual('hm-flow');
    });
  });
}
