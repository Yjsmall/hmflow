import flowControllerTest from './FlowController.test';
import gestureControllersTest from './GestureControllers.test';
import keyboardControllerTest from './KeyboardController.test';
import resizeControllerTest from './ResizeController.test';

export default function testsuite() {
  flowControllerTest();
  gestureControllersTest();
  keyboardControllerTest();
  resizeControllerTest();
}
