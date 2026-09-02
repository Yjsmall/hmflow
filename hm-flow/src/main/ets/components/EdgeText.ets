import { EdgeLabelStyle } from 'hm-core';

/** Reusable edge label positioned around its center in flow coordinates. */
@ComponentV2
export struct EdgeText {
  @Param text: string = '';
  @Param x: number = 0;
  @Param y: number = 0;
  @Param labelStyle: EdgeLabelStyle | undefined = undefined;

  build() {
    Text(this.text)
      .fontSize(this.labelStyle?.fontSize ?? 10)
      .fontColor(this.labelStyle?.fontColor ?? '#333333')
      .backgroundColor(this.labelStyle?.backgroundColor ?? '#ffffff')
      .padding({
        left: this.labelStyle?.paddingHorizontal ?? 4,
        right: this.labelStyle?.paddingHorizontal ?? 4,
        top: this.labelStyle?.paddingVertical ?? 2,
        bottom: this.labelStyle?.paddingVertical ?? 2,
      })
      .borderRadius(this.labelStyle?.borderRadius ?? 2)
      .position({ x: this.x, y: this.y })
      .translate({ x: '-50%', y: '-50%' })
      .hitTestBehavior(HitTestMode.None)
  }
}
