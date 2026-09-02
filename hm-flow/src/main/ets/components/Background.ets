import { FlowStore } from 'hm-core';
import { display } from '@kit.ArkUI';

export enum BackgroundVariant {
  Dots = 'dots',
  Lines = 'lines',
  Cross = 'cross',
}

/**
 * Grid background supporting React Flow's dots, lines and cross variants.
 *
 * Rendered in SCREEN space (behind the viewport) on a Canvas: the grid is
 * derived from the viewport transform so it pans/zooms with the content.
 * Canvas drawing APIs use px units, so all vp values are scaled by the
 * display density once per redraw.
 */
@ComponentV2
export struct Background {
  @Param store: FlowStore = new FlowStore();
  @Param variant: BackgroundVariant = BackgroundVariant.Dots;
  @Param gap: number = 24;
  @Param gapX: number | undefined = undefined;
  @Param gapY: number | undefined = undefined;
  @Param offsetX: number = 0;
  @Param offsetY: number = 0;
  @Param backgroundFillColor: string = 'transparent';
  @Param dotRadius: number = 1.5;
  @Param dotColor: string = '#d4d4d4';
  @Param lineWidth: number = 1;
  @Param crossSize: number = 6;

  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D();
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;
  private density: number = 1;

  aboutToAppear(): void {
    try {
      this.density = display.getDefaultDisplaySync().densityPixels;
    } catch (error) {
      this.density = 1;
    }
    if (this.density <= 0) {
      this.density = 1;
    }
  }

  @Monitor('store.renderTransform')
  onViewportChange(): void {
    this.redraw();
  }

  @Monitor(
    'variant', 'gap', 'gapX', 'gapY', 'offsetX', 'offsetY',
    'dotRadius', 'dotColor', 'lineWidth', 'crossSize', 'backgroundFillColor',
  )
  onPatternChange(): void {
    this.redraw();
  }

  private redraw(): void {
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w <= 0 || h <= 0) {
      return;
    }

    const ctx = this.ctx;
    const zoom = this.store.renderTransform.zoom;
    const tx = this.store.renderTransform.x;
    const ty = this.store.renderTransform.y;
    const gapScaledX = (this.gapX ?? this.gap) * zoom;
    const gapScaledY = (this.gapY ?? this.gap) * zoom;
    if (gapScaledX < 4 || gapScaledY < 4) {
      // dots would merge into noise at this zoom; skip drawing
      ctx.clearRect(0, 0, w * this.density, h * this.density);
      return;
    }

    const translatedX = tx + this.offsetX * zoom;
    const translatedY = ty + this.offsetY * zoom;
    const startX = ((translatedX % gapScaledX) + gapScaledX) % gapScaledX;
    const startY = ((translatedY % gapScaledY) + gapScaledY) % gapScaledY;
    ctx.clearRect(0, 0, w * this.density, h * this.density);
    // draw in vp coordinates under a density transform
    ctx.setTransform(this.density, 0, 0, this.density, 0, 0);
    ctx.fillStyle = this.dotColor;
    ctx.strokeStyle = this.dotColor;
    ctx.lineWidth = this.lineWidth;

    switch (this.variant) {
      case BackgroundVariant.Lines:
        ctx.beginPath();
        for (let x = startX; x < w; x += gapScaledX) {
          ctx.moveTo(x, 0);
          ctx.lineTo(x, h);
        }
        for (let y = startY; y < h; y += gapScaledY) {
          ctx.moveTo(0, y);
          ctx.lineTo(w, y);
        }
        ctx.stroke();
        break;
      case BackgroundVariant.Cross: {
        const halfSize = Math.max(this.crossSize * zoom / 2, 1);
        ctx.beginPath();
        for (let x = startX; x < w; x += gapScaledX) {
          for (let y = startY; y < h; y += gapScaledY) {
            ctx.moveTo(x - halfSize, y);
            ctx.lineTo(x + halfSize, y);
            ctx.moveTo(x, y - halfSize);
            ctx.lineTo(x, y + halfSize);
          }
        }
        ctx.stroke();
        break;
      }
      default: {
        const radius = Math.max(this.dotRadius * zoom, 0.5);
        for (let x = startX; x < w; x += gapScaledX) {
          for (let y = startY; y < h; y += gapScaledY) {
            ctx.beginPath();
            ctx.arc(x, y, radius, 0, Math.PI * 2);
            ctx.fill();
          }
        }
        break;
      }
    }
    ctx.setTransform(1, 0, 0, 1, 0, 0);
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .backgroundColor(this.backgroundFillColor)
      .hitTestBehavior(HitTestMode.None)
      .onReady(() => {
        this.redraw();
      })
      .onAreaChange((_old: Area, area: Area) => {
        this.canvasWidth = area.width as number;
        this.canvasHeight = area.height as number;
        this.redraw();
      })
  }
}
