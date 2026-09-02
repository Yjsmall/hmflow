import { FitViewOptions, FlowStore } from 'hm-core';

export enum ControlsOrientation {
  Vertical = 'vertical',
  Horizontal = 'horizontal',
}

@ComponentV2
export struct ControlButton {
  @Param label: string = '';
  @Param accessibilityLabel: string = '';
  @Param buttonEnabled: boolean = true;
  @Event action?: () => void;

  build() {
    Button(this.label)
      .width(44)
      .height(44)
      .fontSize(16)
      .fontColor('#333333')
      .backgroundColor('#ffffff')
      .borderRadius(0)
      .stateEffect(true)
      .enabled(this.buttonEnabled)
      .accessibilityText(this.accessibilityLabel.length > 0 ?
        this.accessibilityLabel : this.label)
      .onClick(() => this.action?.())
  }
}

/** Reusable zoom, fit-view and interactivity controls. */
@ComponentV2
export struct Controls {
  @Param store: FlowStore = new FlowStore();
  @Param showZoom: boolean = true;
  @Param showFitView: boolean = true;
  @Param showInteractive: boolean = true;
  @Param orientation: ControlsOrientation = ControlsOrientation.Vertical;
  @Param fitViewOptions: FitViewOptions | undefined = undefined;
  @Event onZoomIn?: () => void;
  @Event onZoomOut?: () => void;
  @Event onFitView?: () => void;
  @Event onInteractiveChange?: (interactive: boolean) => void;

  build() {
    Flex({
      direction: this.orientation === ControlsOrientation.Horizontal
        ? FlexDirection.Row : FlexDirection.Column,
    }) {
      if (this.showZoom) {
        ControlButton({
          label: '＋',
          accessibilityLabel: '放大',
          buttonEnabled: this.store.renderTransform.zoom < this.store.maxZoom,
          action: () => {
            this.store.zoomIn();
            this.onZoomIn?.();
          },
        })
        Divider()
          .vertical(this.orientation === ControlsOrientation.Horizontal)
          .width(this.orientation === ControlsOrientation.Horizontal ? 1 : 44)
          .height(this.orientation === ControlsOrientation.Horizontal ? 44 : 1)
          .color('#e3e3e6')
        ControlButton({
          label: '−',
          accessibilityLabel: '缩小',
          buttonEnabled: this.store.renderTransform.zoom > this.store.minZoom,
          action: () => {
            this.store.zoomOut();
            this.onZoomOut?.();
          },
        })
      }
      if (this.showFitView) {
        if (this.showZoom) {
          Divider()
            .vertical(this.orientation === ControlsOrientation.Horizontal)
            .width(this.orientation === ControlsOrientation.Horizontal ? 1 : 44)
            .height(this.orientation === ControlsOrientation.Horizontal ? 44 : 1)
            .color('#e3e3e6')
        }
        ControlButton({
          label: '适',
          accessibilityLabel: '适应视图',
          action: () => {
            this.store.fitView(this.fitViewOptions);
            this.onFitView?.();
          },
        })
      }
      if (this.showInteractive) {
        if (this.showZoom || this.showFitView) {
          Divider()
            .vertical(this.orientation === ControlsOrientation.Horizontal)
            .width(this.orientation === ControlsOrientation.Horizontal ? 1 : 44)
            .height(this.orientation === ControlsOrientation.Horizontal ? 44 : 1)
            .color('#e3e3e6')
        }
        ControlButton({
          label: this.store.interactive ? '开' : '锁',
          accessibilityLabel: this.store.interactive ? '锁定交互' : '启用交互',
          action: () => {
            this.store.interactive = !this.store.interactive;
            this.onInteractiveChange?.(this.store.interactive);
          },
        })
      }
    }
    .width(this.orientation === ControlsOrientation.Horizontal ? 'auto' : 44)
    .height(this.orientation === ControlsOrientation.Horizontal ? 44 : 'auto')
    .border({ width: 1, color: '#d7d7dc' })
    .borderRadius(6)
    .clip(true)
    .shadow({ radius: 8, color: 'rgba(0, 0, 0, 0.12)', offsetY: 2 })
  }
}
