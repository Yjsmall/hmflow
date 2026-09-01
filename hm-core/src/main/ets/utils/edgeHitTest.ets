import { EdgePathItem } from '../types/edge';
import { XYPosition } from '../types/general';

function isCommand(value: string): boolean {
  return value === 'M' || value === 'L' || value === 'C' ||
    value === 'Q' || value === 'Z';
}

/**
 * Tokenizes the absolute M/L/C/Q path commands produced by HmFlow's built-in
 * edge algorithms. A small tokenizer avoids browser-only SVG path APIs.
 */
function tokenizePath(path: string): string[] {
  const tokens: string[] = [];
  let number = '';
  for (let i = 0; i < path.length; i++) {
    const value = path.charAt(i).toUpperCase();
    if (isCommand(value)) {
      if (number.length > 0) {
        tokens.push(number);
        number = '';
      }
      tokens.push(value);
    } else if (value === ' ' || value === ',') {
      if (number.length > 0) {
        tokens.push(number);
        number = '';
      }
    } else {
      number += path.charAt(i);
    }
  }
  if (number.length > 0) {
    tokens.push(number);
  }
  return tokens;
}

function distanceToSegment(point: XYPosition, start: XYPosition, end: XYPosition): number {
  const dx = end.x - start.x;
  const dy = end.y - start.y;
  const lengthSquared = dx * dx + dy * dy;
  if (lengthSquared === 0) {
    return Math.hypot(point.x - start.x, point.y - start.y);
  }
  const projection = Math.max(0, Math.min(1,
    ((point.x - start.x) * dx + (point.y - start.y) * dy) / lengthSquared));
  const closestX = start.x + projection * dx;
  const closestY = start.y + projection * dy;
  return Math.hypot(point.x - closestX, point.y - closestY);
}

function cubicPoint(
  start: XYPosition,
  control1: XYPosition,
  control2: XYPosition,
  end: XYPosition,
  t: number,
): XYPosition {
  const inverse = 1 - t;
  const inverseSquared = inverse * inverse;
  const tSquared = t * t;
  return {
    x: inverseSquared * inverse * start.x +
      3 * inverseSquared * t * control1.x +
      3 * inverse * tSquared * control2.x +
      tSquared * t * end.x,
    y: inverseSquared * inverse * start.y +
      3 * inverseSquared * t * control1.y +
      3 * inverse * tSquared * control2.y +
      tSquared * t * end.y,
  };
}

function quadraticPoint(
  start: XYPosition,
  control: XYPosition,
  end: XYPosition,
  t: number,
): XYPosition {
  const inverse = 1 - t;
  return {
    x: inverse * inverse * start.x + 2 * inverse * t * control.x + t * t * end.x,
    y: inverse * inverse * start.y + 2 * inverse * t * control.y + t * t * end.y,
  };
}

function tokenNumber(tokens: string[], index: number): number {
  return Number(tokens[index]);
}

/** Returns the shortest distance from a flow-space point to an SVG path. */
export function distanceToEdgePath(point: XYPosition, path: string): number {
  const tokens = tokenizePath(path);
  let index = 0;
  let command = '';
  let current: XYPosition = { x: 0, y: 0 };
  let subpathStart: XYPosition = { x: 0, y: 0 };
  let minimum = Number.MAX_VALUE;

  while (index < tokens.length) {
    if (isCommand(tokens[index])) {
      command = tokens[index];
      index++;
    }
    if (command === 'M' && index + 1 < tokens.length) {
      current = { x: tokenNumber(tokens, index), y: tokenNumber(tokens, index + 1) };
      subpathStart = { x: current.x, y: current.y };
      index += 2;
      command = '';
    } else if (command === 'L' && index + 1 < tokens.length) {
      const end: XYPosition = {
        x: tokenNumber(tokens, index),
        y: tokenNumber(tokens, index + 1),
      };
      minimum = Math.min(minimum, distanceToSegment(point, current, end));
      current = end;
      index += 2;
      command = '';
    } else if (command === 'C' && index + 5 < tokens.length) {
      const control1: XYPosition = {
        x: tokenNumber(tokens, index),
        y: tokenNumber(tokens, index + 1),
      };
      const control2: XYPosition = {
        x: tokenNumber(tokens, index + 2),
        y: tokenNumber(tokens, index + 3),
      };
      const end: XYPosition = {
        x: tokenNumber(tokens, index + 4),
        y: tokenNumber(tokens, index + 5),
      };
      let previous = current;
      for (let sample = 1; sample <= 20; sample++) {
        const next = cubicPoint(current, control1, control2, end, sample / 20);
        minimum = Math.min(minimum, distanceToSegment(point, previous, next));
        previous = next;
      }
      current = end;
      index += 6;
      command = '';
    } else if (command === 'Q' && index + 3 < tokens.length) {
      const control: XYPosition = {
        x: tokenNumber(tokens, index),
        y: tokenNumber(tokens, index + 1),
      };
      const end: XYPosition = {
        x: tokenNumber(tokens, index + 2),
        y: tokenNumber(tokens, index + 3),
      };
      let previous = current;
      for (let sample = 1; sample <= 12; sample++) {
        const next = quadraticPoint(current, control, end, sample / 12);
        minimum = Math.min(minimum, distanceToSegment(point, previous, next));
        previous = next;
      }
      current = end;
      index += 4;
      command = '';
    } else if (command === 'Z') {
      minimum = Math.min(minimum, distanceToSegment(point, current, subpathStart));
      current = subpathStart;
      command = '';
    } else {
      // Malformed or unsupported path data must not trap the parser.
      index++;
      command = '';
    }
  }
  return minimum;
}

/**
 * Finds the top-most selectable edge whose visual path is inside its
 * interaction width.
 */
export function getEdgeAtPoint(
  edges: EdgePathItem[],
  point: XYPosition,
): EdgePathItem | undefined {
  let topMost: EdgePathItem | undefined = undefined;
  let topMostZIndex = -Number.MAX_VALUE;
  // Later entries are rendered above earlier entries when z-indexes match.
  for (let i = edges.length - 1; i >= 0; i--) {
    const edge = edges[i];
    if (!edge.selectable || edge.interactionWidth <= 0) {
      continue;
    }
    const distance = distanceToEdgePath(point, edge.d);
    if (distance <= edge.interactionWidth / 2 && edge.zIndex > topMostZIndex) {
      topMost = edge;
      topMostZIndex = edge.zIndex;
    }
  }
  return topMost;
}
