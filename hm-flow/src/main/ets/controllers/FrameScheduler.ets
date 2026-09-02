/** A replaceable timer boundary for deterministic gesture-controller tests. */
export interface FrameScheduler {
  start(callback: () => void, intervalMs: number): number;
  stop(taskId: number): void;
}

/** Production scheduler backed by the ArkTS interval APIs. */
export class IntervalFrameScheduler implements FrameScheduler {
  start(callback: () => void, intervalMs: number): number {
    return setInterval(callback, intervalMs);
  }

  stop(taskId: number): void {
    clearInterval(taskId);
  }
}
