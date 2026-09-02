import flowControllerTest from './FlowController.test';
import gestureControllersTest from './GestureControllers.test';
import resizeControllerTest from './ResizeController.test';

export default function testsuite() {
  flowControllerTest();
  gestureControllersTest();
  resizeControllerTest();
}
