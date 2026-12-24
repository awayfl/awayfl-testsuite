package {
    import flash.display.Sprite;
    import flash.display.Stage3D;
    import flash.display3D.Context3D;
    import flash.events.Event;

    // FP presents Stage3D back buffer opaquely (black), ignoring alpha over white SWF background.
    [SWF(width="256", height="256", backgroundColor="#ffffff", frameRate="24")]
    public class Stage3DAlphaPresentationTest extends Sprite {
        private var ctx:Context3D;

        public function Stage3DAlphaPresentationTest() {
            var s3d:Stage3D = stage.stage3Ds[0];
            s3d.addEventListener(Event.CONTEXT3D_CREATE, onContextCreated);
            s3d.requestContext3D();
        }

        private function onContextCreated(e:Event):void {
            ctx = Stage3D(e.target).context3D;
            ctx.configureBackBuffer(256, 256, 0, false);
            addEventListener(Event.ENTER_FRAME, onFrame);
            draw();
        }

        private function onFrame(e:Event):void {
            draw();
        }

        private function draw():void {
            ctx.clear(0, 0, 0, 0);
            ctx.present();
        }
    }
}
