import transformTest from './Transform.test';
import edgePathsTest from './EdgePaths.test';
import changesTest from './Changes.test';
import flowStoreTest from './FlowStore.test';
import selectionTest from './Selection.test';
import miniMapTest from './MiniMap.test';
import resizeTest from './Resize.test';
import subflowTest from './Subflow.test';
import edgeHitTestTest from './EdgeHitTest.test';
import goldenParityTest from './GoldenParity.test';
import edgeGeneralTest from './EdgeGeneral.test';
import connectionsTest from './Connections.test';
import coreBoundaryTest from './CoreBoundary.test';
import publicUtilsTest from './PublicUtils.test';
import nodeInteractionRegistryTest from './NodeInteractionRegistry.test';
import performanceTest from './Performance.test';

export default function testsuite() {
  transformTest();
  edgePathsTest();
  changesTest();
  flowStoreTest();
  selectionTest();
  miniMapTest();
  resizeTest();
  subflowTest();
  edgeHitTestTest();
  goldenParityTest();
  edgeGeneralTest();
  connectionsTest();
  coreBoundaryTest();
  publicUtilsTest();
  nodeInteractionRegistryTest();
  performanceTest();
}
